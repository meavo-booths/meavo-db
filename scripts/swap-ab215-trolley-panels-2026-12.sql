-- Data fix, no schema change: put AB215's количка units and Пирамида 033 in step with the floor.
-- Apply: scripts/apply-sql.sh <staging|production> scripts/swap-ab215-trolley-panels-2026-12.sql ...
--
-- AB215 is marked for test assembly, so the first good unit of each panel was booked onto the
-- количка instead of a pallet, in the colour of its tap. The taps are right; the panels the
-- workers actually put on the количка were different ones. Boyan checked the floor on
-- 9 December 2026:
--
--   Лява страница, Дясна страница: the количка holds an Oak (Дъб) one of each, not the
--     "Indigo Blue / Dark Grey" ones booked there on 8 December. Those two are on Пирамида 033,
--     next to 3 Oak Лява and 3 Oak Дясна (Factory shows 4 Oak of each there).
--   Гръб: the количка holds an Oak one, not the Indigo Blue (Син) one booked there on
--     4 December. The Indigo Blue Гръб went to Тополи before pallets were turned on
--     (7 December), on a pallet nobody recorded.
--
-- So:
--   * the three количка units (FactorySetting testAssemblyPyramid:AB215:...) become Oak;
--   * on 033 the Oak Лява and Oak Дясна lines go 4 -> 3, and a line of 1 "Indigo Blue /
--     Dark Grey" Лява and 1 Дясна is added. 033 keeps 13 panels in all;
--   * nothing else: no tap (FactoryProductionEvent) changes, no pallet is created or moved,
--     Палет 031 is untouched. The Indigo Blue Гръб stays on no pallet.
--
-- Afterwards every colour's panels made = on pallets + on the количка, except the Indigo Blue
-- Гръб (in Тополи) and anything that was already unplaced before.
--
-- Guard: every row touched must be exactly as read on 9 December 2026; anything else aborts the
-- whole transaction. Once applied (all three количка units Oak and both new lines present) the
-- script does nothing, and on a database without these rows (staging copies, the CI replay)
-- it does nothing either.

BEGIN;

DO $$
DECLARE
  oak    constant text := 'cmr9bnpvz0010sns9wjgowzrd';  -- OAK
  ibdg   constant text := 'cmww495mi0i3rif08nf4wbi5f';  -- EXTERIOR:_INDIGO_BLUE_INTERIOR:_DARK_GREY_...
  blue   constant text := 'cmr9bnq5q0013sns9f36iiiv8';  -- INDIGO_BLUE
  batch  constant text := 'cmwaq99qr001pjv08fzblita2';  -- AB215
  pal    constant text := 'pallet-33';                  -- Пирамида 033
  side_l constant text := 'cmr9bnqm10017sns9s66u16t8';  -- SIDE-L
  side_r constant text := 'cmr9bnqsl0018sns9h5cu3ccx';  -- SIDE-R
  back   constant text := 'cmr9bnqvu0019sns9asaz6u8w';  -- BACK (Гръб)
  key_l text := 'testAssemblyPyramid:AB215:' || side_l || ':82e54c59-5449-4c1b-b130-135966ce8e62';
  key_r text := 'testAssemblyPyramid:AB215:' || side_r || ':617eab06-d994-4d81-aa3c-26b761896aff';
  key_b text := 'testAssemblyPyramid:AB215:' || back   || ':371dabc7-2a68-41f7-b917-9041759ce20e';
  n int;
  stamp text := (floor(extract(epoch FROM clock_timestamp()) * 1000))::bigint::text;
BEGIN
  SELECT count(*) INTO n FROM "FactorySetting" WHERE "key" IN (key_l, key_r, key_b);
  IF n = 0 THEN
    RAISE NOTICE 'AB215 количка units not here: nothing to do';
    RETURN;
  END IF;

  -- Already applied?
  SELECT count(*) INTO n FROM "FactorySetting"
   WHERE "key" IN (key_l, key_r, key_b) AND "value"->>'colorId' = oak;
  IF n = 3 AND (SELECT count(*) FROM "FactoryPalletLine"
                 WHERE "palletId" = pal AND "batchId" = batch AND "colorId" = ibdg
                   AND "elementId" IN (side_l, side_r) AND "qty" = 1) = 2 THEN
    RAISE NOTICE 'AB215 количка fix already applied: nothing to do';
    RETURN;
  END IF;

  -- Exact state as read on 9 December 2026.
  SELECT count(*) INTO n FROM "FactorySetting"
   WHERE "key" IN (key_l, key_r) AND "value"->>'colorId' = ibdg;
  IF n <> 2 THEN RAISE EXCEPTION 'количка Лява/Дясна: expected 2 in Indigo Blue / Dark Grey, found %', n; END IF;

  SELECT count(*) INTO n FROM "FactorySetting" WHERE "key" = key_b AND "value"->>'colorId' = blue;
  IF n <> 1 THEN RAISE EXCEPTION 'количка Гръб: expected 1 in Indigo Blue, found %', n; END IF;

  SELECT count(*) INTO n FROM "FactoryPalletLine"
   WHERE "palletId" = pal AND "batchId" = batch AND "elementId" IN (side_l, side_r)
     AND "colorId" = oak AND "qty" = 4;
  IF n <> 2 THEN RAISE EXCEPTION '033 Oak Лява/Дясна: expected 2 lines of 4, found %', n; END IF;

  SELECT count(*) INTO n FROM "FactoryPalletLine"
   WHERE "batchId" = batch AND "elementId" IN (side_l, side_r) AND "colorId" = ibdg;
  IF n <> 0 THEN RAISE EXCEPTION 'Indigo Blue / Dark Grey Лява/Дясна: expected none on any pallet, found %', n; END IF;

  SELECT count(*) INTO n FROM "FactoryPallet" WHERE "id" = pal AND "location" = 'aksakovo';
  IF n <> 1 THEN RAISE EXCEPTION '033: expected in Аксаково'; END IF;

  -- The fix.
  UPDATE "FactorySetting"
     SET "value" = jsonb_set("value", '{colorId}', to_jsonb(oak)), "updatedAt" = now()
   WHERE "key" IN (key_l, key_r, key_b);

  UPDATE "FactoryPalletLine" SET "qty" = 3, "updatedAt" = now()
   WHERE "palletId" = pal AND "batchId" = batch AND "elementId" IN (side_l, side_r) AND "colorId" = oak;

  INSERT INTO "FactoryPalletLine" ("id", "palletId", "elementId", "batchId", "colorId", "qty", "createdAt", "updatedAt")
  VALUES
    ('pline-' || pal || '-' || side_l || '-' || batch || '-' || ibdg || '-' || stamp, pal, side_l, batch, ibdg, 1, now(), now()),
    ('pline-' || pal || '-' || side_r || '-' || batch || '-' || ibdg || '-' || stamp, pal, side_r, batch, ibdg, 1, now(), now());

  -- Pallet total stays the sum of its lines (13).
  UPDATE "FactoryPallet"
     SET "qty" = (SELECT coalesce(sum("qty"), 0) FROM "FactoryPalletLine" WHERE "palletId" = pal),
         "updatedAt" = now()
   WHERE "id" = pal;

  RAISE NOTICE 'AB215 количка fix applied';
END $$;

COMMIT;
