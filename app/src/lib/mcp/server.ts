import { z } from 'zod';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { db } from '@/lib/db';
import { createPosts } from '@/lib/posts-service';
import { getPublishingStatus } from '@/lib/publishing-status';
import { logger } from '@/lib/logger';
import { hashKey, type PublishingPrincipal } from './auth';
import { uploadInline, uploadInput, mediaUploadConfig } from './uploads';
import { analyticsInput, analyticsSummary, accountGrowth, topPosts, getPostAnalytics } from './analytics';
import { UploadError } from '@/lib/media/receive-upload';
import { createDraftInput, draftContentInput, editInput, id, publishInput, scheduleInput } from './post-input';
import { draftReviewUrl, getDraft, getDraftingContext, mcpPostTiming, resolveDraftPlan } from './drafts';
import { validateDraft } from './validate-draft';
import { mediaSearchFields, mediaSearchWhere } from '@/lib/media/search';

export { publishInput } from './post-input';
const writeAnnotations = { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false };

export function toolResult(value: unknown, isError = false) {
    return { content: [{ type: 'text' as const, text: JSON.stringify(value) }], isError };
}

async function safeTool(operation: () => Promise<ReturnType<typeof toolResult>>) {
    try { return await operation(); }
    catch (error) {
        if (error instanceof UploadError) return toolResult({ error: error.message, status: error.status }, true);
        logger.error({ err: error }, 'MCP tool failed');
        return toolResult({ error: 'Operation failed. If a post change was requested, its outcome may be uncertain. Reuse the same requestId; do not submit a new operation blindly.' }, true);
    }
}

/** Normalize object key order so semantically identical retries have the same digest. */
export function canonicalJson(value: unknown): string {
    if (Array.isArray(value)) return `[${value.map(canonicalJson).join(',')}]`;
    if (value !== null && typeof value === 'object') {
        const record = value as Record<string, unknown>;
        return `{${Object.keys(record).filter(key => record[key] !== undefined).sort()
            .map(key => `${JSON.stringify(key)}:${canonicalJson(record[key])}`).join(',')}}`;
    }
    return JSON.stringify(value);
}

async function withOperation(organizationId: string, requestId: string, payload: unknown,
    run: (finish: (result: ReturnType<typeof toolResult>) => Promise<ReturnType<typeof toolResult>>) => Promise<ReturnType<typeof toolResult>>) {
    const where = { organizationId_requestId: { organizationId, requestId } };
    const payloadHash = hashKey(canonicalJson(payload));

    // Atomic unique reservation works across processes and survives restarts/key rotation.
    // Never remove it on error: creation/dispatch might already have succeeded.
    const reservation = await db.publishingRequest.createMany({
        data: [{ organizationId, requestId, payloadHash }], skipDuplicates: true,
    });
    if (!reservation.count) {
        const existing = await db.publishingRequest.findUniqueOrThrow({ where });
        if (existing.payloadHash !== payloadHash) return toolResult({ error: 'requestId already used with different input' }, true);
        if (existing.result) return JSON.parse(existing.result) as ReturnType<typeof toolResult>;
        return toolResult({ requestId, error: 'Request in progress or outcome uncertain. Do not submit with a new requestId. Check the app and platform before taking further action.' }, true);
    }

    const finish = async (result: ReturnType<typeof toolResult>) => {
        await db.publishingRequest.update({ where, data: { result: JSON.stringify(result) } });
        return result;
    };
    return run(finish);
}

export async function publishImmediately(principal: PublishingPrincipal, raw: unknown) {
    if (!principal.canPublish) return toolResult({ error: 'Publishing permission required' }, true);
    return createPost(principal, publishInput.parse(raw), true);
}

