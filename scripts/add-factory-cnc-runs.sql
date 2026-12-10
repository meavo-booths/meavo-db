-- Idempotent DDL for CNC work-log runs, their import log, and the day breakdown columns
-- on FactoryCncDailySummary (Factory app, CNC utilisation dashboard).
-- Apply with: scripts/apply-sql.sh <env> scripts/add-factory-cnc-runs.sql
-- Additive only: two new tables, their indexes and foreign keys, and nullable columns
-- on an existing table. Safe to run twice.
-- Rollback: DROP TABLE IF EXISTS "FactoryCncRun"; DROP TABLE IF EXISTS "FactoryCncImportFile";
-- and drop the columns added to "FactoryCncDailySummary" below. No other table refers to them.

BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS "FactoryCncImportFile" (
  "id" TEXT NOT NULL,
  "source" TEXT NOT NULL,
  "driveFileId" TEXT,
  "fileName" TEXT NOT NULL,
  "stationId" TEXT,
  "fileDate" DATE,
  "rowsRead" INTEGER NOT NULL DEFAULT 0,
  "rowsInserted" INTEGER NOT NULL DEFAULT 0,
  "rowsDuplicate" INTEGER NOT NULL DEFAULT 0,
  "status" TEXT NOT NULL,
  "error" TEXT,
  "importedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "FactoryCncImportFile_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "FactoryCncImportFile_driveFileId_key"
  ON "FactoryCncImportFile"("driveFileId");
CREATE INDEX IF NOT EXISTS "FactoryCncImportFile_importedAt_idx"
  ON "FactoryCncImportFile"("importedAt" DESC);

CREATE TABLE IF NOT EXISTS "FactoryCncRun" (
  "id" TEXT NOT NULL,
  "stationId" TEXT NOT NULL,
  "runDate" DATE NOT NULL,
  "startedAt" TIMESTAMP(3) NOT NULL,
  "endedAt" TIMESTAMP(3) NOT NULL,
  "programName" TEXT NOT NULL,
  "dimensions" TEXT,
  "area" TEXT NOT NULL DEFAULT '',
  "statusCode" INTEGER,
  "actualSeconds" INTEGER NOT NULL,
  "theoreticalSeconds" INTEGER NOT NULL,
  "importFileId" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "FactoryCncRun_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "FactoryCncRun_stationId_startedAt_programName_area_key"
  ON "FactoryCncRun"("stationId", "startedAt", "programName", "area");
CREATE INDEX IF NOT EXISTS "FactoryCncRun_stationId_runDate_idx"
  ON "FactoryCncRun"("stationId", "runDate");

DO $$ BEGIN
  ALTER TABLE "FactoryCncImportFile"
    ADD CONSTRAINT "FactoryCncImportFile_stationId_fkey"
    FOREIGN KEY ("stationId") REFERENCES "FactoryStation"("id")
    ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "FactoryCncRun"
    ADD CONSTRAINT "FactoryCncRun_stationId_fkey"
    FOREIGN KEY ("stationId") REFERENCES "FactoryStation"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "FactoryCncRun"
    ADD CONSTRAINT "FactoryCncRun_importFileId_fkey"
    FOREIGN KEY ("importFileId") REFERENCES "FactoryCncImportFile"("id")
    ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE "FactoryCncDailySummary"
  ADD COLUMN IF NOT EXISTS "plannedSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "runSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "cuttingSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "overrunSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "changeoverSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "stopSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "stopCount" INTEGER,
  ADD COLUMN IF NOT EXISTS "lateStartSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "earlyFinishSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "outsideHoursSeconds" INTEGER,
  ADD COLUMN IF NOT EXISTS "firstStartAt" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "lastEndAt" TIMESTAMP(3);

COMMIT;
