# Database migrations

## Portainer: pull and redeploy

Use **Pull and redeploy** on the existing Git stack with **Re-pull image** off. Keep the same Docker environment, Compose file, stack name and environment variables (especially database credentials and encryption keys).

If the stack's container list is empty after a failed deploy, check **Volumes** in that environment. The production Compose files use `socialiseit-postgres-data`, `socialiseit-minio-data`, `socialiseit-uploads-data`, `socialiseit-secrets` and `socialiseit-redis-data`. `docker-compose.portainer.yml` requires them to exist, so redeploy stops if one is missing. Locate the original volume or its backup; do not remove or prune volumes marked *unused*.

For a **new** Portainer installation only, set `SOCIALISEIT_REQUIRE_EXISTING_VOLUMES=false` for the first deploy and remove the override afterwards. The quickstart `docker-compose.yml` still creates volumes by default; existing stacks using that file can set this variable to `true` for the same protection without switching files.

The one-shot `migrate` job runs before web and worker start:

- **Fresh database:** applies the checked-in migrations in `app/prisma/migrations-v2`.
- **Old Docker schema sync:** verifies the existing schema matches the supported pre-upgrade schema, saves a backup, checks the schema again, registers the baseline and runs the versioned backfills. No separate adoption container is needed. An unfamiliar schema, unrecognized pre-baseline history or an unresolved failed migration requires inspection; the job does not reset or force-sync the database.
- **Versioned database:** saves a backup before applying pending migrations to a populated database. Redeploying the same revision with no pending migrations does not create another dump or rerun backfills.

The job writes a PostgreSQL custom-format dump to the separate named volume `socialiseit-migration-backups` and reads it back with `pg_restore` before changing an existing database. If either operation fails (including running out of disk space), deployment stops. Dumps stay on the Docker host; keep an independent backup of PostgreSQL, media and encryption keys. To test a dump, restore it with PostgreSQL 16 `pg_restore --exit-on-error` into a **separate, empty database**.

During the first upgrade, review already-scheduled posts and confirm their intended profiles. The backfill pauses orphaned schedules but cannot identify posts previously reassigned to the wrong profile. Reconnecting an account does not resume paused schedules.

## If the stack reports `migrate` exited 1

Read **Containers → migrate → Logs** if the container exists. The updated job also writes `last-deploy.log` in `socialiseit-migration-backups`, which outlives the container. If Portainer cannot browse volumes directly, a temporary `alpine:3.19` container with **only that volume** mounted **read-only** at `/backups` and command `cat /backups/last-deploy.log` can display it in its logs. This does not need the database or its credentials. Share the first error and migration name, with any sensitive details redacted.

If the schema check refuses adoption or Prisma reports a failed migration, inspect the history on a restored copy before retrying. Older schemas (including organization-level credential tables) may need a tailored forward migration. Do not delete migration records, run `db push --accept-data-loss` or mark an unverified migration as applied.

## Outside Docker

With `DATABASE_URL` set in `app/`, run `npm ci` and `npm run db:migrate` before starting web and worker. For a confirmed legacy installation only, back up PostgreSQL, media and keys, rehearse on a restored copy, and stop the old webapp and worker before running `npm run db:adopt-legacy`. The standalone npm commands do not take Docker's automatic backup. The old SQL chain in `app/prisma/migrations` is kept for history.
