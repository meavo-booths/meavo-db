-- Apply with scripts/apply-sql.sh staging scripts/add-sales-target-revisions.sql
-- Additive only. Sales snapshots the original workbook on first publish.
CREATE TABLE IF NOT EXISTS "SalesTargetRevision" (
  "year" INTEGER NOT NULL,
  "version" INTEGER NOT NULL,
  "plan" JSONB NOT NULL,
  "source" TEXT NOT NULL,
  "restoredFrom" INTEGER,
  "createdById" TEXT,
  "createdByName" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SalesTargetRevision_pkey" PRIMARY KEY ("year", "version")
);