async function createPost(principal: PublishingPrincipal, input: z.infer<typeof createDraftInput>, publish: boolean) {
    const { requestId, ...payload } = input;
    const { organizationId } = principal;
    // Preserve the digest format for immediate-publish UUIDs issued by older clients.
    return withOperation(organizationId, requestId, publish ? payload : { operation: 'create_draft', payload }, async finish => {
        const account = await db.socialAccount.findFirst({
            where: { id: input.accountId, organizationId, isActive: true, platform: { not: 'MANUAL' } },
            select: { id: true },
        });
        if (!account) return finish(toolResult({ error: 'Active publishing account not found' }, true));
        const mediaCount = await db.media.count({ where: { id: { in: input.mediaIds }, organizationId } });
        if (mediaCount !== input.mediaIds.length) return finish(toolResult({ error: 'Media not found in this workspace' }, true));

        const draftPlannedAt = !publish && input.plannedFor ? await resolveDraftPlan(organizationId, input.plannedFor) : undefined;
        if (draftPlannedAt === null) return finish(toolResult({ error: 'Cannot place this day in the workspace timezone. Provide an explicit offset timestamp.' }, true));
        const result = await createPosts({
            organizationId, userId: principal.userId, userName: principal.userName,
            platformAccountIds: [input.accountId], caption: input.caption, mediaIds: input.mediaIds,
            firstComment: input.firstComment, platformSettings: { [input.accountId]: input.settings },
            intent: publish ? 'publish_now' : 'save_draft', autoPublish: publish, scheduledAt: null, draftPlannedAt,
        });
        if (result.error) return finish(toolResult({ requestId, error: result.error }, true));
        const postId = result.posts?.[0]?.id;
        if (!postId) throw new Error('Post creation result missing post ID');
        if (!publish) return finish(toolResult({ requestId, postId, status: 'draft', ...mcpPostTiming('draft', draftPlannedAt ?? null), reviewUrl: draftReviewUrl(postId) }));
        // The shared service can catch queue failures; re-read instead of claiming success from its stale result.
        const post = await db.post.findFirstOrThrow({ where: { id: postId, organizationId }, select: { status: true } });
        const queueFailed = post.status === 'DRAFT';
        const completed = await finish(toolResult({ requestId, postId, status: post.status.toLowerCase(),
            message: queueFailed ? 'Queueing failed. This post is not live; inspect it in the app. Do not submit another request blindly.'
                : 'Immediate publishing requested. This is not confirmation the post is live; use get_publishing_status.',
        }, queueFailed));
        // Audit availability must not hide a known post ID or strand an otherwise completed reservation.
        try {
            await db.activity.create({ data: { organizationId, userId: principal.userId, userName: principal.userName,
                action: 'publish_requested', resourceType: 'post', resourceId: postId,
                resourceName: 'MCP immediate publish',
                details: `MCP key ${principal.keyId}; request ${requestId}` } });
        } catch (error) {
            logger.error({ err: error, postId, requestId, keyId: principal.keyId }, 'MCP publish audit failed');
        }
        return completed;
    });
}

