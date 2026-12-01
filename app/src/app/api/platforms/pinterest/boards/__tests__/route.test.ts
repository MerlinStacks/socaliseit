// @vitest-environment node
import { NextRequest } from 'next/server';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { GET, POST } from '../route';

const mocks = vi.hoisted(() => ({
    auth: vi.fn(), permission: vi.fn(), account: vi.fn(), token: vi.fn(), refresh: vi.fn(),
    cached: vi.fn(), invalidate: vi.fn(), upsert: vi.fn(), pinterest: vi.fn(),
}));
vi.mock('@/lib/auth', () => ({ auth: mocks.auth }));
vi.mock('@/lib/auth/with-permission', () => ({ hasPermission: mocks.permission, PERMISSIONS: { POSTS_PUBLISH: 'posts.publish' } }));
vi.mock('@/lib/db', () => ({ db: { socialAccount: { findFirst: mocks.account }, pinterestBoardCache: {
    findUnique: mocks.cached, deleteMany: mocks.invalidate, upsert: mocks.upsert,
} } }));
vi.mock('@/lib/services/token-service', () => ({ ensureValidToken: mocks.token, handle401Error: mocks.refresh }));
vi.mock('@/lib/logger', () => ({ logger: { info: vi.fn(), warn: vi.fn(), error: vi.fn() } }));

const url = 'http://localhost/api/platforms/pinterest/boards?accountId=account';
const post = (body = '{"name":"  Summer recipes  "}') => POST(new NextRequest(url, { method: 'POST', body }));
const created = { id: '123', name: 'Summer recipes', privacy: 'PUBLIC', pin_count: 0 };

beforeEach(() => {
    vi.resetAllMocks();
    mocks.auth.mockResolvedValue({ user: { id: 'user', currentOrganizationId: 'org' } });
    mocks.permission.mockResolvedValue(true);
    mocks.account.mockResolvedValue({ id: 'account' });
    mocks.token.mockResolvedValue({ success: true, accessToken: 'account-token' });
    mocks.invalidate.mockResolvedValue({ count: 0 });
    vi.stubGlobal('fetch', mocks.pinterest);
});
afterEach(() => vi.unstubAllGlobals());

describe('Pinterest board creation', () => {
    it('creates on the scoped account and invalidates its list, including a previously cached empty list', async () => {
        const cached = { boards: [], cachedAt: new Date(), expiresAt: new Date(Date.now() + 60_000) };
        mocks.cached.mockResolvedValue(cached);
        mocks.invalidate.mockImplementation(async () => { mocks.cached.mockResolvedValue(null); });
        expect((await (await GET(new NextRequest(url))).json()).fromCache).toBe(true);
        mocks.pinterest.mockResolvedValueOnce(Response.json(created, { status: 201 }));
        const response = await post();
        expect(response.status).toBe(201);
        const board = { id: '123', name: 'Summer recipes', privacy: 'PUBLIC', pinCount: 0 };
        expect(await response.json()).toEqual({ board });
        expect(mocks.account).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'account', organizationId: 'org', platform: 'PINTEREST' } }));
        expect(mocks.token).toHaveBeenCalledWith('account');
        expect(mocks.pinterest).toHaveBeenCalledWith('https://api.pinterest.com/v5/boards', {
            method: 'POST', headers: { Authorization: 'Bearer account-token', 'Content-Type': 'application/json' },
            body: JSON.stringify({ name: 'Summer recipes', privacy: 'PUBLIC' }),
        });
        expect(mocks.invalidate).toHaveBeenCalledWith({ where: { socialAccountId: 'account' } });
        mocks.pinterest.mockResolvedValueOnce(Response.json({ items: [created] }));
        expect(await (await GET(new NextRequest(url))).json()).toMatchObject({ fromCache: false, boards: [board] });
    });

    it('requires a session, publishing permission and a Pinterest account in the current workspace', async () => {
        mocks.auth.mockResolvedValueOnce(null);
        expect((await post()).status).toBe(401);
        mocks.permission.mockResolvedValueOnce(false);
        expect((await post()).status).toBe(403);
        expect(mocks.permission).toHaveBeenCalledWith('org', 'user', 'posts.publish');
        expect(mocks.account).not.toHaveBeenCalled();
        mocks.account.mockResolvedValueOnce(null);
        expect((await post()).status).toBe(404);
        expect(mocks.token).not.toHaveBeenCalled();
        expect(mocks.pinterest).not.toHaveBeenCalled();
    });

    it.each(['invalid JSON', '{}', '{"name":"  "}', JSON.stringify({ name: 'a'.repeat(51) }), '{"name":"Private","privacy":"SECRET"}'])(
        'rejects invalid board input (%s) before contacting Pinterest', async body => {
            expect((await post(body)).status).toBe(400);
            expect(mocks.pinterest).not.toHaveBeenCalled();
        }
    );

    it('retries a rejected token once and reports creation even if cache invalidation fails', async () => {
        mocks.pinterest.mockResolvedValueOnce(new Response(null, { status: 401 })).mockResolvedValueOnce(Response.json(created));
        mocks.refresh.mockResolvedValueOnce({ success: true, accessToken: 'refreshed' });
        mocks.invalidate.mockRejectedValueOnce(new Error('Cache unavailable'));
        expect((await post()).status).toBe(201);
        expect(mocks.pinterest.mock.calls[1][1].headers.Authorization).toBe('Bearer refreshed');
        expect(mocks.pinterest).toHaveBeenCalledTimes(2);
    });

    it('explains a denied Pinterest grant without retrying the write', async () => {
        mocks.pinterest.mockResolvedValueOnce(Response.json({ message: 'Insufficient scope' }, { status: 403 }));
        const response = await post();
        expect(response.status).toBe(403);
        expect(await response.json()).toMatchObject({ needsReconnect: true, error: expect.stringMatching(/reconnect/i) });
        expect(mocks.refresh).not.toHaveBeenCalled();
        expect(mocks.invalidate).not.toHaveBeenCalled();
    });

    it('does not replay an ambiguous write or fabricate a board', async () => {
        mocks.pinterest.mockResolvedValueOnce(Response.json({}, { status: 201 }));
        expect((await post()).status).toBe(502);
        expect(mocks.pinterest).toHaveBeenCalledTimes(1);
        expect(mocks.invalidate).not.toHaveBeenCalled();
    });
});
