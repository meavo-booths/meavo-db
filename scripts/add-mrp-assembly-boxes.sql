-- MRP assembly boxes (монтажна кутия / кутия за обков): the loose parts packed and
-- shipped with each booth of a model. MRP costs the box per booth and issues it from
-- stock when the booth first leaves the factory site.
--   "MrpAssemblyBoxVersion"       one version sequence per booth model (K1, K2, …)
--   "MrpAssemblyBoxLine"          the materials of a version (colour/market as BOM lines)
--   "MrpRecipeVersionAssemblyBox" which box version a booth recipe version ships with
--
-- Additive, transactional and idempotent: three new tables, their indexes and foreign
-- keys. No existing table, column or index changes; consumers pinned to older tags
-- (Factory and Inventory read Mrp* tables) are unaffected.
-- Rollback (nothing else refers to these tables):
--   DROP TABLE IF EXISTS "MrpRecipeVersionAssemblyBox", "MrpAssemblyBoxLine", "MrpAssemblyBoxVersion";
-- Apply: scripts/apply-sql.sh <staging|production> scripts/add-mrp-assembly-boxes.sql

BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS "MrpAssemblyBoxVersion" (
  "id" TEXT NOT NULL,
  "boothModelId" TEXT NOT NULL,
  "label" TEXT NOT NULL,
  "status" "MrpRecipeVersionStatus" NOT NULL DEFAULT 'draft',
  "reason" TEXT,
  "introducedOn" TIMESTAMP(3),
  "publishedAt" TIMESTAMP(3),
  "publishedById" TEXT,
  "sourceVersionId" TEXT,
  "createdById" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "MrpAssemblyBoxVersion_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "MrpAssemblyBoxVersion_boothModelId_label_key"
  ON "MrpAssemblyBoxVersion"("boothModelId", "label");
CREATE INDEX IF NOT EXISTS "MrpAssemblyBoxVersion_boothModelId_status_introducedOn_idx"
  ON "MrpAssemblyBoxVersion"("boothModelId", "status", "introducedOn");

CREATE TABLE IF NOT EXISTS "MrpAssemblyBoxLine" (
  "id" TEXT NOT NULL,
  "versionId" TEXT NOT NULL,
  "materialId" TEXT NOT NULL,
  "colour" TEXT,
  "market" TEXT,
  "quantity" DECIMAL(18,4) NOT NULL,
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "MrpAssemblyBoxLine_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "MrpAssemblyBoxLine_versionId_colour_market_materialId_key"
  ON "MrpAssemblyBoxLine"("versionId", "colour", "market", "materialId");
CREATE INDEX IF NOT EXISTS "MrpAssemblyBoxLine_materialId_idx"
  ON "MrpAssemblyBoxLine"("materialId");

CREATE TABLE IF NOT EXISTS "MrpRecipeVersionAssemblyBox" (
  "id" TEXT NOT NULL,
  "recipeVersionId" TEXT NOT NULL,
  "assemblyBoxVersionId" TEXT NOT NULL,
  "linkedById" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "MrpRecipeVersionAssemblyBox_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "MrpRecipeVersionAssemblyBox_recipeVersionId_key"
  ON "MrpRecipeVersionAssemblyBox"("recipeVersionId");
CREATE INDEX IF NOT EXISTS "MrpRecipeVersionAssemblyBox_assemblyBoxVersionId_idx"
  ON "MrpRecipeVersionAssemblyBox"("assemblyBoxVersionId");

DO $$ BEGIN
  ALTER TABLE "MrpAssemblyBoxVersion"
    ADD CONSTRAINT "MrpAssemblyBoxVersion_boothModelId_fkey"
    FOREIGN KEY ("boothModelId") REFERENCES "MrpBoothModel"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "MrpAssemblyBoxVersion"
    ADD CONSTRAINT "MrpAssemblyBoxVersion_sourceVersionId_fkey"
    FOREIGN KEY ("sourceVersionId") REFERENCES "MrpAssemblyBoxVersion"("id")
    ON DELETE SET NULL ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "MrpAssemblyBoxLine"
    ADD CONSTRAINT "MrpAssemblyBoxLine_versionId_fkey"
    FOREIGN KEY ("versionId") REFERENCES "MrpAssemblyBoxVersion"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "MrpAssemblyBoxLine"
    ADD CONSTRAINT "MrpAssemblyBoxLine_materialId_fkey"
    FOREIGN KEY ("materialId") REFERENCES "MrpMaterial"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "MrpRecipeVersionAssemblyBox"
    ADD CONSTRAINT "MrpRecipeVersionAssemblyBox_recipeVersionId_fkey"
    FOREIGN KEY ("recipeVersionId") REFERENCES "MrpRecipeVersion"("id")
    ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
DO $$ BEGIN
  ALTER TABLE "MrpRecipeVersionAssemblyBox"
    ADD CONSTRAINT "MrpRecipeVersionAssemblyBox_assemblyBoxVersionId_fkey"
    FOREIGN KEY ("assemblyBoxVersionId") REFERENCES "MrpAssemblyBoxVersion"("id")
    ON DELETE RESTRICT ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMIT;
