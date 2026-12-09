-- Factory: mixed-model batches are scheduled as one FactoryProductionBatch per model.
-- A batch whose booths are of more than one model (ABX2: one C2, C4, SO and SW) gets
-- parts "ABX2-C2", "ABX2-SO", … with "sheetBatchCode" = 'ABX2'. Every part links to
-- the one ProductionBatch master, so "productionBatchId" is no longer unique.
-- Rows that are not parts keep "sheetBatchCode" NULL, so existing rows and consumers
-- that do not know the column are unaffected.
--
-- Additive (a unique index becomes a plain one), transactional and idempotent.
-- Apply: scripts/apply-sql.sh staging scripts/add-factory-batch-parts.sql --env-file <staging env>

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE "FactoryProductionBatch" ADD COLUMN IF NOT EXISTS "sheetBatchCode" TEXT;

DROP INDEX IF EXISTS "FactoryProductionBatch_productionBatchId_key";
CREATE INDEX IF NOT EXISTS "FactoryProductionBatch_productionBatchId_idx"
  ON "FactoryProductionBatch"("productionBatchId");
CREATE INDEX IF NOT EXISTS "FactoryProductionBatch_sheetBatchCode_idx"
  ON "FactoryProductionBatch"("sheetBatchCode");

COMMIT;
