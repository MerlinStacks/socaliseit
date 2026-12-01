// @vitest-environment node
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { NextRequest } from 'next/server';
import { GET } from '../route';

const mocks = vi.hoisted(() => ({ findMany: vi.fn(), auth: vi.fn() }));
vi.mock('@/lib/db', () => ({ db: { post: { findMany: mocks.findMany } } }));
vi.mock('@/lib/auth', () => ({ auth: mocks.auth }));

const post = {
    id: 'stuck-tiktok', organizationId: 'org', caption: 'Video awaiting upload',
    platform: 'TIKTOK', status: 'FAILED', scheduledAt: new Date('2026-09-20T10:00:00Z'),
    publishedAt: null, createdAt: new Date('2026-09-20T09:00:00Z'),
    platformPostId: null, externalId: null, isExternal: false,
    media: [], errors: [{ errorHuman: 'TikTok received no video bytes before the upload session expired.', suggestion: 'Retry publishing.' }],
};

function request(start: string, end: string, timezone = 'UTC') {
    return new NextRequest(`http://localhost/api/calendar?${new URLSearchParams({ start, end, timezone })}`);
}

beforeEach(() => {
    vi.resetAllMocks();
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2026-09-28T15:00:00Z'));
    mocks.auth.mockResolvedValue({ user: { currentOrganizationId: 'org' } });
});
afterEach(() => { vi.useRealTimers(); vi.unstubAllEnvs(); });

describe('published Pinterest links', () => {
    it.each([
        ['989103136939325202', null, null, 'https://www.pinterest.com/pin/989103136939325202/'],
        [null, '989103136939325202', null, 'https://www.pinterest.com/pin/989103136939325202/'],
        ['989103136939325202', null, 'https://au.pinterest.com/pin/989103136939325202/', 'https://au.pinterest.com/pin/989103136939325202/'],
        [null, null, null, null],
        ['invalid-id', null, null, null],
    ])('resolves saved pin links (%s, %s, %s)', async (platformPostId, externalId, externalUrl, expected) => {
        mocks.findMany.mockResolvedValueOnce([{
            ...post, platform: 'PINTEREST', status: 'PUBLISHED', errors: [],
            platformPostId, externalId, externalUrl,
        }]);
        const data = await (await GET(request('2026-09-20', '2026-09-20'))).json();
        expect(data.posts['2026-09-20'][0].externalUrl).toBe(expected);
    });
});

describe('failed post calendar visibility', () => {
    it('keeps a dated draft on its local planning day even with an identical published post', async () => {
        const at = new Date('2026-10-02T23:30:00Z');
        mocks.findMany.mockResolvedValueOnce([
            { ...post, id: 'planned', status: 'DRAFT', autoPublish: false, scheduledAt: at, errors: [] },
            { ...post, id: 'live', status: 'PUBLISHED', scheduledAt: null, publishedAt: at, isExternal: true, errors: [] },
        ]);
        const result = await (await GET(request('2026-10-03', '2026-10-03', 'Australia/Sydney'))).json();
        expect(Object.keys(result.posts)).toEqual(['2026-10-03']);
        expect(result.posts['2026-10-03']).toEqual(expect.arrayContaining([
            expect.objectContaining({ id: 'planned', plannedFor: at.toISOString(), status: 'draft', autoPublish: false }),
            expect.objectContaining({ id: 'live', plannedFor: null, status: 'published' }),
        ]));
    });
    const todayViews = ['UTC', 'Australia/Sydney', 'America/Los_Angeles'].flatMap(serverTimezone => [
        { serverTimezone, timezone: 'UTC', day: '2026-09-28', start: '2026-09-28T00:00:00.000Z', end: '2026-09-28T23:59:59.999Z' },
        { serverTimezone, timezone: 'Australia/Sydney', day: '2026-09-29', start: '2026-09-28T14:00:00.000Z', end: '2026-09-29T13:59:59.999Z' },
        { serverTimezone, timezone: 'America/Los_Angeles', day: '2026-09-28', start: '2026-09-28T07:00:00.000Z', end: '2026-09-29T06:59:59.999Z' },
    ]);
    it.each(todayViews)('shows failures on $day in $timezone with server TZ=$serverTimezone', async view => {
        vi.stubEnv('TZ', view.serverTimezone);
        mocks.findMany.mockResolvedValueOnce([]).mockResolvedValueOnce([post]);
        const response = await GET(request(view.day, view.day, view.timezone));
        expect(response.status).toBe(200);
        const data = await response.json();
        expect(mocks.findMany).toHaveBeenCalledTimes(2);
        expect(mocks.findMany.mock.calls[0][0].where.OR[0].scheduledAt).toEqual({
            gte: new Date(view.start), lte: new Date(view.end),
        });
        expect(data.posts[view.day][0].id).toBe(post.id);
    });
    it('fetches overdue failures and keeps them on today after publishing expires', async () => {
        mocks.findMany.mockResolvedValueOnce([]).mockResolvedValueOnce([post]);
        const response = await GET(request('2026-09-28', '2026-09-28'));
        const data = await response.json();
        expect(mocks.findMany.mock.calls[1][0].where).toMatchObject({
            organizationId: 'org', OR: expect.arrayContaining([
                { status: 'FAILED', scheduledAt: { lt: new Date() } },
                { status: 'FAILED', scheduledAt: null, publishedAt: { lt: new Date() } },
            ]),
        });
        expect(data.posts['2026-09-28']).toEqual([expect.objectContaining({
            id: post.id, status: 'failed', latestError: {
                message: post.errors[0].errorHuman, suggestion: 'Retry publishing.',
            },
        })]);
    });

    it('keeps failures on their original date when viewing history', async () => {
        mocks.findMany.mockResolvedValueOnce([post]);
        const data = await (await GET(request('2026-09-20', '2026-09-20'))).json();
        expect(mocks.findMany).toHaveBeenCalledTimes(1);
        expect(data.posts['2026-09-20'][0].id).toBe(post.id);
        expect(data.posts['2026-09-28']).toBeUndefined();
    });

    it('deduplicates the failed post and uses the viewer timezone for today', async () => {
        mocks.findMany.mockResolvedValueOnce([post]).mockResolvedValueOnce([post]);
        const data = await (await GET(request('2026-09-01', '2026-09-30', 'Australia/Sydney'))).json();
        expect(data.totalPosts).toBe(1);
        expect(Object.keys(data.posts)).toEqual(['2026-09-29']);
        expect(data.posts['2026-09-29']).toHaveLength(1);
    });
    it.each([
        ['not-a-date', '2026-09-28', 'UTC'],
        ['2026-09-29', '2026-09-28', 'UTC'],
        ['2026-09-28', '2026-09-28', 'Not/A_Timezone'],
    ])('rejects invalid dates/timezones before accessing posts', async (start, end, timezone) => {
        expect((await GET(request(start, end, timezone))).status).toBe(400);
        expect(mocks.findMany).not.toHaveBeenCalled();
    });
});
