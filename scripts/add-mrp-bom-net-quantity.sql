-- Idempotent DDL for mrp.meavo.app: the quantity before waste on a recipe line.
-- Apply with: scripts/apply-sql.sh <staging|production> scripts/add-mrp-bom-net-quantity.sql
-- Safe to run twice. Additive only: one new nullable column, no change to existing rows.
-- "quantity" keeps its meaning (waste included), so deductions and cost are unaffected.

ALTER TABLE "MrpElementBomLine" ADD COLUMN IF NOT EXISTS "netQuantity" DECIMAL(18,4);
