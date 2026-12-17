# Database Migration & Rollback Checklist

> **Status:** Ready for staging / verified-backup execution. **NOT** executed against production.

---

## 1. Migration Dependency Order (`backend/prisma/migrations/`)

All 13 migrations in `backend/prisma/migrations/` are strictly ordered by timestamp:

1. `20261121110710_init_schema` — Core schema (`Customer`, `Product`, `Category`, `Order`, `InventoryItem`, etc.)
2. `20261121150000_add_pending_payment_status` — `PaymentStatus.PENDING`
3. `20261121150001_day3_subscription_engine` — Legacy subscription tables (retained non-destructively)
4. `20261122120000_day4_business_operations` — Suppliers, Purchase Orders, legacy operational tables
5. `20261126120000_add_saved_products` — `CustomerSavedProduct`
6. `20261127133000_admin_phone_otp_sessions` — Admin OTP sessions
7. `20261127170000_phase2b_byos_management` — Legacy BYOS metadata
8. `20261130155200_add_product_content_metadata` — `Product.metadataJson` (pack sizes, pricing tiers)
9. `20261203123000_add_order_subscription_indexes` — Performance indexes on orders
10. `20261208080000_add_inventory_business_division` — `businessDivision` (`SALADOVA_FRESH` / `SPICES_ROOTS_PANTRY`) & canonical unit fields *(pending on prod)*
11. `20261208090000_phase2_suppliers_po_divisions` — Supplier & PO division separation *(pending on prod)*
12. `20261208100000_phase3_kitchen_batches_lifecycle` — Kitchen batch lifecycle *(additive, retained non-destructively)*
13. `20261216100000_ecommerce_shipping_coupons_returns` — **New E-commerce Transformation Migration**:
    - Creates enums: `CouponDiscountType`, `ShipmentStatus`, `ReturnStatus`
    - Creates tables: `shipping_zones`, `coupons`
    - Alters `orders`: makes `kitchen_id`, `delivery_slot_id`, `delivery_date` nullable
    - Adds additive columns on `orders`: `shipping_zone_id`, `tax_amount`, `coupon_code`, `shipment_status`, `courier_name`, `tracking_number`, `tracking_url`, `shipped_at`, `delivered_at`, `estimated_delivery_date`, `cancellation_reason`, `cancelled_at`, `return_status`, `return_reason`, `return_requested_at`, `return_resolved_at`
    - Adds FK `orders_shipping_zone_id_fkey` (`ON DELETE SET NULL ON UPDATE CASCADE`) and index `orders_shipping_zone_id_idx`

---

## 2. Pre-Flight Checklist (Mandatory Before Any Execution)

- [ ] Verify target environment is **Staging** or a **verified-backup Production** window (never run unbacked).
- [ ] Take and verify a full `pg_dump` / Supabase backup before applying migrations; record backup checksum and timestamp.
- [ ] Confirm `DATABASE_URL` and `DIRECT_URL` point to the intended target database (verify project ref, never guess).
- [ ] Run `npx prisma validate` (must exit 0).
- [ ] Run `npx prisma migrate status` against target DB to confirm exact pending migrations.

---

## 3. Execution Steps (When Approved)

```bash
cd backend
npx prisma validate
npx prisma migrate status
npx prisma migrate deploy
npx prisma generate
```

---

## 4. Rollback Procedure (`20261216100000_ecommerce_shipping_coupons_returns`)

If rollback is required immediately after applying `20261216100000_ecommerce_shipping_coupons_returns`:

1. Restore from the pre-migration verified backup (preferred if new data was written), **OR** execute the exact reverse DDL embedded in `migration.sql`:
   - `DROP INDEX IF EXISTS "orders_shipping_zone_id_idx";`
   - `ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_shipping_zone_id_fkey";`
   - Drop the 16 newly added columns on `"orders"` (`return_resolved_at` ... `shipping_zone_id`).
   - `DROP TABLE IF EXISTS "coupons";`
   - `DROP TABLE IF EXISTS "shipping_zones";`
   - `DROP TYPE IF EXISTS "ReturnStatus";` / `"ShipmentStatus"` / `"CouponDiscountType"`.
   - Restore `NOT NULL` on `kitchen_id`, `delivery_slot_id`, `delivery_date` only if no rows contain `NULL` values.
2. Mark migration rolled back in `_prisma_migrations` (`npx prisma migrate resolve --rolled-back 20261216100000_ecommerce_shipping_coupons_returns`).

---

## 5. Post-Migration Database Verification Checklist

- [ ] `npx prisma migrate status` reports all migrations applied and zero drift.
- [ ] Verify `shipping_zones` and `coupons` tables exist with unique indexes on `code`.
- [ ] Verify `orders.kitchen_id`, `orders.delivery_slot_id`, and `orders.delivery_date` accept `NULL`.
- [ ] Verify existing `orders`, `products`, `inventory_items`, `suppliers`, `purchase_orders`, and `media`/banner records are intact with unchanged row counts.
- [ ] Seed at least one default `ShippingZone` (e.g., `PAN_INDIA` with `isDefault = true`) via Admin before testing checkout.