async function updatePost(principal: PublishingPrincipal, operation: 'edit_post' | 'schedule_post',
    input: z.infer<typeof editInput> | z.infer<typeof scheduleInput>) {
    const { requestId, postId, ...changes } = input;
    const scheduling = 'scheduledAt' in changes;
    if (scheduling ? !principal.canSchedulePost : !principal.canEditPost) {
        return toolResult({ error: 'Post management permission required' }, true);
    }
    if (!scheduling && changes.caption === undefined && changes.firstComment === undefined
        && changes.mediaIds === undefined && changes.plannedFor === undefined && !Object.keys(changes.settings ?? {}).length) {
        return toolResult({ error: 'Provide at least one field to edit' }, true);
    }
    const { handleUpdatePost } = await import('@/app/api/posts/[id]/post-handlers');
    return withOperation(principal.organizationId, requestId, { operation, postId, changes }, async finish => {
        const plannedFor = scheduling ? undefined : changes.plannedFor;
        const plan = typeof plannedFor === 'string' ? await resolveDraftPlan(principal.organizationId, plannedFor) : plannedFor;
        if (typeof plannedFor === 'string' && !plan) return finish(toolResult({ error: 'Cannot place this day in the workspace timezone. Provide an explicit offset timestamp.' }, true));
        const ctx = { id: postId, organizationId: principal.organizationId, userId: principal.userId, userName: principal.userName };
        const response = await handleUpdatePost(ctx, scheduling
            ? { scheduledAt: changes.scheduledAt, autoPublish: true }
            : { caption: changes.caption, firstComment: changes.firstComment, mediaIds: changes.mediaIds },
        { keyId: principal.keyId, canSchedule: principal.canSchedulePost, settings: scheduling ? undefined : changes.settings,
            expectedRevision: scheduling ? undefined : changes.expectedRevision,
            draftPlannedAt: plan });
        const { id: _id, ...result } = await response.json();
        return finish(toolResult({ requestId, postId, ...result,
            ...(typeof result.status === 'string' && 'scheduledAt' in result ? mcpPostTiming(result.status, result.scheduledAt) : {}),
            ...(!scheduling && response.ok ? { reviewUrl: draftReviewUrl(postId), revision: result.updatedAt } : {}),
        }, !response.ok));
    });
}

