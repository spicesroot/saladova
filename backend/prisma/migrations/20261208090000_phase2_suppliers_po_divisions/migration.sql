-- Safe, additive, reversible migration for Phase 2 Suppliers & Purchase Orders division support.
-- Preserves all existing suppliers, purchase orders, and purchase order items.
-- Existing records remain unclassified (empty divisions / NULL division) until reviewed.

-- 1. Add divisions array column to suppliers
ALTER TABLE "suppliers"
  ADD COLUMN IF NOT EXISTS "divisions" "BusinessDivision"[] NOT NULL DEFAULT ARRAY[]::"BusinessDivision"[];

-- 2. Add nullable division column to purchase_orders
ALTER TABLE "purchase_orders"
  ADD COLUMN IF NOT EXISTS "division" "BusinessDivision";

-- 3. Add index on purchase_orders(division)
CREATE INDEX IF NOT EXISTS "purchase_orders_division_idx"
  ON "purchase_orders" ("division");

-- ============================================================================
-- ROLLBACK PLAN (manual execution if rollback is ever required):
-- DROP INDEX IF EXISTS "purchase_orders_division_idx";
-- ALTER TABLE "purchase_orders" DROP COLUMN IF EXISTS "division";
-- ALTER TABLE "suppliers" DROP COLUMN IF EXISTS "divisions";
-- ============================================================================
