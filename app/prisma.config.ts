/**
 * Prisma configuration for Prisma 7+
 * Database URL is configured here for CLI commands
 */

import path from 'node:path';
import type { PrismaConfig } from 'prisma';

const config: PrismaConfig = {
    schema: path.join(__dirname, 'prisma', 'schema.prisma'),
    // The former migration chain is preserved for reference and checksum history.
    migrations: { path: path.join(__dirname, 'prisma', 'migrations-v2') },
    datasource: {
        url: process.env.DATABASE_URL || 'postgresql://postgres:postgres@socialiseit-postgres:5432/socialiseit',
    },
};

export default config;
