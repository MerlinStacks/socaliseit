#!/bin/sh
set -eu

# --check-only is read-only. The Docker migration job also checks the history
# and takes a durable backup before allowing the one-time history change.
: "${DATABASE_URL:?Set DATABASE_URL to the backed-up legacy database}"
diff=$(node node_modules/prisma/build/index.js migrate diff --from-config-datasource --to-schema prisma/schema.prisma --script)
statements=$(printf '%s\n' "$diff" | sed '/^[[:space:]]*--/d; /^[[:space:]]*$/d')
expected='ALTER TABLE "Post" ADD COLUMN     "disconnectedPlatformAccountId" TEXT;'
if [ "$(printf '%s\n' "$statements" | tr -s ' ')" != "$(printf '%s\n' "$expected" | tr -s ' ')" ]; then
    echo 'Refusing to adopt: database does not exactly match the supported pre-baseline schema.' >&2
    echo 'Do not use db push --accept-data-loss. See docs/database-migrations.md.' >&2
    exit 1
fi

case "${1:-}" in
    --check-only) exit 0 ;;
    '') ;;
    *) echo 'Usage: adopt-legacy-schema.sh [--check-only]' >&2; exit 2 ;;
esac

node node_modules/prisma/build/index.js migrate resolve --applied 20261202000000_schema_baseline
node node_modules/prisma/build/index.js migrate deploy
