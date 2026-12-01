// @vitest-environment node
import { randomUUID } from 'node:crypto';
import { afterAll, describe, expect, it, vi } from 'vitest';

const url = process.env.ACCOUNT_LIFECYCLE_TEST_DATABASE_URL;
describe.skipIf(!url)('publishing account lifecycle against migrated PostgreSQL', () => {
    afterAll(() => vi.unstubAllEnvs());

    it('pauses work on disconnect and relinks only the original provider identity', async () => {
        vi.stubEnv('DATABASE_URL', url!);
        const { db } = await import('@/lib/db');
        const { disconnectPublishingAccount, relinkOrphanedPosts } = await import('../relink-orphaned-posts');
        const org = await db.organization.create({ data: { name: 'Account lifecycle fixture', slug: randomUUID() } });
        const organizationId = org.id;
        try {
            const connect = (platformId: string) => db.socialAccount.create({ data: {
                organizationId, platform: 'FACEBOOK', platformId, name: platformId, accessToken: 'fixture',
            } });
            const original = await connect('provider-a');
            const post = await db.post.create({ data: { organizationId, socialAccountId: original.id,
                platform: 'FACEBOOK', caption: 'Scheduled creative', status: 'SCHEDULED', autoPublish: true,
                scheduledAt: new Date(Date.now() + 86_400_000) } });
            expect(await disconnectPublishingAccount(organizationId, original.id)).toEqual({ pausedPosts: 1 });
            expect(await db.post.findUnique({ where: { id: post.id } })).toMatchObject({
                socialAccountId: null, disconnectedPlatformAccountId: 'provider-a', status: 'DRAFT', scheduledAt: null, autoPublish: false,
            });
            const different = await connect('provider-b');
            expect(await relinkOrphanedPosts(organizationId, different.id, 'FACEBOOK')).toBe(0);
            const restored = await connect('provider-a');
            expect(await relinkOrphanedPosts(organizationId, restored.id, 'FACEBOOK')).toBe(1);
            expect(await db.post.findUnique({ where: { id: post.id } })).toMatchObject({
                socialAccountId: restored.id, disconnectedPlatformAccountId: null, caption: 'Scheduled creative',
                status: 'DRAFT', scheduledAt: null, autoPublish: false,
            });
        } finally {
            await db.organization.delete({ where: { id: organizationId } });
            await db.$disconnect();
        }
    });
});
