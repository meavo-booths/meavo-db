-- Data fix, no schema change: give up the numbers of batch AB217's ten Inventory Workstations,
-- which belong to Soho booths SO 13349-13358 VB206 on the Ops file's Stock Booths tab.
-- Apply: scripts/apply-sql.sh <staging|production> scripts/fix-ab217-sheet-number-collision-2026-12.sql ...
--
-- Batch AB217 was created in Inventory on 25 Nov 2026 with ten black Workstations. Inventory
-- numbered them 13349-13358, after the highest number it knew (13348), but the Ops file's
-- Stock Booths tab already used 13349-13429 for Soho booths of VAR batches VB206/VB207, which
-- Inventory did not know about until the Stage 1 copy (30 Nov). Every copy since skips
-- SO 13349-13358 VB206 as MODEL_MISMATCH.
--
-- AB217 on the factory planning sheet and on the Ops sheet is Camden 4 13431-13450 only; the
-- ten Workstations are on neither, and have no allocation, pallet, transfer, export line,
-- preparation task, Sales BoothUnit, Factory or MRP link (checked read-only 15 Dec 2026).
--
-- This retires the ten Workstations and gives up their numbers (the old id is kept in
-- metadata and in the audit event). The next sheet copy then creates SO 13349-13358 VB206
-- as Soho booths in production, like 13359-13392. Transactional and rerunnable: a second
-- run finds nothing to change, and so does a database without these rows (staging copies,
-- the CI replay). Guard: anything other than 10 or 0 such booths, or a booth that is no longer
-- a plain planned Workstation, aborts the whole transaction.
BEGIN;

DO $$
DECLARE
  found integer;
BEGIN
  SELECT count(*) INTO found
  FROM "InventoryUnit" u
  WHERE u."productionBatchId" = 'cmww1hdhf0001l90859z1g6bl'
    AND u."sourceSystem" = 'inventory-plan'
    AND u."serialNumber" BETWEEN 13349 AND 13358;
  -- 10 before the fix, 0 after it; anything else means the data moved: stop.
  IF found NOT IN (0, 10) THEN
    RAISE EXCEPTION 'Expected 10 or 0 AB217 Workstations numbered 13349-13358, found %', found;
  END IF;
  IF EXISTS (
    SELECT 1 FROM "InventoryUnit" u
    WHERE u."productionBatchId" = 'cmww1hdhf0001l90859z1g6bl'
      AND u."sourceSystem" = 'inventory-plan'
      AND u."serialNumber" BETWEEN 13349 AND 13358
      AND (u.family <> 'WORKSTATION' OR u.status <> 'PLANNED' OR u."retiredAt" IS NOT NULL
        OR u."dispatchedAt" IS NOT NULL
        OR EXISTS (SELECT 1 FROM "InventoryAllocation" a WHERE a."unitId" = u.id)
        OR EXISTS (SELECT 1 FROM "InventoryPalletContent" p WHERE p."unitId" = u.id)
        OR EXISTS (SELECT 1 FROM "InventoryTransferItem" t WHERE t."unitId" = u.id)
        OR EXISTS (SELECT 1 FROM "InventoryExportLine" e WHERE e."unitId" = u.id)
        OR EXISTS (SELECT 1 FROM "InventoryPreparationTask" k WHERE k."unitId" = u.id)
        OR EXISTS (SELECT 1 FROM "BoothUnit" b WHERE b."inventoryUnitId" = u.id))
  ) THEN
    RAISE EXCEPTION 'An AB217 Workstation 13349-13358 is no longer a plain planned booth; check it before fixing';
  END IF;
END $$;

WITH target AS (
  SELECT u.id, u."serialNumber", u."serialCode"
  FROM "InventoryUnit" u
  WHERE u."productionBatchId" = 'cmww1hdhf0001l90859z1g6bl'
    AND u."sourceSystem" = 'inventory-plan'
    AND u.family = 'WORKSTATION'
    AND u.status = 'PLANNED'
    AND u."retiredAt" IS NULL
    AND u."serialNumber" BETWEEN 13349 AND 13358
), changed AS (
  UPDATE "InventoryUnit" u
  SET "retiredAt" = (now() AT TIME ZONE 'UTC'),
      "serialNumber" = NULL,
      "serialCode" = NULL,
      "serialIssuedAt" = NULL,
      metadata = coalesce(u.metadata, '{}'::jsonb) || jsonb_build_object(
        'voidedSerialNumber', t."serialNumber",
        'voidedSerialCode', t."serialCode",
        'voidedReason', 'Number belongs to SO ' || t."serialNumber" || ' VB206 on the Stock Booths sheet'),
      version = u.version + 1,
      "updatedAt" = (now() AT TIME ZONE 'UTC')
  FROM target t
  WHERE u.id = t.id
  RETURNING u.id, t."serialNumber", t."serialCode"
)
INSERT INTO "InventoryAuditEvent" (id, "unitId", "actorId", "actorName", action, reason, metadata, "createdAt")
SELECT 'datafix-ab217-' || c."serialNumber",
       c.id,
       NULL,
       'data-fix:ab217-sheet-numbers',
       'unit.retired',
       'Booth number collision with the Stock Booths sheet',
       jsonb_build_object(
         'reason', c."serialCode" || ' retired: the sheet uses ' || c."serialNumber" || ' for SO ' || c."serialNumber" || ' VB206. Batch AB217 is Camden 4 13431-13450 on the planning sheet.',
         'serialNumber', c."serialNumber",
         'serialCode', c."serialCode"),
       (now() AT TIME ZONE 'UTC')
FROM changed c;

COMMIT;
