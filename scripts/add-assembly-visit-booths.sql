-- Assembly: AssemblyVisitBooth names the exact booths a follow-up visit is for, with who
-- chose them. "Assembly"."visitBooths" keeps the totals per model ("2x Soho"); a row here
-- says which of them. New table only. Additive, transactional and idempotent; touches no
-- existing data. The booth-to-sale link ("BoothUnit"."inventoryUnitId") stays Inventory's.
-- Apply: scripts/apply-sql.sh staging scripts/add-assembly-visit-booths.sql --env-file <staging env>
-- Production: from the approved release tag through scripts/apply-sql.sh production.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE TABLE IF NOT EXISTS "AssemblyVisitBooth" (
  "id"              TEXT NOT NULL,
  "assemblyId"      TEXT NOT NULL,
  "boothUnitId"     TEXT,
  "inventoryUnitId" TEXT,
  "boothIdText"     TEXT NOT NULL DEFAULT '',
  "productName"     TEXT NOT NULL,
  "colour"          TEXT NOT NULL DEFAULT '',
  "position"        INTEGER NOT NULL DEFAULT 0,
  "userId"          TEXT,
  "userName"        TEXT NOT NULL DEFAULT '',
  "createdAt"       TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "AssemblyVisitBooth_pkey" PRIMARY KEY ("id")
);

CREATE INDEX IF NOT EXISTS "AssemblyVisitBooth_assemblyId_position_idx"
  ON "AssemblyVisitBooth"("assemblyId", "position");
CREATE INDEX IF NOT EXISTS "AssemblyVisitBooth_boothUnitId_idx"
  ON "AssemblyVisitBooth"("boothUnitId");
CREATE INDEX IF NOT EXISTS "AssemblyVisitBooth_inventoryUnitId_idx"
  ON "AssemblyVisitBooth"("inventoryUnitId");

DO $$ BEGIN
  ALTER TABLE "AssemblyVisitBooth"
    ADD CONSTRAINT "AssemblyVisitBooth_assemblyId_fkey"
    FOREIGN KEY ("assemblyId") REFERENCES "Assembly"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "AssemblyVisitBooth"
    ADD CONSTRAINT "AssemblyVisitBooth_boothUnitId_fkey"
    FOREIGN KEY ("boothUnitId") REFERENCES "BoothUnit"("id") ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  ALTER TABLE "AssemblyVisitBooth"
    ADD CONSTRAINT "AssemblyVisitBooth_inventoryUnitId_fkey"
    FOREIGN KEY ("inventoryUnitId") REFERENCES "InventoryUnit"("id") ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
