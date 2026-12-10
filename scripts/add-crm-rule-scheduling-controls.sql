-- CRM email rule scheduling & flow controls (owner: showroom, showroom.meavo.app).
--   Adds chained follow-ups (parentRuleKey), stopIfReplied, and per-rule local
--   working-hours window fields (workingHoursOnly, windowStartTime, windowEndTime,
--   weekdaysOnly) to CrmEmailRule.
-- Additive and idempotent: existing rules default to the prior behaviour.
-- Apply: scripts/apply-sql.sh staging scripts/add-crm-rule-scheduling-controls.sql --env-file <staging env>

BEGIN;

ALTER TABLE "CrmEmailRule" ADD COLUMN IF NOT EXISTS "parentRuleKey" TEXT;
ALTER TABLE "CrmEmailRule" ADD COLUMN IF NOT EXISTS "stopIfReplied" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "CrmEmailRule" ADD COLUMN IF NOT EXISTS "workingHoursOnly" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "CrmEmailRule" ADD COLUMN IF NOT EXISTS "windowStartTime" TEXT NOT NULL DEFAULT '09:00';
ALTER TABLE "CrmEmailRule" ADD COLUMN IF NOT EXISTS "windowEndTime" TEXT NOT NULL DEFAULT '17:30';
ALTER TABLE "CrmEmailRule" ADD COLUMN IF NOT EXISTS "weekdaysOnly" BOOLEAN NOT NULL DEFAULT true;

CREATE INDEX IF NOT EXISTS "CrmEmailRule_scope_parentRuleKey_enabled_idx"
  ON "CrmEmailRule"("scope", "parentRuleKey", "enabled");

COMMIT;
