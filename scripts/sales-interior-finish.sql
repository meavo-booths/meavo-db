-- Apply: scripts/apply-sql.sh staging scripts/sales-interior-finish.sql
-- New Sales lines choose a family default. Never guess historical specifications.
BEGIN;
SET LOCAL lock_timeout = '5s';

DO $$
BEGIN
  CREATE TYPE "InteriorFinish" AS ENUM (
    'LIGHT_TAN', 'LIGHT_GREY', 'DARK_GREY', 'GOLDEN_YELLOW', 'SALMON', 'OLIVE_GREEN', 'SKY_BLUE'
  );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE "QuoteLineItem" ADD COLUMN IF NOT EXISTS "interiorFinish" "InteriorFinish";
ALTER TABLE "BoothUnit" ADD COLUMN IF NOT EXISTS "interiorFinish" "InteriorFinish";
COMMIT;
