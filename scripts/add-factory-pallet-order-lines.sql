-- Factory pallets: replacement (RP) and internal production (IP) panels on a pallet.
-- "FactoryPalletOrderLine" holds how many panels of one "FactoryPanelOrder" a
-- pallet carries. Those panels have no element or colour id, so they do not fit
-- "FactoryPalletLine", which stays as it is. "FactoryPallet"."qty" counts both.
-- Consumers that do not know the table are unaffected: they see the batch lines.
--
-- Additive, transactional and idempotent: a new table, its indexes and foreign keys.
-- Rollback: DROP TABLE IF EXISTS "FactoryPalletOrderLine"; (no other table refers to it)
-- Apply: scripts/apply-sql.sh staging scripts/add-factory-pallet-order-lines.sql --env-file <staging env>

BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS "FactoryPalletOrderLine" (
  "id" TEXT NOT NULL,
  "palletId" TEXT NOT NULL,
  "panelOrderId" TEXT NOT NULL,
  "qty" INTEGER NOT NULL DEFAULT 0,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "FactoryPalletOrderLine_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "FactoryPalletOrderLine_palletId_panelOrderId_key"
  ON "FactoryPalletOrderLine"("palletId", "panelOrderId");
CREATE INDEX IF NOT EXISTS "FactoryPalletOrderLine_panelOrderId_idx"
  ON "FactoryPalletOrderLine"("panelOrderId");

DO $$ BEGIN
  ALTER TABLE "FactoryPalletOrderLine"
    ADD CONSTRAINT "FactoryPalletOrderLine_palletId_fkey"
    FOREIGN KEY ("palletId") REFERENCES "FactoryPallet"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "FactoryPalletOrderLine"
    ADD CONSTRAINT "FactoryPalletOrderLine_panelOrderId_fkey"
    FOREIGN KEY ("panelOrderId") REFERENCES "FactoryPanelOrder"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
