-- Depot (meavo-depot, depot.meavo.app): Палети.
-- "DepotWarehouseAccess"."role" makes a user an admin of one warehouse (MEMBER by
-- default, so existing grants keep their meaning). "DepotPalletAuditLog" records
-- who accepted, sent back or edited a Factory pallet from Depot, and the changed values only.
-- No rows.
--
-- Additive, transactional and idempotent.
-- Apply: scripts/apply-sql.sh staging scripts/add-depot-pallet-history.sql --env-file <staging env>

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $$ BEGIN
  CREATE TYPE "DepotWarehouseRole" AS ENUM ('MEMBER', 'ADMIN');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

ALTER TABLE "DepotWarehouseAccess"
  ADD COLUMN IF NOT EXISTS "role" "DepotWarehouseRole" NOT NULL DEFAULT 'MEMBER';

CREATE TABLE IF NOT EXISTS "DepotPalletAuditLog" (
  "id" TEXT NOT NULL,
  "palletId" TEXT NOT NULL,
  "palletCode" TEXT NOT NULL,
  "warehouseId" TEXT,
  "actorUserId" TEXT,
  "actorName" TEXT,
  "action" TEXT NOT NULL,
  "changes" JSONB NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "DepotPalletAuditLog_pkey" PRIMARY KEY ("id")
);
CREATE INDEX IF NOT EXISTS "DepotPalletAuditLog_palletId_createdAt_idx"
  ON "DepotPalletAuditLog"("palletId", "createdAt");
CREATE INDEX IF NOT EXISTS "DepotPalletAuditLog_warehouseId_createdAt_idx"
  ON "DepotPalletAuditLog"("warehouseId", "createdAt");

COMMIT;
