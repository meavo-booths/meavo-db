-- MRP assembly boxes: name every box after the booth (recipe) version it ships with.
--   K1 linked to recipe V3.4 -> "V3.4 rev 1"; a later box of the same recipe -> "V3.4 rev 2".
-- Data only, no schema change. Decision by Boyan, 29 December 2026.
--
-- A box that no recipe points at any more belongs to the recipe of the box that was copied
-- from it. Lines, dates, status, links and issued stock movements stay as they are.
-- Rerunnable: only labels of the old form K<number> are touched. If the recipe of any such
-- box cannot be found, the script stops and changes nothing.
BEGIN;

CREATE TEMP TABLE box_rename ON COMMIT DROP AS
WITH RECURSIVE linked AS (
  -- The recipe each box ships with; the newest one when several share a box.
  SELECT DISTINCT ON (k."assemblyBoxVersionId")
         k."assemblyBoxVersionId" AS box_id, r."id" AS recipe_id
  FROM "MrpRecipeVersionAssemblyBox" k
  JOIN "MrpRecipeVersion" r ON r."id" = k."recipeVersionId"
  ORDER BY k."assemblyBoxVersionId", r."introducedOn" DESC NULLS LAST, r."createdAt" DESC
), chain AS (
  SELECT box_id, recipe_id, 0 AS depth FROM linked
  UNION ALL
  SELECT b."sourceVersionId", c.recipe_id, c.depth + 1
  FROM chain c
  JOIN "MrpAssemblyBoxVersion" b ON b."id" = c.box_id
  WHERE b."sourceVersionId" IS NOT NULL AND c.depth < 50
), owner AS (
  SELECT DISTINCT ON (box_id) box_id, recipe_id FROM chain ORDER BY box_id, depth
)
SELECT b."id", b."boothModelId", b."label" AS old_label,
       r."label" || ' rev ' || (
         ROW_NUMBER() OVER (PARTITION BY r."id" ORDER BY b."createdAt", b."id")
         + COALESCE((
             SELECT MAX(SUBSTRING(x."label" FROM ' rev ([0-9]+)$')::int)
             FROM "MrpAssemblyBoxVersion" x
             WHERE x."boothModelId" = b."boothModelId"
               AND x."label" ~ ' rev [0-9]+$'
               AND REGEXP_REPLACE(x."label", ' rev [0-9]+$', '') = r."label"
           ), 0)
       ) AS new_label
FROM "MrpAssemblyBoxVersion" b
LEFT JOIN owner o ON o.box_id = b."id"
LEFT JOIN "MrpRecipeVersion" r ON r."id" = o.recipe_id AND r."boothModelId" = b."boothModelId"
WHERE b."label" ~ '^K[0-9]+$';

DO $$
DECLARE missing text;
BEGIN
  SELECT string_agg(m."name" || ' ' || t.old_label, ', ') INTO missing
  FROM box_rename t JOIN "MrpBoothModel" m ON m."id" = t."boothModelId"
  WHERE t.new_label IS NULL;
  IF missing IS NOT NULL THEN
    RAISE EXCEPTION 'No recipe found for assembly box: %', missing;
  END IF;
END $$;

UPDATE "MrpAssemblyBoxVersion" b
SET "label" = t.new_label, "updatedAt" = CURRENT_TIMESTAMP
FROM box_rename t
WHERE b."id" = t."id";

COMMIT;
