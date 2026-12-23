-- Idempotent DDL for mrp.meavo.app: what each production process in Zeron cost, imported
-- by MRP from Zeron's daily report e-mails.
-- Apply with: scripts/apply-sql.sh <staging|production> scripts/add-mrp-zeron-batch-cost.sql
-- Safe to run twice. Additive only: one new table, no change to existing tables or rows,
-- no seed. Until MRP's first import the table is empty and the batch page says so.

CREATE TABLE IF NOT EXISTS "MrpZeronBatchCost" (
    "id" TEXT NOT NULL,
    "processId" TEXT NOT NULL,
    "orderNumber" TEXT NOT NULL,
    "batchName" TEXT,
    "orderDate" DATE NOT NULL,
    "boothCount" INTEGER NOT NULL,
    "booths" JSONB NOT NULL DEFAULT '[]',
    "documents" JSONB NOT NULL DEFAULT '[]',
    "stockParts" JSONB NOT NULL DEFAULT '[]',
    "materialCost" DECIMAL(18,2) NOT NULL,
    "stockPartsCost" DECIMAL(18,2) NOT NULL,
    "overheadCost" DECIMAL(18,2) NOT NULL,
    "complete" BOOLEAN NOT NULL,
    "costsSentAt" TIMESTAMP(3) NOT NULL,
    "ordersSentAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "MrpZeronBatchCost_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "MrpZeronBatchCost_processId_key" ON "MrpZeronBatchCost"("processId");
CREATE INDEX IF NOT EXISTS "MrpZeronBatchCost_batchName_idx" ON "MrpZeronBatchCost"("batchName");
CREATE INDEX IF NOT EXISTS "MrpZeronBatchCost_orderDate_idx" ON "MrpZeronBatchCost"("orderDate");
