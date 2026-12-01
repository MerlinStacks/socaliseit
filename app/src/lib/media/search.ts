import { z } from 'zod';
import { db } from '@/lib/db';
import type { Prisma } from '@/generated/prisma/client';

/** Shared library filters for MCP and Seb; pagination and result projections belong to each client. */
export const mediaSearchFields = {
    query: z.string().trim().min(1).max(200).optional().describe('Match filenames, alt text, or tag words.'),
    type: z.enum(['image', 'video', 'audio']).optional(),
    usage: z.enum(['used', 'unused']).optional().describe('Whether the file is attached to a workspace post.'),
    folderId: z.string().min(1).max(100).optional(),
    orientation: z.enum(['portrait', 'landscape', 'square']).optional().describe('Only files with known dimensions in this orientation.'),
};

type Filters = z.infer<z.ZodObject<typeof mediaSearchFields>>;

export function mediaSearchWhere(organizationId: string, { query, type, usage, folderId, orientation }: Filters): Prisma.MediaWhereInput {
    const where: Prisma.MediaWhereInput = { organizationId };
    if (folderId) where.folderId = folderId;
    if (type) where.mimeType = { startsWith: `${type}/` };
    if (query) {
        const terms = query.split(/[\s,]+/).filter(term => term.length > 1).slice(0, 6);
        where.OR = [
            { filename: { contains: query, mode: 'insensitive' } },
            { altText: { contains: query, mode: 'insensitive' } },
            ...(terms.length ? [{ tags: { hasSome: terms } }, { aiTags: { hasSome: terms } }] : []),
        ];
    }
    if (usage) {
        const attached = { post: { organizationId } };
        where.posts = usage === 'used' ? { some: attached } : { none: attached };
    }
    if (orientation) {
        const height = db.media.fields.height;
        where.height = { gt: 0 };
        where.width = orientation === 'portrait' ? { gt: 0, lt: height }
            : orientation === 'landscape' ? { gt: height } : { equals: height };
    }
    return where;
}
