-- Phase 4 Data Cleanup: Remove discontinued Salad CMS entries, categories, and unreferenced Salad products
-- Preserves all Natural Product categories (OIL, SAUCE, SPICES, VINEGAR) and all 6 Natural Products.
-- Checks order_items before deleting legacy Salad products; deactivates instead if referenced.

-- 1. Remove obsolete Salad-only homepage CMS entries
DELETE FROM "platform_settings"
WHERE "key" IN (
  'website_favorites_section',
  'website_subscription_banner',
  'website_hot_picks_section',
  'website_subscription_banner_url',
  'website_byos_banner_url'
);

-- 2. Safely remove or deactivate the 2 legacy Salad products
UPDATE "products"
SET "is_active" = false
WHERE "sku" IN (
  'ROLL-COTTAGE-CHEESE-BBQ-SANDWICH-1670',
  'SALADS-BBQ-GRILLED-CHICKEN-SALAD-6653'
)
AND EXISTS (
  SELECT 1 FROM "order_items" oi WHERE oi."product_id" = "products"."id"
);

DELETE FROM "products"
WHERE "sku" IN (
  'ROLL-COTTAGE-CHEESE-BBQ-SANDWICH-1670',
  'SALADS-BBQ-GRILLED-CHICKEN-SALAD-6653'
)
AND NOT EXISTS (
  SELECT 1 FROM "order_items" oi WHERE oi."product_id" = "products"."id"
);

-- 3. Safely remove or deactivate the 4 legacy Salad categories (only if no products remain attached)
UPDATE "categories"
SET "is_active" = false
WHERE "code" IN ('SALADS', 'SMOOTHIE', 'ROLL', 'MEALS')
AND EXISTS (
  SELECT 1 FROM "products" p WHERE p."category_id" = "categories"."id"
);

DELETE FROM "categories"
WHERE "code" IN ('SALADS', 'SMOOTHIE', 'ROLL', 'MEALS')
AND NOT EXISTS (
  SELECT 1 FROM "products" p WHERE p."category_id" = "categories"."id"
);
