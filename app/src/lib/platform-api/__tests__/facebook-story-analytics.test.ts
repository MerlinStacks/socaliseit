import { beforeEach, describe, expect, it, vi } from 'vitest';
import { getFacebookPageAnalytics, getFacebookPostAnalytics, getFacebookStoryAnalytics } from '../facebook-api';
import { metaFetch } from '../meta-fetch';

vi.mock('@/lib/logger', () => ({ logger: { debug: vi.fn(), warn: vi.fn() } }));
vi.mock('../meta-fetch', () => ({ metaFetch: vi.fn(), metaJson: vi.fn() }));

function respond(body: unknown, status = 200) {
    vi.mocked(metaFetch).mockResolvedValue(new Response(JSON.stringify(body), { status }));
}

beforeEach(() => vi.resetAllMocks());

it('does not save zero followers when the page lookup failed', async () => {
    vi.mocked(metaFetch)
        .mockResolvedValueOnce(Response.json({ data: [{ name: 'page_views_total', values: [{ value: 7 }] }] }))
        .mockResolvedValueOnce(Response.json({ error: { message: 'Permission denied' } }, { status: 400 }))
        .mockResolvedValueOnce(Response.json({ data: [] }));
    expect(await getFacebookPageAnalytics('token', 'page')).toEqual({ success: false, error: 'Permission denied' });
});

it('does not report zero engagement when every post read fails', async () => {
    vi.mocked(metaFetch).mockImplementation(async () => Response.json({ error: { message: 'Unavailable' } }, { status: 503 }));
    expect(await getFacebookPostAnalytics('token', 'post')).toEqual({ success: false, error: 'Unavailable' });
});

it('retries a temporary Graph 400 once and accepts a real zero', async () => {
    vi.mocked(metaFetch)
        .mockResolvedValueOnce(Response.json({ error: { message: 'An unexpected error has occurred. Please retry your request later.' } }, { status: 400 }))
        .mockResolvedValueOnce(Response.json({ data: [{ name: 'story_total_media_view_unique', values: [{ value: 0 }] }] }));
    expect(await getFacebookStoryAnalytics('token', 'story')).toMatchObject({ success: true, data: { reach: 0 } });
    expect(metaFetch).toHaveBeenCalledTimes(2);
});

describe('Facebook story analytics', () => {
    it.each([200, 400])('preserves Graph errors with HTTP %s', async (status) => {
        respond({ error: { code: 190, message: 'Invalid OAuth access token' } }, status);
        expect(await getFacebookStoryAnalytics('token', 'story-1')).toEqual({
            success: false, error: 'Invalid OAuth access token', errorCode: '190',
        });
    });

    it('rejects HTTP failures even when the body contains metrics', async () => {
        respond({ data: [{ name: 'total_unique_impressions', values: [{ value: 12 }] }] }, 503);
        expect(await getFacebookStoryAnalytics('token', 'story-1')).toEqual({
            success: false, error: 'Facebook API returned 503', errorCode: '503',
        });
    });

    it('preserves transport failures', async () => {
        vi.mocked(metaFetch).mockRejectedValue(new Error('Network unavailable'));
        expect(await getFacebookStoryAnalytics('token', 'story-1')).toEqual({
            success: false, error: 'Network unavailable',
        });
    });

    it('rejects an invalid JSON response', async () => {
        vi.mocked(metaFetch).mockResolvedValue(new Response('not json'));
        expect(await getFacebookStoryAnalytics('token', 'story-1')).toMatchObject({ success: false });
    });

    it.each([
        {},
        { data: [] },
        { data: [{ name: 'other_metric', values: [{ value: 5 }] }] },
        { data: [{ name: 'total_unique_impressions' }] },
        { data: [{ name: 'total_unique_impressions', values: [] }] },
        { data: [{ name: 'total_unique_impressions', values: [{}] }] },
        { data: [{ name: 'total_unique_impressions', values: [{ value: null }] }] },
        { data: [{ name: 'total_unique_impressions', values: [{ value: '0' }] }] },
    ])('rejects unavailable reach: %j', async (body) => {
        respond(body);
        expect(await getFacebookStoryAnalytics('token', 'story-1')).toEqual({
            success: false, error: 'Facebook story insights unavailable',
        });
    });

    it.each([0, 42])('returns genuine reach %s without claiming views are available', async (reach) => {
        respond({ data: [{ name: 'story_total_media_view_unique', values: [{ value: reach }] }] });
        const result = await getFacebookStoryAnalytics('token', 'story-1');
        expect(result).toMatchObject({ success: true, data: { impressions: reach, reach, comments: 0 } });
        expect(result.data?.platformMetrics).toEqual({ storyMetrics: { reach } });
        expect(metaFetch).toHaveBeenCalledWith('token', expect.stringContaining('/story-1/insights?metric=story_total_media_view_unique'));
    });
});
