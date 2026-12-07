-- Factory pallets: where a pallet on the road is going.
-- "FactoryPallet"."destination" is set by whoever puts a pallet on the road
-- ("traveling"): Meavo-Factory sets 'topoli', meavo-depot sets 'aksakovo' when
-- Тополи sends one back, and Depot's Export will add customers. Any other place
-- clears it. NULL on the road means 'topoli', so pallets already on the road keep
-- their meaning and consumers that do not know the column are unaffected.
--
-- Additive, transactional and idempotent.
-- Apply: scripts/apply-sql.sh staging scripts/add-factory-pallet-destination.sql --env-file <staging env>

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

ALTER TABLE "FactoryPallet" ADD COLUMN IF NOT EXISTS "destination" TEXT;

COMMIT;
