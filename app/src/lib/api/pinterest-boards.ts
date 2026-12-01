/**
 * Pinterest boards API client
 *
 * Why: Both the API route and the commerce module need paginated board
 * fetching. Centralising here avoids a second, un-paginated copy that
 * silently drops boards for large accounts.
 *
 * Uses Pinterest API v5 `/boards` with bookmark-based pagination,
 * capped at 500 boards.
 */

import { logger } from '@/lib/logger';
import { PINTEREST_API_URL } from '@/lib/platform-api/constants';

/** Shape returned by Pinterest v5 `/boards`. */
interface PinterestApiBoardItem {
    id: string;
    name: string;
    description?: string;
    privacy: 'PUBLIC' | 'SECRET' | 'PROTECTED';
    pin_count?: number;
    follower_count?: number;
    media?: {
        image_cover_url?: string;
    };
}

interface PinterestBoardsApiResponse {
    items?: PinterestApiBoardItem[];
    bookmark?: string;
}

/** Cleaned board shape used across the app. */
export interface PinterestBoard {
    id: string;
    name: string;
    description?: string;
    privacy: 'PUBLIC' | 'SECRET' | 'PROTECTED';
    pinCount?: number;
    followerCount?: number;
    imageUrl?: string;
}
const MAX_BOARDS = 500;
const PAGE_SIZE = 100;

export class PinterestBoardError extends Error {
    constructor(readonly status: number, message: string) {
        super(message);
    }
}

function normalizeBoard(item: PinterestApiBoardItem): PinterestBoard {
    return {
        id: item.id,
        name: item.name,
        description: item.description || undefined,
        privacy: item.privacy ?? 'PUBLIC',
        pinCount: item.pin_count,
        followerCount: item.follower_count,
        imageUrl: item.media?.image_cover_url,
    };
}

async function readBoardResponse<T>(response: Response): Promise<T> {
    // Pinterest normally returns JSON, but an upstream proxy may return HTML.
    let data;
    try { data = await response.json(); } catch { /* handled below */ }
    if (!response.ok || !data || (data.code && data.message)) {
        const status = response.status >= 400 ? response.status : 502;
        const message = typeof data?.message === 'string' ? data.message : `Pinterest API error ${status}: ${response.statusText}`;
        logger.warn({ status, code: data?.code }, 'Pinterest boards request failed');
        throw new PinterestBoardError(status, message);
    }
    return data as T;
}

/** The current OAuth grant supports public boards; secret boards need separate scopes. */
export async function createPinterestBoard(accessToken: string, name: string): Promise<PinterestBoard> {
    const response = await fetch(`${PINTEREST_API_URL}/boards`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ name, privacy: 'PUBLIC' }),
    });
    const item = await readBoardResponse<PinterestApiBoardItem>(response);
    if (typeof item.id !== 'string' || !item.id || typeof item.name !== 'string' || !item.name) {
        throw new PinterestBoardError(502, 'Pinterest did not return the created board.');
    }
    return normalizeBoard(item);
}

/**
 * Fetch all boards for a Pinterest account via v5 API with pagination.
 *
 * Why: Pinterest paginates via `bookmark`; a single page only returns
 * up to 25 items by default. Without pagination, large accounts would
 * silently lose boards in the selector.
 *
 * @throws {Error} On Pinterest API errors or non-JSON responses.
 */
export async function fetchPinterestBoardsDirect(
    accessToken: string
): Promise<PinterestBoard[]> {
    const boards: PinterestBoard[] = [];
    let bookmark: string | undefined;

    do {
        const url = new URL(`${PINTEREST_API_URL}/boards`);
        url.searchParams.set('page_size', String(PAGE_SIZE));
        if (bookmark) {
            url.searchParams.set('bookmark', bookmark);
        }

        const response = await fetch(url.toString(), {
            headers: { Authorization: `Bearer ${accessToken}` },
        });

        const data = await readBoardResponse<PinterestBoardsApiResponse>(response);
        if (data.items) {
            boards.push(...data.items.map(normalizeBoard));
        }

        bookmark = data.bookmark;
    } while (bookmark && boards.length < MAX_BOARDS);

    // Alphabetical sort for deterministic UX
    boards.sort((a, b) => a.name.localeCompare(b.name));

    return boards;
}
