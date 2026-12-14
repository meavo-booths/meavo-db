-- Optional lead time on Sales quotes and won deals. Existing rows stay NULL.
-- Apply: scripts/apply-sql.sh staging scripts/sales-stated-lead-time.sql --env-file <staging env>
BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TABLE "Deal" ADD COLUMN IF NOT EXISTS "statedLeadTimeWeeks" INTEGER;

DO $$
BEGIN
  ALTER TABLE "Deal" ADD CONSTRAINT "Deal_statedLeadTimeWeeks_check"
    CHECK ("statedLeadTimeWeeks" BETWEEN 1 AND 99);
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
