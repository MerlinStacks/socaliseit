import { db } from '@/lib/db';
import { PLATFORM_SPECS, type Platform, type PostType } from '@/lib/platform-config';
import { validatePostContent } from '@/lib/validate-post';
import { validatePost, validationRules } from '@/lib/validation/rules';
import type { MediaInfo } from '@/lib/validation/types';
import { draftingAccount, resolveDraftPlan } from './drafts';
import type { DraftContent } from './post-input';

interface Issue {
    stage: 'save' | 'publish';
    severity: 'error' | 'warning';
    code: string;
    field: string;
    message: string;
    suggestedFix: string;
}

const ruleFields: Record<string, string> = {
    'pinterest-board-required': 'settings.boardId', 'youtube-title-required': 'settings.videoTitle',
    'youtube-tags-limit': 'settings.videoTags', 'tiktok-privacy-required': 'settings.tiktokPrivacyLevel',
    'tiktok-disclosure-incomplete': 'settings.tiktokContentDisclosure', 'accounts-required': 'accountId',
    'reach-media-fit': 'mediaIds', 'reach-video-cover': 'mediaIds', 'reach-video-accessibility': 'mediaIds',
};

/** A content check, not a dry-run write. No reservation, queue, provider, or publish permission involved. */
export async function validateDraft(organizationId: string, input: DraftContent) {
    const issues: Issue[] = [];
    let plannedAt: Date | null = null;
    const report = () => ({ canSaveDraft: !issues.some(i => i.stage === 'save' && i.severity === 'error'),
        readyToPublish: !issues.some(i => i.severity === 'error'), plannedFor: plannedAt?.toISOString() ?? null, issues });
    const issue = (stage: Issue['stage'], code: string, field: string, message: string, suggestedFix: string, severity: Issue['severity'] = 'error') => {
        issues.push({ stage, code, field, severity, message: message.slice(0, 600), suggestedFix: suggestedFix.slice(0, 600) });
    };
    const account = await draftingAccount(organizationId, input.accountId);
    const platform = account?.platform.toLowerCase() as Platform | undefined;
    if (!platform || !PLATFORM_SPECS[platform]) {
        issue('save', 'account_unavailable', 'accountId', 'Active supported account not found.', 'Choose an active account from list_accounts.');
        return report();
    }
    const { caption, settings, mediaIds, firstComment } = input;
    if (input.plannedFor) {
        plannedAt = await resolveDraftPlan(organizationId, input.plannedFor);
        if (!plannedAt) issue('save', 'invalid_planning_day', 'plannedFor', 'This calendar day cannot be resolved in the workspace timezone.', 'Supply a timestamp with an explicit offset.');
    }
    const spec = PLATFORM_SPECS[platform];
    const postType = (settings.postType?.toLowerCase() ?? 'feed') as PostType;

    // Use the actual createPosts content checks. Empty captions and missing platform settings can be valid drafts.
    for (const [field, result, fix] of [
        ['caption', validatePostContent(platform, { caption }), `Shorten the caption to ${spec.characterLimits.caption.max} characters or fewer.`],
        ['mediaIds', validatePostContent(platform, { mediaCount: mediaIds.length, postType }), 'Remove attachments or select a post type that supports this many files.'],
    ] as const) {
        for (const message of result.errors) issue('save', `${field}_limit`, field, message, fix);
        for (const message of result.warnings) issue('publish', `${field}_recommended`, field, message, 'Consider a shorter caption.', 'warning');
    }
    const rows = mediaIds.length ? await db.media.findMany({
        where: { organizationId, id: { in: mediaIds } },
        select: { id: true, mimeType: true, size: true, width: true, height: true, duration: true, transcodeStatus: true },
    }) : [];
    if (rows.length !== mediaIds.length) {
        issue('save', 'media_unavailable', 'mediaIds', 'One or more attachments were not found in this workspace.', 'Choose IDs from list_media.');
        return report();
    }
    const media: MediaInfo[] = [];
    for (const row of rows) {
        const type = row.mimeType.split('/')[0];
        if (type !== 'video' && type !== 'image') {
            issue('publish', 'unsupported_media', 'mediaIds', `${row.id} is not an image or video.`, 'Replace it with an image or video for this post.');
            continue;
        }
        if (['pending', 'processing', 'failed'].includes(row.transcodeStatus ?? '')) {
            issue('publish', 'media_not_ready', 'mediaIds', `${row.id}: transcoding ${row.transcodeStatus}.`,
                row.transcodeStatus === 'failed' ? 'Replace the file or resolve the transcode failure in the library.' : 'Wait for get_media_status to report completion.');
        }
        media.push({ id: row.id, type, mimeType: row.mimeType, size: row.size, width: row.width ?? 0, height: row.height ?? 0, duration: row.duration ?? undefined });
    }
    // FEED is the shared create service's default, including for Pins and YouTube videos.
    // Some formats (e.g. TikTok photo carousels) have dedicated media constraints in the spec.
    if (postType !== 'feed' && !spec.supportedPostTypes.includes(postType) && !spec.mediaConstraints[postType]) {
        issue('publish', 'unsupported_post_type', 'settings.postType', `${spec.name} does not support ${postType} posts.`,
            `Choose a supported post type: ${spec.supportedPostTypes.map(type => type.toUpperCase()).join(', ')}.`);
    }
    if ((platform === 'instagram' || platform === 'pinterest' || (platform === 'facebook' && postType === 'story')) && !media.length) {
        issue('publish', 'media_required', 'mediaIds', `${spec.name} needs media for this post.`, 'Attach an image or video from list_media.');
    }
    if ((postType === 'reel' || postType === 'video' || platform === 'youtube') && (media.length !== 1 || media[0].type !== 'video')) {
        issue('publish', 'single_video_required', 'mediaIds', 'This video format requires exactly one video.', 'Select one video from the library.');
    }
    if (firstComment && !spec.features.firstComment) {
        issue('publish', 'first_comment_unsupported', 'firstComment', `${spec.name} does not support automatic first comments.`, 'Remove the first comment or add it manually after publishing.', 'warning');
    } else if (spec.characterLimits.firstComment && (firstComment?.length ?? 0) > spec.characterLimits.firstComment.max) {
        issue('publish', 'first_comment_limit', 'firstComment', 'First comment exceeds the platform limit.', `Shorten it to ${spec.characterLimits.firstComment.max} characters or fewer.`);
    }

    // Composer rules use UI names for some toggles; preserve the agent's actual choices, including false.
    const composerSettings = { ...settings, privacy: settings.youtubePrivacy, commentsEnabled: settings.youtubeCommentsEnabled,
        tiktokBrandOrganicToggle: settings.tiktokBrandOrganic, tiktokBrandContentToggle: settings.tiktokBrandContent,
        tiktokCommentsEnabled: settings.tiktokComments, tiktokDuetsEnabled: settings.tiktokDuets, tiktokStitchesEnabled: settings.tiktokStitches };
    const checks = validatePost({ caption, hashtags: caption.match(/#\w+/g) ?? [], mentions: caption.match(/@\w+/g) ?? [],
        media, platforms: [platform], selectedAccountCount: 1, allPostsAreStories: postType === 'story', postTypes: { [platform]: postType },
        platformSettings: { [platform]: composerSettings }, accounts: [{ id: input.accountId, platform, caption, postType, media, settings: composerSettings }],
    });
    for (const rule of validationRules) {
        const result = checks.get(rule.id);
        if (!result || result.status === 'pass') continue;
        const field = ruleFields[rule.id] ?? (rule.type === 'image' || rule.type === 'video' ? 'mediaIds' : rule.type === 'postType' ? 'settings' : 'caption');
        if (rule.id.startsWith('caption-length-') && issues.some(i => i.field === 'caption' && i.severity === result.status)) continue;
        const suggestedFix = field === 'mediaIds' ? 'Review the attachments in Composer and select media that meets this requirement.'
            : rule.type === 'hashtag' ? 'Remove or replace the flagged or excess hashtags in the caption.' : result.message;
        issue('publish', rule.id, field, result.details ? `${result.message}: ${result.details}` : result.message, suggestedFix, result.status);
    }
    return report();
}
