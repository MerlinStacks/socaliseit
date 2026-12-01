import { db } from '@/lib/db';
import { loadSebWritingContext } from '@/lib/ai/seb-writing-context';
import { PLATFORM_SPECS, type Platform } from '@/lib/platform-config';
import { settings } from './post-input';
import { tz } from '@date-fns/tz';
import { format, parseISO } from 'date-fns';

export const draftReviewUrl = (postId: string) => `/compose?edit=${encodeURIComponent(postId)}`;

/** The calendar has time slots. Never interpret a bare planning day in the agent's or server's timezone. */
export async function resolveDraftPlan(organizationId: string, value: string): Promise<Date | null> {
    if (value.length !== 10) return new Date(value); // Already validated to have Z or an offset.
    const { timezone } = await db.organization.findUniqueOrThrow({ where: { id: organizationId }, select: { timezone: true } });
    try {
        const context = { in: tz(timezone) };
        const noon = parseISO(`${value}T12:00:00`, context);
        // Some zones have skipped an entire civil day. Do not silently store the following day.
        return format(noon, 'yyyy-MM-dd', context) === value ? new Date(noon.getTime()) : null;
    } catch (error) { if (error instanceof RangeError) return null; throw error; }
}

/** In storage the calendar already uses DRAFT + a timestamp. Never report that time as a publishing schedule. */
export function mcpPostTiming(status: string, at: Date | string | null) {
    return status.toLowerCase() === 'draft' ? { plannedFor: at, scheduledAt: null } : { plannedFor: null, scheduledAt: at };
}

/** Both brief and preflight resolve the platform from an owned account, never from client input. */
export function draftingAccount(organizationId: string, accountId: string) {
    return db.socialAccount.findFirst({
        where: { organizationId, id: accountId, isActive: true, platform: { not: 'MANUAL' } },
        select: { id: true, name: true, username: true, platform: true },
    });
}

export async function getDraftingContext(organizationId: string, accountId: string) {
    const account = await draftingAccount(organizationId, accountId);
    if (!account) return { error: 'Active account not found in this workspace', status: 404 };
    const spec = PLATFORM_SPECS[account.platform.toLowerCase() as Platform];
    if (!spec) return { error: 'No drafting specification for this platform', status: 400 };
    const { organization, brandVoice, sebBrandKnowledge: knowledge, recentPosts } = await loadSebWritingContext(organizationId, account.id);
    const tone = brandVoice?.toneProfile;
    const toneFields = ['formality', 'enthusiasm', 'humor', 'directness', 'emotion', 'emojiStyle', 'hashtagStyle'];
    return {
        account: { id: account.id, name: account.name, username: account.username, platform: account.platform },
        workspaceName: organization.name, workspaceTimezone: organization.timezone,
        brand: {
            audience: knowledge?.audience?.slice(0, 1500) || null,
            positioning: knowledge?.positioning?.slice(0, 1500) || null,
            guidelines: brandVoice?.guidelines?.slice(0, 2000) || null,
            voiceRules: knowledge?.voiceRules?.slice(0, 5000) || null,
            bannedTopics: knowledge?.bannedTopics?.slice(0, 5000) || null,
            tone: tone && typeof tone === 'object' && !Array.isArray(tone) ? Object.fromEntries(toneFields.flatMap(key => {
                const value = tone[key];
                return typeof value === 'number' || typeof value === 'string' ? [[key, typeof value === 'string' ? value.slice(0, 120) : value]] : [];
            })) : null,
            samples: brandVoice?.samples.slice(0, 2).map(sample => sample.slice(0, 500)) ?? [],
        },
        examples: recentPosts.map(({ caption, publishedAt }) => ({ caption, publishedAt })),
        limits: { characterLimits: spec.characterLimits, hashtagLimit: spec.hashtagLimit,
            supportedPostTypes: spec.supportedPostTypes.map(type => type.toUpperCase()), firstCommentSupported: spec.features.firstComment,
            maxMediaByPostType: Object.fromEntries(Object.entries(spec.mediaConstraints).map(([type, value]) => [type.toUpperCase(), value.maxFiles])),
        },
    };
}

// Single allowlist for draft readback and writes: never serialize the whole post, account or media row.
const settingKeys = settings.keyof().options;
const settingSelect = Object.fromEntries(settingKeys.map(key => [key, true])) as Record<typeof settingKeys[number], true>;

export async function getDraft(organizationId: string, postId: string) {
    const post = await db.post.findFirst({
        where: { organizationId, id: postId, status: 'DRAFT', platformPostId: null },
        select: { ...settingSelect, id: true, socialAccountId: true, platform: true, caption: true, firstComment: true, updatedAt: true, scheduledAt: true,
            media: { where: { media: { organizationId } }, orderBy: [{ order: 'asc' }, { id: 'asc' }], select: { mediaId: true } } },
    });
    if (!post) return { error: 'Draft not found in this workspace', status: 404 };
    return { postId: post.id, status: 'draft', ...mcpPostTiming('draft', post.scheduledAt), accountId: post.socialAccountId, platform: post.platform,
        revision: post.updatedAt.toISOString(), reviewUrl: draftReviewUrl(post.id), caption: post.caption, firstComment: post.firstComment,
        mediaIds: post.media.map(item => item.mediaId),
        settings: Object.fromEntries(settingKeys.filter(key => post[key] != null).map(key => [key, post[key]])),
    };
}
