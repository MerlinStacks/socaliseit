// @vitest-environment node
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { describe, expect, it } from 'vitest';

function runEntrypoint() {
    const cwd = mkdtempSync(join(tmpdir(), 'socialiseit-entrypoint-'));
    try {
        const bin = join(cwd, 'bin');
        mkdirSync(bin);
        for (const command of ['mkdir', 'chown']) {
            writeFileSync(join(bin, command), '#!/bin/sh\nexit 0\n', { mode: 0o700 });
        }
        writeFileSync(join(bin, 'gosu'), '#!/bin/sh\necho app-started\n', { mode: 0o700 });
        writeFileSync(join(bin, 'node'), '#!/bin/sh\necho unexpected-schema-command\nexit 1\n', { mode: 0o700 });
        return spawnSync('sh', [resolve('docker-entrypoint.sh')], {
            cwd, encoding: 'utf8',
            env: { ...process.env, PATH: `${bin}:${process.env.PATH}`, AUTH_SECRET: 'test', ENCRYPTION_KEY: 'test' },
        });
    } finally {
        rmSync(cwd, { recursive: true, force: true });
    }
}

describe('Docker web entrypoint', () => {
    it('starts the server without mutating the database schema', () => {
        const result = runEntrypoint();
        expect(result.status).toBe(0);
        expect(result.stdout).toContain('app-started');
        expect(result.stdout).not.toContain('unexpected-schema-command');
    });
});
