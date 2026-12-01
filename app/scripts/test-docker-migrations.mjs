import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdtemp, readFile, readdir, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { promisify } from 'node:util';
import pg from 'pg';

const exec = promisify(execFile);
const baseline = '20261202000000_schema_baseline';

test('Docker migration job on disposable PostgreSQL databases', async t => {
    assert.ok(process.env.MIGRATION_TEST_ADMIN_URL, 'Supply a disposable PostgreSQL test server.');
    const admin = new pg.Client({ connectionString: process.env.MIGRATION_TEST_ADMIN_URL });
    await admin.connect();
    const databases = [];
    const scratch = await mkdtemp(path.join(tmpdir(), 'deploy-test-'));
    t.after(async () => {
        try {
            for (const { client, name } of databases) {
                await client.end();
                await admin.query(`DROP DATABASE "${name}"`);
            }
        } finally {
            await admin.end();
            await rm(scratch, { recursive: true, force: true });
        }
    });

    async function database() {
        // Only ever run fixtures and cleanup on databases this test created.
        const name = `deploy_test_${randomUUID().replaceAll('-', '')}`;
        await admin.query(`CREATE DATABASE "${name}"`);
        const url = new URL(process.env.MIGRATION_TEST_ADMIN_URL);
        url.pathname = `/${name}`;
        const client = new pg.Client({ connectionString: url.href });
        databases.push({ name, client });
        await client.connect();
        const dir = await mkdtemp(path.join(scratch, 'backups-'));
        const deploy = env => exec(process.execPath, ['scripts/deploy-database.mjs'], {
            env: { ...process.env, DATABASE_URL: url.href, MIGRATION_BACKUP_DIR: dir, ...env },
        });
        return { client, url, dir, deploy, dumps: async () => (await readdir(dir)).filter(n => n.endsWith('.dump')) };
    }
    const table = async (client, name) => (await client.query('SELECT to_regclass($1) IS NOT NULL AS found', [name])).rows[0].found;
    const emails = async client => (await client.query('SELECT email FROM "User"')).rows;

    await t.test('fresh install, then redeploy without a redundant backup', async () => {
        const db = await database();
        await db.deploy();
        assert.equal(await table(db.client, 'public._prisma_migrations'), true);
        await db.deploy();
        assert.deepEqual(await db.dumps(), []);
    });

    await t.test('legacy data survives adoption and its pre-upgrade dump restores independently', async () => {
        const db = await database();
        await db.client.query(await readFile(`prisma/migrations-v2/${baseline}/migration.sql`, 'utf8'));
        await db.client.query(`INSERT INTO "User" (id, email, "updatedAt") VALUES ('existing', 'keep@example.test', now())`);
        const before = await emails(db.client);

        // Fail backup verification after a real dump. No baseline or backfill may run.
        await writeFile(path.join(scratch, 'pg_restore'), '#!/bin/sh\nexit 1\n', { mode: 0o700 });
        await assert.rejects(db.deploy({ PATH: `${scratch}:${process.env.PATH}` }), /pg_restore failed/);
        assert.equal(await table(db.client, 'public._prisma_migrations'), false);
        assert.deepEqual(await readdir(db.dir), ['last-deploy.log']);
        assert.deepEqual(await emails(db.client), before);

        await db.deploy();
        await db.deploy();
        assert.deepEqual(await emails(db.client), before);
        const { rows } = await db.client.query('SELECT migration_name FROM _prisma_migrations WHERE finished_at IS NOT NULL');
        assert.equal(rows.filter(r => r.migration_name === baseline).length, 1);
        const dumps = await db.dumps();
        assert.equal(dumps.length, 1);

        const restored = await database();
        const password = decodeURIComponent(restored.url.password);
        restored.url.password = '';
        await exec('pg_restore', ['--exit-on-error', '--dbname', restored.url.href, path.join(db.dir, dumps[0])], {
            env: { ...process.env, PGPASSWORD: password },
        });
        assert.equal(await table(restored.client, 'public._prisma_migrations'), false);
        assert.deepEqual(await emails(restored.client), before);
    });

    await t.test('drift and unresolved history stop without modifying the database', async () => {
        const db = await database();
        await db.client.query('CREATE TABLE legacy_data (value text); INSERT INTO legacy_data VALUES (\'keep\')');
        await assert.rejects(db.deploy(), /Refusing to adopt/);
        assert.equal(await table(db.client, 'public._prisma_migrations'), false);
        assert.match(await readFile(path.join(db.dir, 'last-deploy.log'), 'utf8'), /Refusing to adopt/);
        await db.client.query(`CREATE TABLE _prisma_migrations (migration_name text, finished_at timestamp, rolled_back_at timestamp);
            INSERT INTO _prisma_migrations (migration_name) VALUES ('failed_migration')`);
        await assert.rejects(db.deploy(), /Unresolved failed migration: failed_migration/);
        assert.deepEqual((await db.client.query('SELECT value FROM legacy_data')).rows, [{ value: 'keep' }]);
        assert.deepEqual(await db.dumps(), []);
    });
});
