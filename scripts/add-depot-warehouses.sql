-- Depot (meavo-depot, depot.meavo.app): warehouses, their modules and who sees them.
-- "DepotWarehouse" holds each warehouse's ordered module menu and home module;
-- "DepotWarehouseAccess" grants a user one warehouse. At most one warehouse is the
-- default (partial unique index, which Prisma cannot declare). No rows: meavo-depot
-- seeds its warehouses itself and its admin edits them.
--
-- Additive, transactional and idempotent.
-- Apply: scripts/apply-sql.sh staging scripts/add-depot-warehouses.sql --env-file <staging env>

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

DO $$ BEGIN
  CREATE TYPE "DepotModule" AS ENUM ('EXPORT', 'SPARE_PARTS', 'GOODS_STOCK', 'MATERIALS_STOCK', 'PALLETS');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS "DepotWarehouse" (
  "id" TEXT NOT NULL,
  "slug" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "modules" "DepotModule"[],
  "homeModule" "DepotModule" NOT NULL,
  "isDefault" BOOLEAN NOT NULL DEFAULT false,
  "isActive" BOOLEAN NOT NULL DEFAULT true,
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "DepotWarehouse_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "DepotWarehouse_slug_key" ON "DepotWarehouse"("slug");
CREATE UNIQUE INDEX IF NOT EXISTS "DepotWarehouse_one_default"
  ON "DepotWarehouse"("isDefault") WHERE "isDefault";

CREATE TABLE IF NOT EXISTS "DepotWarehouseAccess" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "warehouseId" TEXT NOT NULL,
  "createdById" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "DepotWarehouseAccess_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "DepotWarehouseAccess_userId_warehouseId_key"
  ON "DepotWarehouseAccess"("userId", "warehouseId");
CREATE INDEX IF NOT EXISTS "DepotWarehouseAccess_warehouseId_idx"
  ON "DepotWarehouseAccess"("warehouseId");

DO $$ BEGIN
  ALTER TABLE "DepotWarehouseAccess" ADD CONSTRAINT "DepotWarehouseAccess_userId_fkey"
    FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "DepotWarehouseAccess" ADD CONSTRAINT "DepotWarehouseAccess_warehouseId_fkey"
    FOREIGN KEY ("warehouseId") REFERENCES "DepotWarehouse"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
