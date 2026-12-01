import { renderHook } from '@testing-library/react';
import { expect, it, vi } from 'vitest';
import { handleGetPost } from '@/app/api/posts/[id]/post-handlers';
import { useComposeDraft, type UseComposeDraftProps } from '../use-compose-draft';

const { findPost } = vi.hoisted(() => ({ findPost: vi.fn() }));
vi.mock('@/lib/db', () => ({ db: { post: { findUnique: findPost } } }));
vi.mock('@/lib/queue', () => ({}));
vi.mock('@/lib/cache', () => ({}));
vi.mock('@/lib/services/platform-analytics-sync', () => ({}));
vi.mock('@/components/compose/customization-panel', () => ({ getDefaultPlatformSettings: () => ({}) }));
vi.mock('@/components/ui/toast', () => ({ toast: vi.fn() }));

it('preserves stored image dimensions from an Instagram draft through to the editor', async () => {
    const image = { id: 'portrait', url: '/api/uploads/portrait.jpg', mimeType: 'image/jpeg', size: 180000 };
    findPost.mockResolvedValue({
        id: 'draft', organizationId: 'org', socialAccountId: 'ig', platform: 'INSTAGRAM',
        status: 'DRAFT', postType: 'CAROUSEL', createdAt: new Date(), updatedAt: new Date(), hashtags: [], errors: [],
        media: [{ media: { ...image, width: 1080, height: 1350 } }, { media: { ...image, id: 'legacy', width: null, height: null } }],
    });
    const response = await handleGetPost({ id: 'draft', organizationId: 'org', userId: 'user', userName: 'User' });
    expect(findPost.mock.calls[0][0].include.media.include.media.select).toMatchObject({ width: true, height: true });
    const setMedia = vi.fn<UseComposeDraftProps['setMedia']>();
    const props: UseComposeDraftProps = {
        editPostId: 'draft', initialPostData: await response.json(), accounts: [{ id: 'ig', name: 'IG', platform: 'instagram', isActive: true }],
        setMedia, setCaption: vi.fn(), setFirstComment: vi.fn(), setSelectedAccountIds: vi.fn(), setAccountSettings: vi.fn(),
        setEditPostStatus: vi.fn(), setEditPostUpdatedAt: vi.fn(), setEditPostLatestError: vi.fn(), setSelectedDate: vi.fn(), setScheduledTime: vi.fn(),
    };
    renderHook(() => useComposeDraft(props));
    expect(setMedia.mock.calls[0][0]).toMatchObject([
        { id: 'portrait', width: 1080, height: 1350 }, { id: 'legacy', width: undefined, height: undefined },
    ]);
});
