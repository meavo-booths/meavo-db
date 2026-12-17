-- TBC payment terms and an optional offer expiry date for Sales quotes.
-- Existing rows are unchanged: validUntil stays NULL, which means the standard 30 days.
-- Deploy every app that loads whole Deal rows with this enum value before Sales saves
-- a TBC quote: an older Prisma client refuses to read it.
-- Apply: scripts/apply-sql.sh staging scripts/sales-quote-tbc-terms-validity.sql --env-file <staging env>
BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TYPE "PaymentTerms" ADD VALUE IF NOT EXISTS 'TBC';

ALTER TABLE "Deal" ADD COLUMN IF NOT EXISTS "validUntil" DATE;

COMMIT;
