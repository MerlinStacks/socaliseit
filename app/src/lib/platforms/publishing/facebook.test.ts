import { afterEach, expect, it, vi } from 'vitest';
import { publishToFacebook } from './facebook';
import { classifyError } from '@/lib/resilience/retry-strategy';
import { getUserFriendlyError } from '@/lib/error-messages';

vi.mock('@/lib/logger', () => ({ logger: { info: vi.fn(), warn: vi.fn(), error: vi.fn() } }));

const publish = () => publishToFacebook({
    platform: 'facebook', id: 'account', accountId: 'page', accessToken: 'token',
    accountName: 'Page', tokenExpiresAt: new Date(), isConnected: true,
}, { postType: 'story', mediaType: 'image', mediaUrls: ['https://example.com/image.jpg'], caption: '' });

const rejection = () => Response.json({ error: {
    type: 'OAuthException', code: 2, error_subcode: 1363141, is_transient: false,
    message: 'Service temporarily unavailable',
} }, { status: 400 });

function upload() {
    const request = vi.fn().mockResolvedValueOnce(Response.json({ id: 'photo' }));
    vi.stubGlobal('fetch', request);
    return request;
}

afterEach(() => vi.unstubAllGlobals());

it('retries only story creation with the original photo after explicit rejection', async () => {
    const request = upload().mockResolvedValueOnce(rejection()).mockResolvedValueOnce(Response.json({ post_id: 'story' }));
    expect(await publish()).toEqual({ success: true, postId: 'story' });
    expect(request).toHaveBeenCalledTimes(3);
    expect(request.mock.calls[1][0]).toMatch(/\/photo_stories$/);
    expect(JSON.parse(request.mock.calls[1][1].body)).toEqual({ photo_id: 'photo' });
    expect(request.mock.calls[2]).toEqual(request.mock.calls[1]);
});

it('stops after one retry and reports a service failure rather than expired credentials', async () => {
    const request = upload().mockResolvedValueOnce(rejection()).mockResolvedValueOnce(rejection());
    const result = await publish();
    expect(request).toHaveBeenCalledTimes(3);
    expect(result.success).toBe(false);
    expect(classifyError(result.error).category).toBe('server_error');
    expect(getUserFriendlyError(result.error).category).toBe('platform');
});

it('does not replay an ambiguous write', async () => {
    const request = upload().mockRejectedValueOnce(new Error('Connection lost'));
    expect((await publish()).success).toBe(false);
    expect(request).toHaveBeenCalledTimes(2);
});

it('does not retry a real token failure', async () => {
    const request = upload().mockResolvedValueOnce(Response.json({ error: { type: 'OAuthException', code: 190 } }, { status: 400 }));
    const result = await publish();
    expect(classifyError(result.error).category).toBe('auth');
    expect(request).toHaveBeenCalledTimes(2);
});
