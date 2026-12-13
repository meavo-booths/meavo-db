-- Idempotent DDL for zeron.meavo.app: document, supplier and price details on
-- ZeronDeliveryRow, read from the columns added to Zeron's deliveries report
-- („Опис на въведените доставки (детайлно) test“) on 13 Dec 2026.
-- Apply with: scripts/apply-sql.sh <staging|production> scripts/add-zeron-delivery-details.sql
-- Safe to run twice. Additive only: every column is nullable with no default, rows
-- imported before stay NULL, and consumers pinned to older tags (MRP reads this table
-- with raw SQL) keep working unchanged.
--
-- Locks: ADD COLUMN without a default only changes the catalog. The index build holds
-- a SHARE lock on about 2,200 rows, well under a second; lock_timeout makes the script
-- fail instead of queueing behind a long transaction. Rerun it if that happens.
--
-- Rollback: drop the index and the 14 columns; nothing else refers to them.

BEGIN;

SET LOCAL lock_timeout = '5s';

ALTER TABLE "ZeronDeliveryRow"
  ADD COLUMN IF NOT EXISTS "documentNumber" TEXT,
  ADD COLUMN IF NOT EXISTS "accountingDate" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "documentDate" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "supplierCode" TEXT,
  ADD COLUMN IF NOT EXISTS "supplierName" TEXT,
  ADD COLUMN IF NOT EXISTS "supplierTaxId" TEXT,
  ADD COLUMN IF NOT EXISTS "supplierInvoiceNumber" TEXT,
  ADD COLUMN IF NOT EXISTS "netUnitPrice" TEXT,
  ADD COLUMN IF NOT EXISTS "originalUnitPrice" TEXT,
  ADD COLUMN IF NOT EXISTS "currency" TEXT,
  ADD COLUMN IF NOT EXISTS "exchangeRate" TEXT,
  ADD COLUMN IF NOT EXISTS "enteredBy" TEXT,
  ADD COLUMN IF NOT EXISTS "processCompleted" BOOLEAN,
  ADD COLUMN IF NOT EXISTS "extraCostDetails" JSONB;

CREATE INDEX IF NOT EXISTS "ZeronDeliveryRow_supplierTaxId_idx"
  ON "ZeronDeliveryRow"("supplierTaxId");

COMMIT;
