-- Safe, additive, reversible migration for Phase 1 Inventory Business Division separation.
-- Does NOT modify, reset, or drop any existing production inventory records.
-- Ambiguous existing rows remain NULL until reviewed and explicitly classified.

-- 1. Create BusinessDivision enum if it does not exist
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'BusinessDivision') THEN
    CREATE TYPE "BusinessDivision" AS ENUM ('SALADOVA_FRESH', 'SPICES_ROOTS_PANTRY');
  END IF;
END
$$;

-- 2. Add nullable division column to inventory_items
ALTER TABLE "inventory_items"
  ADD COLUMN IF NOT EXISTS "division" "BusinessDivision";

-- 3. Backfill only unambiguous records (leave ambiguous records NULL for manual review)
UPDATE "inventory_items"
SET "division" = 'SPICES_ROOTS_PANTRY'
WHERE "division" IS NULL
  AND (
    UPPER("category") IN ('FINISHED_GOODS', 'PANTRY', 'SPICES', 'VINEGAR', 'NATURAL_PRODUCTS')
    OR UPPER("sku") LIKE 'SPICES-%'
    OR UPPER("sku") LIKE 'INV-SPICES-%'
  );

UPDATE "inventory_items"
SET "division" = 'SALADOVA_FRESH'
WHERE "division" IS NULL
  AND UPPER("category") IN ('PRODUCE', 'DAIRY', 'OILS_DRESSINGS', 'PACKAGING', 'FRESH_PRODUCE', 'TOPPINGS', 'DRESSINGS')
  AND UPPER("sku") NOT LIKE '%SPICES%';

-- 4. Add index for division filtering
CREATE INDEX IF NOT EXISTS "inventory_items_division_idx"
  ON "inventory_items" ("division");

-- ============================================================================
-- ROLLBACK PLAN (manual execution if rollback is ever required):
-- DROP INDEX IF EXISTS "inventory_items_division_idx";
-- ALTER TABLE "inventory_items" DROP COLUMN IF EXISTS "division";
-- DROP TYPE IF EXISTS "BusinessDivision";
-- ============================================================================
