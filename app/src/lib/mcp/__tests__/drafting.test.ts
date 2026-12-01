// @vitest-environment node
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { POST } from '@/app/api/mcp/route';
import { generatePublishingKey } from '../auth';

const mocks = vi.hoisted(() => ({ key: vi.fn(), member: vi.fn(), account: vi.fn(), organization: vi.fn(),
    knowledge: vi.fn(), voice: vi.fn(), posts: vi.fn(), media: vi.fn(), reserve: vi.fn(), create: vi.fn() }));
vi.mock('@/lib/db', () => ({ db: {
    publishingApiKey: { findUnique: mocks.key }, organizationMember: { findUnique: mocks.member },
    socialAccount: { findFirst: mocks.account }, organization: { findUnique: mocks.organization },
    sebBrandKnowledge: { findUnique: mocks.knowledge }, brandVoice: { findUnique: mocks.voice }, post: { findMany: mocks.posts },
    media: { findMany: mocks.media, fields: { height: 'height-field-ref' } }, publishingRequest: { createMany: mocks.reserve },
} }));
vi.mock('@/lib/posts-service', () => ({ createPosts: mocks.create }));
vi.mock('@/lib/rate-limit', () => ({ checkRateLimit: async () => ({ allowed: true }) }));
vi.mock('@/lib/logger', () => ({ logger: { error: vi.fn() } }));

const example = 'Published copy. '.repeat(150);
const key = { id: 'drafter', userId: 'member', organizationId: 'org', scopes: ['read', 'manage_posts'], expiresAt: new Date('2099-01-01') };
const photo = { id: 'photo', filename: 'launch.png', width: 1080, height: 1350, size: 10000, mimeType: 'image/png', duration: null, transcodeStatus: null };
let client: Client;
async function call(name: string, args: Record<string, unknown>) {
    const result = await client.callTool({ name, arguments: args });
    expect(result.isError).toBe(false);
    return JSON.parse((result.content as { text: string }[])[0].text);
}
const tools = async () => (await client.listTools()).tools.map(tool => tool.name);

beforeEach(async () => {
    vi.resetAllMocks();
    mocks.key.mockResolvedValue(key);
    mocks.member.mockResolvedValue({ role: 'OWNER', user: {} });
    mocks.account.mockResolvedValue({ id: 'account', name: 'Shop', username: 'shop', platform: 'PINTEREST', accessToken: 'PRIVATE_TOKEN' });
    mocks.organization.mockResolvedValue({ name: 'Studio' });
    mocks.knowledge.mockResolvedValue({ audience: 'Local shoppers', bannedTopics: 'Delivery promises', voiceRules: 'Use plain language', pendingInsights: 'PRIVATE_SCAN' });
    mocks.voice.mockResolvedValue({ guidelines: 'Be specific', samples: ['Sample'], toneProfile: { emojiStyle: 'minimal', private: 'PRIVATE_TONE' } });
    mocks.posts.mockResolvedValue([{ caption: example, publishedAt: new Date(), platform: 'PINTEREST' }]);
    mocks.media.mockResolvedValue([photo]);
    client = new Client({ name: 'drafting-test', version: '1' });
    await client.connect(new StreamableHTTPClientTransport(new URL('http://localhost/api/mcp'), {
        requestInit: { headers: { Authorization: `Bearer ${generatePublishingKey().key}` } }, fetch: (url, init) => POST(new Request(url, init)),
    }));
});
afterEach(async () => { await client.close(); });

