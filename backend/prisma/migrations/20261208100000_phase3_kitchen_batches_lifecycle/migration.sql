-- Safe, additive, reversible migration for Phase 3 Kitchen & Daily Batches lifecycle.
-- Links orders and subscription_deliveries to kitchen_preparation_batches and adds
-- idempotent inventory allocation/consumption timestamps to subscription_deliveries.

-- 1. Add kitchen_batch_id to orders
ALTER TABLE "orders"
  ADD COLUMN IF NOT EXISTS "kitchen_batch_id" UUID;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'orders_kitchen_batch_id_fkey'
  ) THEN
    ALTER TABLE "orders"
      ADD CONSTRAINT "orders_kitchen_batch_id_fkey"
      FOREIGN KEY ("kitchen_batch_id") REFERENCES "kitchen_preparation_batches"("id")
      ON DELETE SET NULL ON UPDATE CASCADE;
  END IF;
END
$$;

CREATE INDEX IF NOT EXISTS "orders_kitchen_batch_id_idx" ON "orders" ("kitchen_batch_id");

-- 2. Add kitchen_batch_id and inventory lifecycle timestamps to subscription_deliveries
ALTER TABLE "subscription_deliveries"
  ADD COLUMN IF NOT EXISTS "kitchen_batch_id" UUID,
  ADD COLUMN IF NOT EXISTS "allocated_inventory_at" TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS "consumed_inventory_at" TIMESTAMPTZ;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'subscription_deliveries_kitchen_batch_id_fkey'
  ) THEN
    ALTER TABLE "subscription_deliveries"
      ADD CONSTRAINT "subscription_deliveries_kitchen_batch_id_fkey"
      FOREIGN KEY ("kitchen_batch_id") REFERENCES "kitchen_preparation_batches"("id")
      ON DELETE SET NULL ON UPDATE CASCADE;
  END IF;
END
$$;

CREATE INDEX IF NOT EXISTS "subscription_deliveries_kitchen_batch_id_idx"
  ON "subscription_deliveries" ("kitchen_batch_id");

-- ============================================================================
-- ROLLBACK PLAN (manual execution if rollback is ever required):
-- DROP INDEX IF EXISTS "subscription_deliveries_kitchen_batch_id_idx";
-- ALTER TABLE "subscription_deliveries" DROP CONSTRAINT IF EXISTS "subscription_deliveries_kitchen_batch_id_fkey";
-- ALTER TABLE "subscription_deliveries"
--   DROP COLUMN IF EXISTS "consumed_inventory_at",
--   DROP COLUMN IF EXISTS "allocated_inventory_at",
--   DROP COLUMN IF EXISTS "kitchen_batch_id";
-- DROP INDEX IF EXISTS "orders_kitchen_batch_id_idx";
-- ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_kitchen_batch_id_fkey";
-- ALTER TABLE "orders" DROP COLUMN IF EXISTS "kitchen_batch_id";
-- ============================================================================
