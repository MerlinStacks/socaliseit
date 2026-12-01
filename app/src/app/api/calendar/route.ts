/**
 * Calendar API Route
 * Fetch posts by date range for calendar display
 */

import { NextRequest, NextResponse } from 'next/server';
import { auth } from '@/lib/auth';
import { db } from '@/lib/db';
import { getPostPermalink } from '@/lib/post-permalink';
import { calendarDateRange } from '@/lib/calendar-date-range';

export const dynamic = 'force-dynamic';
export const fetchCache = 'force-no-store';

/**
 * GET /api/calendar - Get posts for calendar view
 * Query params: start (ISO date), end (ISO date), view (week|month)
 */
export async function GET(request: NextRequest) {
    const session = await auth();

    if (!session?.user?.currentOrganizationId) {
        return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
    }

    const organizationId = session.user.currentOrganizationId;
    const { searchParams } = new URL(request.url);

    // Default to current week if no dates provided
    const startParam = searchParams.get('start');
    const endParam = searchParams.get('end');

    // Why: Must read timezone before computing "today" so problem posts
    // land on the correct calendar date in the user's local timezone
    const userTimezone = searchParams.get('timezone') || 'UTC';
    const today = new Date();
    let range;
    try {
        range = calendarDateRange(startParam, endParam, userTimezone, today);
    } catch {
        return NextResponse.json({ error: 'Invalid calendar date range or timezone' }, { status: 400 });
    }
    const { start, end } = range;

    // Calculate today's date for unscheduled drafts display
    const todayStr = today.toLocaleDateString('en-CA', { timeZone: userTimezone });
    const todayIsInRange = today >= start && today <= end;

    /**
     * Split into two queries for better index utilization:
     * 1. Date-range posts — hits @@index([organizationId, scheduledAt]) and @@index([organizationId, publishedAt])
     * 2. Problem posts — small result set (stuck, overdue, unscheduled) only when today is visible
     */
    const calendarInclude = {
        pillar: { select: { id: true, name: true, color: true } },
        socialAccount: { select: { platform: true, platformId: true, name: true, avatar: true } },
        media: {
            include: { media: { select: { thumbnailUrl: true, url: true } } },
            take: 1 as const
        },
        errors: {
            orderBy: { occurredAt: 'desc' as const },
            take: 1 as const,
            select: { errorHuman: true, suggestion: true, errorCode: true },
        },
    } as const;

    // Query 1: Date-range posts (index-friendly — simple range filters)
    const dateRangeQuery = db.post.findMany({
        where: {
            organizationId,
            OR: [
                { status: 'DRAFT', scheduledAt: { gte: start, lte: end } },
                { status: 'SCHEDULED', scheduledAt: { gte: start, lte: end } },
                { status: 'PUBLISHING', scheduledAt: { gte: start, lte: end } },
                { status: 'PUBLISHED', publishedAt: { gte: start, lte: end } },
                { isExternal: true, publishedAt: { gte: start, lte: end } },
                { status: 'FAILED', scheduledAt: { gte: start, lte: end } },
                { status: 'FAILED', scheduledAt: null, publishedAt: { gte: start, lte: end } },
            ]
        },
        orderBy: [{ scheduledAt: 'asc' }, { publishedAt: 'asc' }],
        include: calendarInclude,
    });

    // Query 2: Problem posts — only when today is in view range (tiny result set)
    const problemQuery = todayIsInRange
        ? db.post.findMany({
            where: {
                organizationId,
                OR: [
                    // Unscheduled drafts
                    { status: 'DRAFT', scheduledAt: null },
                    // Failed with no timestamps
                    { status: 'FAILED', scheduledAt: null, publishedAt: null },
                    // Keep overdue failures actionable after stuck publishing becomes FAILED.
                    { status: 'FAILED', scheduledAt: { lt: today } },
                    { status: 'FAILED', scheduledAt: null, publishedAt: { lt: today } },
                    // Overdue scheduled
                    { status: 'SCHEDULED', scheduledAt: { lt: new Date() } },
                    // Stuck publishing (>20 min)
                    { status: 'PUBLISHING', scheduledAt: { lt: new Date(Date.now() - 20 * 60 * 1000) } },
                    // Publish-now stuck (no scheduledAt)
                    { status: 'PUBLISHING', scheduledAt: null },
                    { status: 'SCHEDULED', scheduledAt: null },
                    // Catch-all: no timestamps
                    { scheduledAt: null, publishedAt: null },
                ]
            },
            orderBy: [{ scheduledAt: 'asc' }, { publishedAt: 'asc' }],
            include: calendarInclude,
        })
        : Promise.resolve([]);

    const [dateRangePosts, problemPosts] = await Promise.all([dateRangeQuery, problemQuery]);

    // Merge and deduplicate (problem posts may overlap with date-range results)
    const seenIds = new Set(dateRangePosts.map(p => p.id));
    const posts = [
        ...dateRangePosts,
        ...problemPosts.filter(p => !seenIds.has(p.id)),
    ];

    function normalizeCaption(caption: string) {
        return caption
            .toLowerCase()
            .replace(/https?:\/\/\S+/g, '')
            .replace(/[^\p{L}\p{N}\s#@']/gu, ' ')
            .replace(/\s+/g, ' ')
            .trim();
    }

    function captionsLikelyMatch(a: string, b: string) {
        const aCaption = normalizeCaption(a);
        const bCaption = normalizeCaption(b);
        if (!aCaption || !bCaption) return false;
        if (aCaption === bCaption) return true;
        if (aCaption.length >= 24 && bCaption.length >= 24 && (aCaption.startsWith(bCaption) || bCaption.startsWith(aCaption))) {
            return true;
        }

        const aTokens = new Set(aCaption.split(' ').filter(token => token.length > 2));
        const bTokens = new Set(bCaption.split(' ').filter(token => token.length > 2));
        if (aTokens.size === 0 || bTokens.size === 0) return false;

        let shared = 0;
        for (const token of aTokens) {
            if (bTokens.has(token)) shared++;
        }

        return shared / Math.max(aTokens.size, bTokens.size) >= 0.75;
    }

    function postMatchTime(post: (typeof posts)[number]) {
        return post.publishedAt || post.scheduledAt || post.createdAt;
    }

    function hasMatchingPlatformId(a: (typeof posts)[number], b: (typeof posts)[number]) {
        const aIds = [a.platformPostId, a.externalId].filter(Boolean);
        const bIds = [b.platformPostId, b.externalId].filter(Boolean);

        return aIds.some(id => bIds.includes(id));
    }

    function hasSamePlatformAccount(a: (typeof posts)[number], b: (typeof posts)[number]) {
        if (a.socialAccount?.platformId && b.socialAccount?.platformId) {
            return a.socialAccount.platformId === b.socialAccount.platformId;
        }

        if (a.socialAccountId && b.socialAccountId) {
            return a.socialAccountId === b.socialAccountId;
        }

        return true;
    }

    function isLikelySamePlatformPost(a: (typeof posts)[number], b: (typeof posts)[number]) {
        if (a.id === b.id) return true;
        // A draft is a distinct editorial entry, even if its caption and date match a synced live post.
        if (a.status === 'DRAFT' || b.status === 'DRAFT') return false;
        if (a.platform !== b.platform) return false;
        if (!hasSamePlatformAccount(a, b)) return false;

        if (hasMatchingPlatformId(a, b)) {
            return true;
        }

        if (a.isExternal === b.isExternal) return false;
        if (a.postType !== b.postType && a.postType !== 'FEED' && b.postType !== 'FEED') return false;
        if (!captionsLikelyMatch(a.caption, b.caption)) return false;

        const aTime = postMatchTime(a).getTime();
        const bTime = postMatchTime(b).getTime();
        return Math.abs(aTime - bTime) <= 6 * 60 * 60 * 1000;
    }

    function mergePlatformPost(a: (typeof posts)[number], b: (typeof posts)[number]) {
        const primary = !a.isExternal ? a : (!b.isExternal ? b : a);
        const secondary = primary.id === a.id ? b : a;

        return {
            ...primary,
            externalId: primary.externalId || secondary.externalId,
            externalUrl: primary.externalUrl || secondary.externalUrl,
            externalThumbnailUrl: primary.externalThumbnailUrl || secondary.externalThumbnailUrl,
            platformPostId: primary.platformPostId || secondary.platformPostId || primary.externalId || secondary.externalId,
            publishedAt: primary.publishedAt || secondary.publishedAt,
            syncedAt: primary.syncedAt || secondary.syncedAt,
            socialAccountId: primary.socialAccountId || secondary.socialAccountId,
            socialAccount: primary.socialAccount || secondary.socialAccount,
        };
    }

    const mergedPosts = posts.reduce<(typeof posts)>((merged, post) => {
        const duplicateIndex = merged.findIndex(existing => isLikelySamePlatformPost(existing, post));

        if (duplicateIndex === -1) {
            merged.push(post);
            return merged;
        }

        merged[duplicateIndex] = mergePlatformPost(merged[duplicateIndex], post);
        return merged;
    }, []);

    // Why: userTimezone is declared above (before todayStr) so problem posts
    // and date-grouped posts both use the same timezone

    // Group posts by date for calendar rendering
    const postsByDate: Record<string, Array<{
        id: string;
        time: string;
        plannedFor: string | null;
        caption: string;
        platform: string;
        status: string;
        thumbnail: string | null;
        pillarColor: string | null;
        isExternal: boolean;
        externalUrl: string | null;
        postType: string;
        accountName: string;
        isAiGenerated: boolean;
        dragKey: string;
        linkedGroupId?: string | null;
        platformPostId?: string | null;
        socialAccountId?: string;
        autoPublish: boolean;
        latestError?: { message: string; suggestion: string | null; errorCode?: string | null } | null;
    }>> = {};

    mergedPosts.forEach(post => {
        // Determine if this is a "problem post" that should appear on today's date
        const isUnscheduledDraft = post.status === 'DRAFT' && !post.scheduledAt;
        const isFailedNoTimestamp = post.status === 'FAILED' && !post.scheduledAt && !post.publishedAt;
        // Keep historical views intact, but surface unresolved failures in today's view.
        const failedDate = post.scheduledAt || post.publishedAt;
        const isOverdueFailed = todayIsInRange && post.status === 'FAILED' && failedDate && failedDate < today;
        const isOverdueScheduled = post.status === 'SCHEDULED' && post.scheduledAt && post.scheduledAt < today;
        const isStuckPublishing = post.status === 'PUBLISHING' && post.scheduledAt &&
            post.scheduledAt < new Date(Date.now() - 20 * 60 * 1000);
        // "Publish Now" posts that are stuck without scheduledAt
        const isPublishNowStuck = (post.status === 'PUBLISHING' || post.status === 'SCHEDULED') && !post.scheduledAt;

        const showOnToday = isUnscheduledDraft || isFailedNoTimestamp || isOverdueFailed || isOverdueScheduled || isStuckPublishing || isPublishNowStuck;

        // For problem posts, use today's date; otherwise use scheduled/published/created date
        const dateKey = showOnToday
            ? today
            : (post.scheduledAt || post.publishedAt || post.createdAt);
        if (!dateKey) return;

        // Why: Use timezone-aware date extraction for correct calendar grouping
        // toLocaleDateString with timeZone option returns the date in the user's local timezone
        const dateStr = showOnToday
            ? todayStr
            : dateKey.toLocaleDateString('en-CA', { timeZone: userTimezone });
        const isoString = dateKey.toISOString();

        if (!postsByDate[dateStr]) {
            postsByDate[dateStr] = [];
        }

        // Why: Each Post is now its own calendar entry with platform set directly
        const platform = post.platform?.toLowerCase() || 'unknown';
        // Older published posts saved the platform ID but dropped its URL.
        const externalUrl = post.externalUrl || (
            post.status === 'PUBLISHED'
                ? getPostPermalink(platform, post.platformPostId || post.externalId)
                : null
        );
        postsByDate[dateStr].push({
            id: post.id,
            time: isoString,
            plannedFor: post.status === 'DRAFT' ? post.scheduledAt?.toISOString() ?? null : null,
            caption: post.caption.slice(0, 60) + (post.caption.length > 60 ? '...' : ''),
            platform,
            status: post.status.toLowerCase(),
            thumbnail: post.isExternal
                ? post.externalThumbnailUrl
                : (post.media[0]?.media.thumbnailUrl || post.media[0]?.media.url || null),
            pillarColor: post.pillar?.color || null,
            isExternal: post.isExternal,
            externalUrl,
            postType: post.postType?.toLowerCase() || 'feed',
            accountName: post.socialAccount?.name || 'Unknown Account',
            isAiGenerated: post.isAiGenerated || false,
            dragKey: post.id,
            linkedGroupId: post.linkedGroupId,
            platformPostId: post.platformPostId || null,
            socialAccountId: post.socialAccountId || undefined,
            autoPublish: post.autoPublish ?? true,
            latestError: post.errors[0]
                ? { message: post.errors[0].errorHuman, suggestion: post.errors[0].suggestion, errorCode: post.errors[0].errorCode }
                : null,
        });
    });

    // Why: Sort each day's posts so AI-generated drafts appear below scheduled posts
    // This ensures user-created content has visual priority over AI suggestions
    Object.keys(postsByDate).forEach(dateKey => {
        postsByDate[dateKey].sort((a, b) => {
            // Non-AI posts come before AI-generated posts
            if (a.isAiGenerated !== b.isAiGenerated) {
                return a.isAiGenerated ? 1 : -1;
            }
            // Within the same category, sort by time (earlier first)
            return new Date(a.time).getTime() - new Date(b.time).getTime();
        });
    });

    return NextResponse.json({
        posts: postsByDate,
        dateRange: {
            start: start.toISOString(),
            end: end.toISOString()
        },
        totalPosts: mergedPosts.length
    }, {
        headers: {
            'Cache-Control': 'no-store, max-age=0',
        },
    });
}
