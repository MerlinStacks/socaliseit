BEGIN;

ALTER TABLE "Post" ADD COLUMN "disconnectedPlatformAccountId" TEXT;

-- A legacy orphan has no trustworthy provider account identity. Keep its
-- content, but do not allow a recovered or obsolete job to publish it.
UPDATE "PublishingQueueItem" qi
SET status = 'CANCELLED', "scheduledAt" = NULL,
    error = 'The original publishing account is no longer linked. Review and schedule again.',
    "updatedAt" = CURRENT_TIMESTAMP
FROM "Post" p
WHERE qi."postId" = p.id AND p."socialAccountId" IS NULL
  AND p.status = 'SCHEDULED' AND qi.status IN ('PENDING', 'SCHEDULED', 'FAILED');

UPDATE "Post"
SET status = 'DRAFT', "scheduledAt" = NULL, "autoPublish" = false, "updatedAt" = CURRENT_TIMESTAMP
WHERE "socialAccountId" IS NULL AND status = 'SCHEDULED' AND "platformPostId" IS NULL;

-- Restore assignment/labels previously ignored by schema push. Preserve any
-- existing workflow edits, and don't combine multiple local DM rows into duplicates.
INSERT INTO "InboxWorkflow" ("id", "organizationId", "socialAccountId", "type", "entityId", "assignedToId", "labelIds", "updatedAt")
SELECT 'iw_' || md5(legacy."organizationId" || ':' || kind || ':' || legacy."socialAccountId" || ':' || entity),
       legacy."organizationId", legacy."socialAccountId", kind::"InboxEntityType", entity,
       "assignedToId", COALESCE("labelIds", ARRAY[]::TEXT[]), CURRENT_TIMESTAMP
FROM (
    SELECT "organizationId", "socialAccountId", 'COMMENT' AS kind, id AS entity, "assignedToId", "labelIds" FROM "Comment"
    UNION ALL
    SELECT "organizationId", "socialAccountId", 'MENTION', id, "assignedToId", "labelIds" FROM "Mention"
    UNION ALL
    SELECT "organizationId", "socialAccountId", 'DM', "conversationId", "assignedToId", "labelIds" FROM (
        SELECT DISTINCT ON ("organizationId", "socialAccountId", "conversationId") * FROM "DirectMessage"
        ORDER BY "organizationId", "socialAccountId", "conversationId", "createdAt" DESC, id DESC
    ) latest
) legacy
JOIN "SocialAccount" account ON account.id = legacy."socialAccountId" AND account."organizationId" = legacy."organizationId"
WHERE "assignedToId" IS NOT NULL OR cardinality("labelIds") > 0
ON CONFLICT DO NOTHING;

UPDATE "PlatformAnalytics" a
SET "platformMetrics" = COALESCE(NULLIF(a."platformMetrics", 'null'::jsonb), '{}'::jsonb)
        || jsonb_build_object('lifetime_views', COALESCE(a."platformMetrics"->'lifetime_views', to_jsonb(a."impressions"))),
    "impressions" = 0, "reach" = 0, "profileViews" = 0
FROM "SocialAccount" s WHERE a."socialAccountId" = s.id AND s.platform = 'YOUTUBE';

UPDATE "PostAnalytics" a SET "impressions" = 0, "reach" = 0
FROM "Post" p WHERE a."postId" = p.id AND p.platform = 'YOUTUBE';

UPDATE "PlatformAnalytics" a SET "impressions" = 0
FROM "SocialAccount" s WHERE a."socialAccountId" = s.id AND s.platform = 'FACEBOOK';

UPDATE "GlobalAISettings"
SET "sebModel" = COALESCE(NULLIF(BTRIM("selectedModel"), ''), 'openai/gpt-4o-mini'),
    "sebModelName" = CASE WHEN NULLIF(BTRIM("selectedModel"), '') IS NOT NULL THEN "modelName" ELSE NULL END,
    "updatedAt" = CURRENT_TIMESTAMP
WHERE NULLIF(BTRIM("sebModel"), '') IS NULL;

-- Only link a legacy resized file when its original is unambiguous.
WITH matches AS (
    SELECT resized.id, min(original.id) AS original_id
    FROM "Media" resized JOIN "Media" original ON original."organizationId" = resized."organizationId"
        AND original."filename" = SUBSTRING(resized."filename" FROM 9) AND original."sourceMediaId" IS NULL
    WHERE resized."sourceMediaId" IS NULL AND resized."filename" LIKE 'resized-%'
    GROUP BY resized.id HAVING count(*) = 1
)
UPDATE "Media" resized SET "sourceMediaId" = matches.original_id FROM matches WHERE resized.id = matches.id;

-- Prisma's schema diff does not represent check constraints. Restore the
-- original constraints on installs which previously used schema push.
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = '"InboxWorkflow"'::regclass AND conname = 'InboxWorkflow_snooze_check') THEN
        ALTER TABLE "InboxWorkflow" ADD CONSTRAINT "InboxWorkflow_snooze_check"
            CHECK ((status = 'SNOOZED') = ("snoozedUntil" IS NOT NULL));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = '"SocialListeningMonitor"'::regclass AND conname = 'listening_match_mode') THEN
        ALTER TABLE "SocialListeningMonitor" ADD CONSTRAINT listening_match_mode CHECK ("matchMode" IN ('phrase', 'substring'));
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid = '"SocialListeningMonitor"'::regclass AND conname = 'listening_alert_cooldown') THEN
        ALTER TABLE "SocialListeningMonitor" ADD CONSTRAINT listening_alert_cooldown CHECK ("alertCooldownMinutes" BETWEEN 15 AND 1440);
    END IF;
END $$;

COMMIT;
