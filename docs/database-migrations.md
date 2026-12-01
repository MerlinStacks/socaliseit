# Database migrations

Fresh installs use the checked-in Prisma migrations. The Docker `migrate` service runs `prisma migrate deploy` once; web and worker wait for it to succeed. Outside Docker, run `npm ci` and `npm run db:migrate` in `app/` with `DATABASE_URL` set before starting either process.

## One-time upgrade for an existing database

The former Docker entrypoint synchronized the schema without recording migrations. The old SQL chain is preserved under `app/prisma/migrations` for history. The new chain (`app/prisma/migrations-v2`) starts with the schema from before this change and runs the backfills separately. Do not delete or rewrite old migration records.

1. Back up PostgreSQL, uploads, and the existing encryption key. Rehearse on a restored copy. Use a maintenance window: stop the **old worker and webapp** before migrating. An already dispatched publish cannot be recalled.
2. For a database already at the preceding schema, run `npm run db:adopt-legacy` from `app/` with the target `DATABASE_URL`. In Compose, build the new `migrate` service and run `docker compose --env-file stack.env run --rm migrate npm run db:adopt-legacy`, using the same Compose file, environment and project name as the existing deployment. For Portainer, use the same migration image/command against the existing PostgreSQL service before deploying the new stack, or use the CLI adoption from a host that can access that database.
3. Adoption compares the database to the expected schema and refuses drift. If it refuses, inspect the schema and migration history on a restored copy. Older databases, including ones still using organization-level credential tables, require a tailored forward migration. If adoption registered the baseline but a later step failed, inspect the failed Prisma migration before retrying. Do not use `db push --accept-data-loss` or mark an unverified schema as applied.
4. Before restarting the worker, review the already-scheduled posts and confirm their intended profiles. The migration pauses orphaned schedules, but cannot identify posts that were already reassigned incorrectly by an earlier release. Reconnecting an account does not resume paused schedules.

After adoption, rerun `migrate deploy` normally for future releases. The versioned upgrade also runs inbox, analytics, Seb model and unambiguous resized-media backfills.