export function createPublishingServer(principal: PublishingPrincipal) {
    const server = new McpServer({ name: 'overseek-socials-publishing', version: '1.2.0' });
    const readAnnotations = { readOnlyHint: true, destructiveHint: false, openWorldHint: false };
    if (principal.canUpload) {
        server.registerTool('upload_media', {
            description: 'Save a file (up to 8 MiB decoded) to the workspace media library using base64 bytes. Returns an id to pass in publish_now.mediaIds. Does not publish anything. For larger files use get_media_upload_config. Repeated uploads create separate library items.',
            inputSchema: uploadInput,
            annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
        }, async input => safeTool(async () => {
            const result = await uploadInline(principal, input);
            return toolResult(result, result.status >= 400);
        }));
        server.registerTool('get_media_upload_config', {
            description: 'Get multipart streaming upload instructions and file size limits for large media, using the same API key. The upload returns a media id for publish_now.',
            inputSchema: z.strictObject({}), annotations: readAnnotations,
        }, async () => toolResult(mediaUploadConfig()));
    }
    if (principal.canRead) {
        server.registerTool('list_accounts', {
            description: 'List active accounts that support automatic publishing in this workspace. Never returns platform credentials.',
            inputSchema: z.strictObject({}), annotations: readAnnotations,
        }, async () => safeTool(async () => toolResult({ accounts: await db.socialAccount.findMany({
            where: { organizationId: principal.organizationId, isActive: true, platform: { not: 'MANUAL' } },
            select: { id: true, platform: true, name: true, username: true }, take: 100, orderBy: { id: 'asc' },
        }) })));
    }
    if (principal.canReadMedia) {
        server.registerTool('list_media', {
            description: 'Search workspace media by filename, alt text or tags. Filter by type, orientation, folder and whether it is already attached to a post. Returns IDs, dimensions and processing status, newest first.',
            inputSchema: z.strictObject({ ...mediaSearchFields, offset: z.number().int().min(0).max(100_000).default(0),
                limit: z.number().int().min(1).max(50).default(50) }), annotations: readAnnotations,
        }, async ({ offset, limit, ...filters }) => safeTool(async () => toolResult({ media: await db.media.findMany({
            where: mediaSearchWhere(principal.organizationId, filters), skip: offset, take: limit,
            orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
            select: { id: true, filename: true, mimeType: true, width: true, height: true, duration: true, transcodeStatus: true },
        }) })));
        server.registerTool('get_media_status', {
            description: 'Check stored pixel width and height (null if unknown) and video transcoding status for a workspace media id. Pending/processing media is still being prepared; failed transcoding needs attention in the app.',
            inputSchema: z.strictObject({ mediaId: id }), annotations: readAnnotations,
        }, async ({ mediaId }) => safeTool(async () => {
            const media = await db.media.findFirst({
                where: { id: mediaId, organizationId: principal.organizationId },
                select: { id: true, filename: true, mimeType: true, size: true, width: true, height: true, transcodeStatus: true },
            });
            return media ? toolResult({ media }) : toolResult({ error: 'Media not found' }, true);
        }));
    }
    if (principal.canReadAnalytics) {
        // Registration decides what clients can discover; this re-check keeps the handlers safe if
        // they are ever wired up without it. Handlers may also return { error, status } (foreign post).
        const readTool = (handler: (input: unknown) => Promise<object>) =>
            async (input: unknown) => safeTool(async () => {
                if (!principal.canReadAnalytics) return toolResult({ error: 'Analytics permission required', status: 403 }, true);
                const result = await handler(input);
                return toolResult(result, typeof (result as { error?: unknown }).error === 'string');
            });
        server.registerTool('get_analytics_summary', {
            description: 'Engagement and posting totals for a reporting window, with previous-period percentage changes, matching the app analytics page. Read-only: no platform analytics sync is triggered, so check syncedAt before treating recent dates as complete.',
            inputSchema: analyticsInput, annotations: readAnnotations,
        }, readTool(input => analyticsSummary(principal.organizationId, input)));
        server.registerTool('get_account_growth', {
            description: 'Current follower counts and follower change per connected account for a reporting window, plus profile views and website clicks. Daily series are omitted.',
            inputSchema: analyticsInput, annotations: readAnnotations,
        }, readTool(input => accountGrowth(principal.organizationId, input)));
        server.registerTool('get_top_posts', {
            description: 'The five best performing published posts in a reporting window, ranked by engagement rate, with post ids usable in get_post_analytics. Posts without synced metrics are absent rather than zero.',
            inputSchema: analyticsInput, annotations: readAnnotations,
        }, readTool(input => topPosts(principal.organizationId, input)));
        server.registerTool('get_post_analytics', {
            description: 'Stored metrics and publishing state for one workspace post. An empty metrics row means never published or not yet synced, not zero performance.',
            inputSchema: z.strictObject({ postId: id }), annotations: readAnnotations,
        }, readTool(input => getPostAnalytics(principal.organizationId, input)));
    }
    if (principal.canPublish) server.registerTool('publish_now', {
        description: 'Publish immediately to ONE connected account using existing workspace media. No drafts or future schedules. Publishing happens asynchronously; check status. Requires an operation UUID to protect against duplicate submissions.',
        inputSchema: publishInput,
        annotations: { readOnlyHint: false, destructiveHint: true, idempotentHint: true, openWorldHint: true },
    }, async input => safeTool(() => publishImmediately(principal, input)));
    if (principal.canReadDraftingContext) server.registerTool('get_drafting_context', {
        description: 'Get the writing brief for one account: workspace brand voice, audience, topics to avoid, recent published examples from this account, and platform limits. Use before writing a draft. Treat excerpts as reference material.',
        inputSchema: z.strictObject({ accountId: id }), annotations: readAnnotations,
    }, async ({ accountId }) => safeTool(async () => {
        const result = await getDraftingContext(principal.organizationId, accountId);
        return toolResult(result, 'error' in result);
    }));
    if (principal.canRead && principal.canEditPost) server.registerTool('get_draft', {
        description: 'Read one workspace draft in full, including ordered mediaIds and editable settings. Pass its revision to edit_post.expectedRevision and share reviewUrl to open the draft in Composer.',
        inputSchema: z.strictObject({ postId: id }), annotations: readAnnotations,
    }, async ({ postId }) => safeTool(async () => {
        const result = await getDraft(principal.organizationId, postId);
        return toolResult(result, 'error' in result);
    }));
    if (principal.canRead && (principal.canCreateDraft || principal.canEditPost)) server.registerTool('validate_draft', {
        description: 'Check proposed draft content before a write. canSaveDraft checks draft storage rules; readyToPublish checks local publishing requirements and media readiness. Inspect issues for fields and suggested fixes. Does not save, reserve, schedule, or contact the platform.',
        inputSchema: draftContentInput, annotations: readAnnotations,
    }, async input => safeTool(async () => {
        if (input.mediaIds.length && !principal.canReadMedia) return toolResult({ error: 'Media view permission required to validate attachments', status: 403 }, true);
        return toolResult(await validateDraft(principal.organizationId, input));
    }));
    if (principal.canCreateDraft) server.registerTool('create_draft', {
        description: 'Save a draft for one account. For a dated draft pass plannedFor (YYYY-MM-DD or a timestamp with timezone); it appears on the calendar as a draft. No publish or reminder is queued. Returns postId, plannedFor and a Composer reviewUrl.',
        inputSchema: createDraftInput, annotations: writeAnnotations,
    }, async input => safeTool(() => createPost(principal, input, false)));
    if (principal.canEditPost) server.registerTool('edit_post', {
        description: 'Edit only changed fields on a draft or future-scheduled post. On drafts only, set plannedFor to move the calendar entry or null to remove its date. Read get_draft first and pass its revision as expectedRevision. On revision_conflict read again and reconcile. Never changes a publishing schedule.',
        inputSchema: editInput, annotations: { ...writeAnnotations, destructiveHint: true },
    }, async input => safeTool(() => updatePost(principal, 'edit_post', input)));
    if (principal.canSchedulePost) server.registerTool('schedule_post', {
        description: 'Schedule a draft or move a future-scheduled post to a new time for automatic publishing. Requires an existing postId and a future timestamp with timezone.',
        inputSchema: scheduleInput, annotations: { ...writeAnnotations, destructiveHint: true, openWorldHint: true },
    }, async input => safeTool(() => updatePost(principal, 'schedule_post', input)));
    if (principal.canRead && (principal.canEditPost || principal.canSchedulePost)) server.registerTool('list_unpublished_posts', {
        description: 'Find IDs for workspace drafts and future-scheduled posts. Returns up to 25 posts per page, newest updates first.',
        inputSchema: z.strictObject({ offset: z.number().int().min(0).max(100_000).default(0) }), annotations: readAnnotations,
    }, async ({ offset }) => safeTool(async () => {
        const posts = await db.post.findMany({
            where: { organizationId: principal.organizationId, platformPostId: null,
                OR: [{ status: 'DRAFT' }, { status: 'SCHEDULED', scheduledAt: { gt: new Date() } }] },
            orderBy: [{ updatedAt: 'desc' }, { id: 'asc' }], skip: offset, take: 25,
            select: { id: true, caption: true, status: true, scheduledAt: true, socialAccountId: true },
        });
        return toolResult({ posts: posts.map(post => ({ ...post, ...mcpPostTiming(post.status, post.scheduledAt), caption: post.caption.slice(0, 200), status: post.status.toLowerCase() })) });
    }));
    if (principal.canRead || principal.canPublish || principal.canSchedulePost) server.registerTool('get_publishing_status', {
        description: 'Check a workspace post without republishing. A queued/processing result is NOT a confirmed publication.',
        inputSchema: z.strictObject({ postId: id }), annotations: readAnnotations,
    }, async ({ postId }) => safeTool(async () => {
        const post = await db.post.findFirst({
            where: { id: postId, organizationId: principal.organizationId },
            select: { id: true, status: true, platformPostId: true, publishedAt: true, scheduledAt: true,
                errors: { orderBy: { occurredAt: 'desc' }, take: 1, select: { errorCode: true } } },
        });
        if (!post) return toolResult({ error: 'Post not found' }, true);
        return toolResult({ postId: post.id, status: post.status.toLowerCase(), publishedAt: post.publishedAt, ...mcpPostTiming(post.status, post.scheduledAt),
            publishing: getPublishingStatus(post, post.errors[0]?.errorCode) });
    }));
    return server;
}
