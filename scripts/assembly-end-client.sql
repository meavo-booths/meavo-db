-- The end client of an assembly job booked under someone else's name, e.g. a
-- repair booked under an agency whose booths stand at another company's office.
-- Text, not null, default '': an empty value means the job has no separate end
-- client. No backfill. Idempotent.
-- Apply: scripts/apply-sql.sh staging scripts/assembly-end-client.sql

ALTER TABLE "Assembly"
  ADD COLUMN IF NOT EXISTS "endClientName" TEXT NOT NULL DEFAULT '';
