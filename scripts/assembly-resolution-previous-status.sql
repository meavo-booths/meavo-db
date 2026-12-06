-- The job's Status just before a staff decision in the assembly app. Resolving
-- an issue now sets Status to "Fixed" (Issue stays Yes), so Reopen needs the
-- earlier Status to put back. Nullable, no backfill: null on decisions made
-- before this column existed. Idempotent.
-- Apply: scripts/apply-sql.sh staging scripts/assembly-resolution-previous-status.sql

ALTER TABLE "AssemblyResolution"
  ADD COLUMN IF NOT EXISTS "previousStatus" TEXT;
