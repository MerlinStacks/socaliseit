/**
 * Pinterest Boards API
 * List and create boards for a connected Pinterest account.
 *
 * Why: Required for Pinterest posts — pins must be added to a board.
 *
 * Caching: Boards are cached for 24 hours to prevent rate limiting.
 * Use ?refresh=true to force a fresh fetch from Pinterest API.
 */

import { NextRequest, NextResponse } from 'next/server';
import { z } from 'zod';
import { auth } from '@/lib/auth';
import { hasPermission, PERMISSIONS } from '@/lib/auth/with-permission';
import { db } from '@/lib/db';
import { logger } from '@/lib/logger';
import { parseJsonBody } from '@/lib/parse-json-body';
import { ensureValidToken, handle401Error, type TokenResult } from '@/lib/services/token-service';
import { PLATFORM_LIMITS } from '@/lib/validation/limits';
import {
    createPinterestBoard,
    fetchPinterestBoardsDirect,
    PinterestBoardError,
    type PinterestBoard,
} from '@/lib/api/pinterest-boards';

/** Cache TTL: 24 hours in milliseconds */
const CACHE_TTL_MS = 24 * 60 * 60 * 1000;
const maxNameLength = PLATFORM_LIMITS.pinterest.boardName.max;
const createBoardBody = z.strictObject({ name: z.string().trim().min(1).max(maxNameLength) });

async function resolveAccount(request: NextRequest, write = false) {
    const session = await auth();
    const organizationId = session?.user?.currentOrganizationId;
    if (!organizationId || !session?.user?.id) {
        return NextResponse.json({ error: 'Unauthorized' }, { status: 401 });
    }
    const accountId = request.nextUrl.searchParams.get('accountId')?.trim();
    if (!accountId) {
        return NextResponse.json({ error: 'Account ID is required' }, { status: 400 });
    }
    // Creating a public board takes effect immediately, even when composing a draft.
    if (write && !await hasPermission(organizationId, session.user.id, PERMISSIONS.POSTS_PUBLISH)) {
        return NextResponse.json({ error: 'Publishing permission is required to create a Pinterest board.' }, { status: 403 });
    }
    const account = await db.socialAccount.findFirst({
        where: { id: accountId, organizationId, platform: 'PINTEREST' },
        select: { id: true },
    });
    return account ?? NextResponse.json({ error: 'Pinterest account not found' }, { status: 404 });
}

function accessToken(result: TokenResult) {
    if (result.success && result.accessToken) return result.accessToken;
    throw new PinterestBoardError(result.needsReconnect ? 401 : 503, result.error || 'Pinterest authentication is unavailable.');
}

async function withBoardToken<T>(accountId: string, operation: (token: string) => Promise<T>) {
    const token = accessToken(await ensureValidToken(accountId));
    try {
        return await operation(token);
    } catch (error) {
        // Only retry a confirmed 401. A timed-out POST may already have created the board.
        if (!(error instanceof PinterestBoardError) || error.status !== 401) throw error;
        return operation(accessToken(await handle401Error(accountId, error.message)));
    }
}

function boardErrorResponse(error: unknown, fallback: string) {
    if (error instanceof PinterestBoardError) {
        if (error.status === 401 || error.status === 403) {
            return NextResponse.json({
                error: 'Pinterest denied access. Reconnect your Pinterest account with board permissions in Settings.',
                needsReconnect: true,
            }, { status: error.status });
        }
        if (error.status >= 400 && error.status < 500) {
            return NextResponse.json({ error: error.message }, { status: error.status });
        }
    }
    logger.error({ err: error }, fallback);
    return NextResponse.json({ error: fallback }, { status: error instanceof PinterestBoardError ? error.status : 500 });
}

/**
 * GET /api/platforms/pinterest/boards
 * Query params:
 *   - accountId: Social account ID for the Pinterest account
 *   - refresh: If 'true', bypasses cache and fetches fresh data
 */
export async function GET(request: NextRequest) {
    try {
        const account = await resolveAccount(request);
        if (account instanceof NextResponse) return account;
        const accountId = account.id;
        const forceRefresh = request.nextUrl.searchParams.get('refresh') === 'true';

        // Check cache first (unless force refresh requested)
        if (!forceRefresh) {
            const cachedData = await db.pinterestBoardCache.findUnique({
                where: { socialAccountId: accountId },
            });

            if (cachedData && new Date() < cachedData.expiresAt) {
                logger.info({ accountId, cachedAt: cachedData.cachedAt }, 'Returning cached Pinterest boards');
                return NextResponse.json({
                    boards: cachedData.boards as unknown as PinterestBoard[],
                    fromCache: true,
                    cachedAt: cachedData.cachedAt,
                });
            }
        }

        const boards = await withBoardToken(accountId, fetchPinterestBoardsDirect);

        // Persist to cache — Prisma Json field accepts plain objects directly
        const now = new Date();
        const expiresAt = new Date(now.getTime() + CACHE_TTL_MS);

        await db.pinterestBoardCache.upsert({
            where: { socialAccountId: accountId },
            create: {
                socialAccountId: accountId,
                boards: JSON.parse(JSON.stringify(boards)),
                cachedAt: now,
                expiresAt,
            },
            update: {
                boards: JSON.parse(JSON.stringify(boards)),
                cachedAt: now,
                expiresAt,
            },
        });

        logger.info({ accountId, boardCount: boards.length }, 'Fetched and cached Pinterest boards');

        return NextResponse.json({
            boards,
            fromCache: false,
            cachedAt: now,
        });
    } catch (error) {
        return boardErrorResponse(error, 'Failed to fetch Pinterest boards');
    }
}

/** POST /api/platforms/pinterest/boards?accountId=...  { name: string } */
export async function POST(request: NextRequest) {
    try {
        const account = await resolveAccount(request, true);
        if (account instanceof NextResponse) return account;
        const json = await parseJsonBody(request);
        if (json.error) return json.error;
        const body = createBoardBody.safeParse(json.data);
        if (!body.success) {
            return NextResponse.json({ error: `Provide a board name between 1 and ${maxNameLength} characters.` }, { status: 400 });
        }

        const board = await withBoardToken(account.id, token => createPinterestBoard(token, body.data.name));
        // The remote write has succeeded. A cache failure must not prompt a duplicate creation.
        await db.pinterestBoardCache.deleteMany({ where: { socialAccountId: account.id } }).catch(err => {
            logger.warn({ err, accountId: account.id }, 'Could not invalidate Pinterest board cache');
        });
        return NextResponse.json({ board }, { status: 201 });
    } catch (error) {
        return boardErrorResponse(error, 'Could not confirm board creation. Refresh the board list before trying again.');
    }
}