describe('drafting over Streamable HTTP', () => {
    it('gives a drafting key an account-scoped, bounded brief without publish, scheduling or upload tools', async () => {
        const names = await tools();
        expect(names).toEqual(expect.arrayContaining(['get_drafting_context', 'get_draft', 'validate_draft', 'create_draft', 'edit_post']));
        for (const name of ['schedule_post', 'publish_now', 'upload_media']) expect(names).not.toContain(name);
        const brief = await call('get_drafting_context', { accountId: 'account' });
        expect(brief).toMatchObject({ account: { id: 'account' }, workspaceName: 'Studio', brand: { audience: 'Local shoppers',
            guidelines: 'Be specific', voiceRules: 'Use plain language', bannedTopics: 'Delivery promises', tone: { emojiStyle: 'minimal' } },
            limits: { characterLimits: { caption: { max: 500 } }, supportedPostTypes: expect.arrayContaining(['PIN']) } });
        expect(brief.examples[0].caption).toBe(example.slice(0, 1200));
        expect(mocks.posts.mock.calls[0][0]).toMatchObject({ where: { organizationId: 'org', socialAccountId: 'account', status: 'PUBLISHED' }, take: 3 });
        expect(mocks.knowledge.mock.calls[0][0].select).not.toHaveProperty('pendingInsights');
        expect(JSON.stringify(brief)).not.toContain('PRIVATE_');
        mocks.account.mockResolvedValue(null);
        expect((await client.callTool({ name: 'get_drafting_context', arguments: { accountId: 'foreign' } })).isError).toBe(true);
        expect(mocks.account.mock.lastCall![0].where).toMatchObject({ organizationId: 'org', id: 'foreign', isActive: true, platform: { not: 'MANUAL' } });
        expect(mocks.knowledge).toHaveBeenCalledTimes(1);
    });

    it('distinguishes a saveable Pin from a publish-ready one without a write or reservation', async () => {
        const content = { accountId: 'account', caption: 'Doors open Friday', mediaIds: ['photo'], settings: { postType: 'PIN' } };
        const incomplete = await call('validate_draft', content);
        expect(incomplete).toMatchObject({ canSaveDraft: true, readyToPublish: false, issues: expect.arrayContaining([
            expect.objectContaining({ code: 'pinterest-board-required', field: 'settings.boardId', stage: 'publish', suggestedFix: expect.stringContaining('board') }),
        ]) });
        expect(await call('validate_draft', { ...content, settings: { ...content.settings, boardId: 'board' } })).toMatchObject({ canSaveDraft: true, readyToPublish: true });
        expect(await call('validate_draft', { ...content, caption: 'x'.repeat(501) })).toMatchObject({ canSaveDraft: false, readyToPublish: false,
            issues: expect.arrayContaining([expect.objectContaining({ field: 'caption', stage: 'save' })]) });
        mocks.media.mockResolvedValue([]);
        expect(await call('validate_draft', { ...content, mediaIds: ['foreign'] })).toMatchObject({ canSaveDraft: false, readyToPublish: false });
        expect(mocks.media.mock.lastCall![0].where).toEqual({ organizationId: 'org', id: { in: ['foreign'] } });
        expect((await client.callTool({ name: 'validate_draft', arguments: { ...content, autoPublish: true } })).isError).toBe(true);
        expect(mocks.reserve).not.toHaveBeenCalled();
        expect(mocks.create).not.toHaveBeenCalled();
    });

    it('checks video readiness and explicit disclosure choices for TikTok', async () => {
        mocks.account.mockResolvedValue({ id: 'account', platform: 'TIKTOK' });
        mocks.media.mockResolvedValue([{ ...photo, id: 'video', mimeType: 'video/mp4', duration: 10, transcodeStatus: 'processing' }]);
        const args = { accountId: 'account', caption: 'Preview', mediaIds: ['video'], settings: { tiktokContentDisclosure: true } };
        const report = await call('validate_draft', args);
        expect(report.canSaveDraft).toBe(true);
        expect(report.readyToPublish).toBe(false);
        expect(report.issues.map((i: { code: string }) => i.code)).toEqual(expect.arrayContaining(['media_not_ready', 'tiktok-privacy-required', 'tiktok-disclosure-incomplete']));
        mocks.media.mockResolvedValue([{ ...photo, id: 'video', mimeType: 'video/mp4', duration: 10, transcodeStatus: 'completed' }]);
        expect(await call('validate_draft', { ...args, settings: { ...args.settings, tiktokPrivacyLevel: 'SELF_ONLY', tiktokBrandOrganic: true } })).toMatchObject({ readyToPublish: true });
    });

    it.each(['2026-02-30', '2026-03-04T08:30:00', 'next Friday'])('rejects invalid or ambiguous draft planning dates before writing: %s', async plannedFor => {
        const args = { accountId: 'account', plannedFor, requestId: 'ad6d11bd-acae-4d59-a614-0f59924fc9c3' };
        expect((await client.callTool({ name: 'create_draft', arguments: args })).isError).toBe(true);
        expect(mocks.reserve).not.toHaveBeenCalled();
        expect(mocks.create).not.toHaveBeenCalled();
    });

    it('does not label an unsupported story format on a text account as ready to publish', async () => {
        mocks.account.mockResolvedValue({ id: 'account', platform: 'BLUESKY' });
        expect(await call('validate_draft', { accountId: 'account', settings: { postType: 'STORY' } })).toMatchObject({
            canSaveDraft: true, readyToPublish: false, issues: expect.arrayContaining([expect.objectContaining({ field: 'settings.postType' })]),
        });
        expect(await call('validate_draft', { accountId: 'account', caption: 'Doors open Friday' })).toMatchObject({ canSaveDraft: true, readyToPublish: true });
    });

    it('searches within the workspace before paging, including unused portrait media', async () => {
        const results = await call('list_media', { query: 'launch', type: 'image', usage: 'unused', orientation: 'portrait', limit: 4, offset: 4 });
        expect(results.media[0]).toMatchObject({ id: 'photo', width: 1080, height: 1350, transcodeStatus: null });
        const query = mocks.media.mock.lastCall![0];
        expect(query).toMatchObject({ where: { organizationId: 'org', mimeType: { startsWith: 'image/' }, posts: { none: { post: { organizationId: 'org' } } },
            width: { lt: 'height-field-ref' }, OR: expect.arrayContaining([{ filename: { contains: 'launch', mode: 'insensitive' } },
                { altText: { contains: 'launch', mode: 'insensitive' } }, { tags: { hasSome: ['launch'] } }]) }, take: 4, skip: 4 });
        expect(query.select).not.toHaveProperty('url');
        await call('list_media', {});
        expect(mocks.media.mock.lastCall![0]).toMatchObject({ where: { organizationId: 'org' }, skip: 0, take: 50 });
    });

    it('rechecks brand, draft, and media read permissions independently on each call', async () => {
        mocks.member.mockResolvedValue({ role: 'CUSTOM', user: {}, customRole: { organizationId: 'org',
            permissions: ['accounts.view', 'posts.create'].map(code => ({ permission: { code } })) } });
        const names = await tools();
        expect(names).toContain('validate_draft');
        for (const name of ['get_drafting_context', 'get_draft', 'list_media']) expect(names).not.toContain(name);
        expect((await client.callTool({ name: 'get_drafting_context', arguments: { accountId: 'account' } })).isError).toBe(true);
        expect((await client.callTool({ name: 'validate_draft', arguments: { accountId: 'account', mediaIds: ['photo'] } })).isError).toBe(true);
        expect(mocks.knowledge).not.toHaveBeenCalled();
        expect(mocks.media).not.toHaveBeenCalled();
        mocks.key.mockResolvedValue({ ...key, scopes: ['read'] });
        expect(await tools()).not.toContain('validate_draft');
    });
});
