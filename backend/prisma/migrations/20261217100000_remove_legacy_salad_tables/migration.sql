-- Cleanup Migration: Remove discontinued Salad-business tables, columns, FKs, and enums
-- Preserves all core E-commerce tables: customers, customer_addresses, categories, products,
-- saved_products, pricing_tiers, orders, order_items, shipping_zones, coupons,
-- inventory_items, inventory_movements, product_recipes, product_recipe_ingredients,
-- suppliers, purchase_orders, purchase_order_items, admin_roles, admin_users,
-- admin_otp_challenges, admin_sessions, audit_logs, platform_settings, ui_visibility_configs,
-- notification_templates, notification_logs.
--
-- IMPORTANT: DO NOT EXECUTE AGAINST PRODUCTION WITHOUT VERIFIED BACKUP AND EXPLICIT OWNER APPROVAL.

-- 1. Drop foreign keys and indexes on preserved tables referencing legacy Salad tables
ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_kitchen_id_fkey";
ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_delivery_slot_id_fkey";
ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_kitchen_batch_id_fkey";

DROP INDEX IF EXISTS "orders_kitchen_id_idx";
DROP INDEX IF EXISTS "orders_kitchen_batch_id_idx";

-- 2. Drop legacy Salad columns from preserved tables
ALTER TABLE "orders"
  DROP COLUMN IF EXISTS "kitchen_id",
  DROP COLUMN IF EXISTS "delivery_slot_id",
  DROP COLUMN IF EXISTS "kitchen_batch_id",
  DROP COLUMN IF EXISTS "kitchen_notes";

ALTER TABLE "customers"
  DROP COLUMN IF EXISTS "wellness_goal";

-- 3. Drop legacy Salad tables in safe dependency order (children first)
DROP TABLE IF EXISTS "delivery_assignments" CASCADE;
DROP TABLE IF EXISTS "delivery_personnel" CASCADE;

DROP TABLE IF EXISTS "subscription_pauses" CASCADE;
DROP TABLE IF EXISTS "subscription_skips" CASCADE;
DROP TABLE IF EXISTS "subscription_renewals" CASCADE;
DROP TABLE IF EXISTS "subscription_deliveries" CASCADE;
DROP TABLE IF EXISTS "subscriptions" CASCADE;
DROP TABLE IF EXISTS "subscription_plans" CASCADE;
DROP TABLE IF EXISTS "subscription_rules" CASCADE;
DROP TABLE IF EXISTS "wellness_goals" CASCADE;

DROP TABLE IF EXISTS "kitchen_preparation_batches" CASCADE;
DROP TABLE IF EXISTS "delivery_slots" CASCADE;
DROP TABLE IF EXISTS "delivery_zones" CASCADE;
DROP TABLE IF EXISTS "kitchens" CASCADE;

DROP TABLE IF EXISTS "byos_ingredients" CASCADE;
DROP TABLE IF EXISTS "byos_categories" CASCADE;

-- 4. Drop obsolete Salad-only enums
DROP TYPE IF EXISTS "DeliveryAssignmentStatus";
DROP TYPE IF EXISTS "BatchStatus";
DROP TYPE IF EXISTS "DeliveryStatus";
DROP TYPE IF EXISTS "SubscriptionStatus";
DROP TYPE IF EXISTS "MealSelectionModel";
DROP TYPE IF EXISTS "SubscriptionDurationModel";
DROP TYPE IF EXISTS "WellnessGoal";

-- =============================================================================
-- ROLLBACK PLAN (Restore from verified pre-migration pg_dump / Supabase backup)
-- =============================================================================
-- Because this migration drops 16 legacy Salad-business tables and columns,
-- forward-only rollback from SQL alone would recreate empty structures without data.
-- To roll back safely:
--   1. Restore the pre-migration Production pg_dump backup taken prior to running this migration.
--   2. Or check out the git commit prior to `20261217100000_remove_legacy_salad_tables` and re-apply.
