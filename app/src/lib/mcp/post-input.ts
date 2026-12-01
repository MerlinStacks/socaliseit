import { z } from 'zod';

export const id = z.string().min(1).max(100);
// Operation-specific fields, including scheduling and account changes, never belong in settings.
export const settings = z.strictObject({
    postType: z.enum(['FEED', 'REEL', 'STORY', 'CAROUSEL', 'PIN', 'VIDEO', 'ARTICLE', 'THREAD']).optional(),
    pinTitle: z.string().max(100).optional(), pinLink: z.url().max(2048).optional(), boardId: id.optional(),
    videoTitle: z.string().max(100).optional(), youtubeCategory: id.optional(), youtubePlaylist: id.optional(),
    videoTags: z.array(z.string().max(100)).max(100).optional(),
    youtubePrivacy: z.enum(['public', 'private', 'unlisted']).optional(),
    madeForKids: z.boolean().optional(), embeddable: z.boolean().optional(),
    notifySubscribers: z.boolean().optional(), youtubeCommentsEnabled: z.boolean().optional(),
    tiktokPrivacyLevel: z.enum(['PUBLIC_TO_EVERYONE', 'MUTUAL_FOLLOW_FRIENDS', 'FOLLOWER_OF_CREATOR', 'SELF_ONLY']).optional(),
    tiktokContentDisclosure: z.boolean().optional(), tiktokBrandOrganic: z.boolean().optional(),
    tiktokBrandContent: z.boolean().optional(), tiktokIsAigc: z.boolean().optional(),
    tiktokComments: z.boolean().optional(), tiktokDuets: z.boolean().optional(), tiktokStitches: z.boolean().optional(),
    instagramShareToFeed: z.boolean().optional(), instagramComments: z.boolean().optional(),
    isTrialReel: z.boolean().optional(), altText: z.string().max(5000).optional(),
    location: z.string().max(1000).optional(), threadsTopicTag: z.string().max(50).optional(),
    threadsQuotePostId: id.optional(), linkedinVisibility: z.enum(['PUBLIC', 'CONNECTIONS']).optional(),
});

const requestIdInput = z.string().uuid().describe('Unique operation UUID. Reuse it with identical input on retries; never change it to retry an uncertain outcome.');
const caption = z.string().max(65_000);
const mediaIds = z.array(id).max(35).refine(ids => new Set(ids).size === ids.length, 'Duplicate media IDs');
const firstComment = z.string().max(10_000).optional();
const plannedFor = z.union([z.iso.date(), z.iso.datetime({ offset: true })])
    .refine(value => !value.startsWith('0000-') && Number.isFinite(Date.parse(value)), 'Use a valid calendar date or timestamp with a timezone')
    .describe('Planning only; never publishes or sends a publish reminder. YYYY-MM-DD places the draft at noon in the workspace timezone, or supply an ISO timestamp with Z or an explicit offset.');
const postContentInput = z.strictObject({
    accountId: id, caption: caption.default(''), mediaIds: mediaIds.default([]), firstComment, settings: settings.default({}),
});
export const draftContentInput = postContentInput.extend({ plannedFor: plannedFor.optional() });
export type DraftContent = z.infer<typeof draftContentInput>;
export const createDraftInput = draftContentInput.extend({ requestId: requestIdInput });
export const publishInput = postContentInput.extend({ requestId: requestIdInput });
export const editInput = z.strictObject({ requestId: requestIdInput, postId: id, caption: caption.optional(),
    mediaIds: mediaIds.optional(), firstComment, settings: settings.optional(),
    plannedFor: plannedFor.nullable().optional().describe('For a draft only: set a calendar planning date/time, or use null to remove it. Omit to preserve it.'),
    expectedRevision: z.iso.datetime({ precision: 3 }).optional().describe('Pass the exact revision from get_draft to reject stale edits.'),
});
export const scheduleInput = z.strictObject({ requestId: requestIdInput, postId: id,
    scheduledAt: z.iso.datetime({ offset: true }).describe('Future timestamp with a timezone (Z or an explicit UTC offset).') });
