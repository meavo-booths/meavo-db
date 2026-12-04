-- Idempotent DDL for the factory label print queue (Zebra printers at final assembly).
-- Apply with: scripts/apply-sql.sh <env> scripts/add-factory-label-print-jobs.sql
-- Additive only: a new table, its indexes and foreign keys. Safe to run twice.
-- Rollback: DROP TABLE IF EXISTS "FactoryLabelPrintJob"; (no other table refers to it)

CREATE TABLE IF NOT EXISTS "FactoryLabelPrintJob" (
  "id" TEXT NOT NULL,
  "eventId" TEXT,
  "stationId" TEXT NOT NULL,
  "printerKey" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "labelCount" INTEGER NOT NULL DEFAULT 1,
  "zpl" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'pending',
  "attempts" INTEGER NOT NULL DEFAULT 0,
  "error" TEXT,
  "reprintOfId" TEXT,
  "claimedAt" TIMESTAMP(3),
  "sentAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "FactoryLabelPrintJob_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "FactoryLabelPrintJob_eventId_kind_key"
  ON "FactoryLabelPrintJob"("eventId", "kind");
CREATE INDEX IF NOT EXISTS "FactoryLabelPrintJob_status_createdAt_idx"
  ON "FactoryLabelPrintJob"("status", "createdAt");
CREATE INDEX IF NOT EXISTS "FactoryLabelPrintJob_stationId_createdAt_idx"
  ON "FactoryLabelPrintJob"("stationId", "createdAt" DESC);

DO $$ BEGIN
  ALTER TABLE "FactoryLabelPrintJob"
    ADD CONSTRAINT "FactoryLabelPrintJob_eventId_fkey"
    FOREIGN KEY ("eventId") REFERENCES "FactoryProductionEvent"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "FactoryLabelPrintJob"
    ADD CONSTRAINT "FactoryLabelPrintJob_stationId_fkey"
    FOREIGN KEY ("stationId") REFERENCES "FactoryStation"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
