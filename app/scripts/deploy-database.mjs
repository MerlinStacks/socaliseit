// One-shot Docker entrypoint. Application containers wait for exit 0.
import { execFile } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { closeSync, openSync, writeSync } from 'node:fs';
import { readdir, rename, rm } from 'node:fs/promises';
import path from 'node:path';
import { promisify } from 'node:util';
import pg from 'pg';

const exec = promisify(execFile);
const baseline = '20261202000000_schema_baseline';
const backupDir = process.env.MIGRATION_BACKUP_DIR || '/backups';
process.umask(0o077);
let logFd;

function report(text) {
    if (!text) return;
    const line = text.trimEnd() + '\n';
    process.stderr.write(line);
    if (logFd !== undefined) writeSync(logFd, line);
}

async function run(program, args, env = process.env) {
    try {
        const { stdout, stderr } = await exec(program, args, { env });
        report(stdout);
        report(stderr);
    } catch (error) {
        report(error.stdout);
        report(error.stderr);
        throw new Error(`${path.basename(program)} failed (${error.code ?? error.signal}).`);
    }
}

async function backup(url) {
    // libpq and Prisma must target the same database. Keep the password out of
    // the command line; Compose uses a TCP URL with the public schema.
    const target = new URL(url);
    const env = { ...process.env, PGPASSWORD: decodeURIComponent(target.password) };
    target.password = '';
    target.searchParams.delete('schema');
    const archive = path.join(backupDir, `before-migrate-${new Date().toISOString().replaceAll(':', '-')}-${randomUUID()}.dump`);
    const partial = `${archive}.partial`;
    try {
        await run('pg_dump', ['--no-password', '--format=custom', '--file', partial, '--dbname', target.href], env);
        // Read/decompress the entire archive, not just its table of contents.
        await run('pg_restore', ['--file=/dev/null', partial]);
        await rename(partial, archive);
        report(`Pre-migration PostgreSQL backup: ${archive}`);
    } finally {
        await rm(partial, { force: true });
    }
}

async function deploy() {
    logFd = openSync(path.join(backupDir, 'last-deploy.log'), 'w', 0o600);
    report(`Migration preflight: ${new Date().toISOString()}`);
    const url = process.env.DATABASE_URL;
    if (!url) throw new Error('DATABASE_URL is required.');
    const schema = new URL(url).searchParams.get('schema') ?? 'public';
    if (schema !== 'public') throw new Error('Automatic Docker migrations require the bundled public schema.');
    const db = new pg.Client({ connectionString: url });
    await db.connect();
    try {
        // Serialize the backup and baseline decision too, not just Prisma's SQL.
        const { rows: [lock] } = await db.query('SELECT pg_try_advisory_lock(1948297641, 1) AS acquired');
        if (!lock.acquired) throw new Error('Another deployment is already migrating this database.');
        const { rows: [state] } = await db.query(`SELECT
            to_regclass('public._prisma_migrations') IS NOT NULL AS tracked,
            EXISTS (SELECT FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
                    WHERE n.nspname = 'public' AND c.relname <> '_prisma_migrations') AS populated`);
        const history = state.tracked ? (await db.query(`SELECT migration_name, finished_at, rolled_back_at
            FROM public._prisma_migrations`)).rows : [];
        const failed = history.find(row => !row.finished_at && !row.rolled_back_at);
        if (failed) throw new Error(`Unresolved failed migration: ${failed.migration_name}. Inspect it before retrying.`);
        const applied = new Set(history.filter(row => row.finished_at && !row.rolled_back_at).map(row => row.migration_name));
        const legacy = state.populated && !applied.has(baseline);
        if (!applied.has(baseline) && history.length) {
            throw new Error('Unrecognized migration history. Automatic adoption refused.');
        }
        if (legacy) {
            report('Checking the existing database against the supported legacy schema.');
            await run('sh', ['scripts/adopt-legacy-schema.sh', '--check-only']);
        }
        const migrations = await readdir('prisma/migrations-v2', { withFileTypes: true });
        const pending = migrations.some(entry => entry.isDirectory() && !applied.has(entry.name));
        if (legacy || (state.populated && pending)) await backup(url);

        if (legacy) {
            // Rechecks the schema after the dump, then registers just the baseline
            // and runs the normal, versioned migrations. Never executes a schema diff.
            await run('sh', ['scripts/adopt-legacy-schema.sh']);
        } else {
            await run(process.execPath, ['node_modules/prisma/build/index.js', 'migrate', 'deploy']);
        }
    } finally {
        await db.end();
    }
}

try {
    await deploy();
} catch (error) {
    report(`Migration stopped: ${error.message}`);
    process.exitCode = 1;
} finally {
    if (logFd !== undefined) closeSync(logFd);
}
