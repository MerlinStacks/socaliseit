import { db } from '@/lib/db';
import { createRouteLogger } from '@/lib/logger';
import type { Platform } from '@/generated/prisma/enums';

const log = createRouteLogger('Service', 'publishing-account-lifecycle');

/** Retain the exact provider identity and stop pending work before the FK is cleared. */
export async function disconnectPublishingAccount(organizationId: string, accountId: string) {
    return db.$transaction(async tx => {
        // Prevent new post references until account removal and schedule updates commit.
        const [account] = await tx.$queryRaw<{ platformId: string }[]>`
            SELECT "platformId" FROM "SocialAccount"
            WHERE id = ${accountId} AND "organizationId" = ${organizationId} FOR UPDATE`;
        if (!account) return null;

        const owned = { organizationId, socialAccountId: accountId };
        await tx.post.updateMany({ where: owned, data: { disconnectedPlatformAccountId: account.platformId } });
        const paused = await tx.post.updateMany({
            where: { ...owned, status: 'SCHEDULED', platformPostId: null },
            data: { status: 'DRAFT', scheduledAt: null, autoPublish: false },
        });
        await tx.publishingQueueItem.updateMany({
            where: { organizationId, queue: { socialAccountId: accountId }, status: { in: ['PENDING', 'SCHEDULED', 'FAILED'] } },
            data: { status: 'CANCELLED', scheduledAt: null, error: 'The publishing account was disconnected. Review and schedule again.' },
        });
        await tx.socialAccount.delete({ where: { id: accountId, organizationId } });
        return { pausedPosts: paused.count };
    });
}

/** Reattach only an exact match. Reconnection never restores a schedule or queues work. */
export async function relinkOrphanedPosts(organizationId: string, socialAccountId: string, platform: Platform) {
    try {
        const account = await db.socialAccount.findFirst({
            where: { id: socialAccountId, organizationId, platform, isActive: true },
            select: { platformId: true },
        });
        if (!account?.platformId) return 0;
        const { count } = await db.post.updateMany({
            where: { organizationId, platform, socialAccountId: null, disconnectedPlatformAccountId: account.platformId,
                status: { in: ['DRAFT', 'PUBLISHED', 'FAILED'] } },
            data: { socialAccountId, disconnectedPlatformAccountId: null },
        });
        return count;
    } catch (err) {
        log.error({ err, organizationId, socialAccountId, platform }, 'Could not relink posts to their original account');
        return 0;
    }
}
