-- Apply: scripts/apply-sql.sh staging scripts/sales-beta-features.sql
-- No seed. An absent row means the beta is disabled.
CREATE TABLE IF NOT EXISTS "SalesBetaFeature" (
    "key" TEXT NOT NULL,
    "enabled" BOOLEAN NOT NULL DEFAULT false,
    "allUsers" BOOLEAN NOT NULL DEFAULT false,
    "userIds" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "revision" INTEGER NOT NULL DEFAULT 1,
    "updatedById" TEXT NOT NULL,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SalesBetaFeature_pkey" PRIMARY KEY ("key")
);
