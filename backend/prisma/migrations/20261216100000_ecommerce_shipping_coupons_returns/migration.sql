-- Safe, additive, reversible migration for Natural Products E-commerce transformation:
-- Adds ShippingZone, Coupon, courier/tracking/return fields on Order, and makes
-- legacy kitchen_id / delivery_slot_id / delivery_date nullable on orders without dropping data.

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'CouponDiscountType') THEN
    CREATE TYPE "CouponDiscountType" AS ENUM ('PERCENTAGE', 'FIXED');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'ShipmentStatus') THEN
    CREATE TYPE "ShipmentStatus" AS ENUM (
      'PENDING_DISPATCH', 'PACKED', 'SHIPPED', 'IN_TRANSIT',
      'OUT_FOR_DELIVERY', 'DELIVERED', 'FAILED', 'RETURNED', 'CANCELLED'
    );
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'ReturnStatus') THEN
    CREATE TYPE "ReturnStatus" AS ENUM (
      'NONE', 'REQUESTED', 'APPROVED', 'REJECTED',
      'RECEIVED_RESTOCKED', 'REFUND_PENDING', 'REFUNDED'
    );
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS "shipping_zones" (
  "id" UUID NOT NULL DEFAULT gen_random_uuid(),
  "code" VARCHAR(50) NOT NULL,
  "name" VARCHAR(100) NOT NULL,
  "pincode_prefixes" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "states" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "shipping_fee" DECIMAL(10,2) NOT NULL DEFAULT 49.00,
  "free_shipping_threshold" DECIMAL(10,2) NOT NULL DEFAULT 499.00,
  "estimated_days_min" INTEGER NOT NULL DEFAULT 2,
  "estimated_days_max" INTEGER NOT NULL DEFAULT 5,
  "is_default" BOOLEAN NOT NULL DEFAULT false,
  "is_active" BOOLEAN NOT NULL DEFAULT true,
  "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "shipping_zones_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "shipping_zones_code_key" ON "shipping_zones"("code");

CREATE TABLE IF NOT EXISTS "coupons" (
  "id" UUID NOT NULL DEFAULT gen_random_uuid(),
  "code" VARCHAR(50) NOT NULL,
  "description" VARCHAR(255),
  "discount_type" "CouponDiscountType" NOT NULL,
  "discount_value" DECIMAL(10,2) NOT NULL,
  "min_order_amount" DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  "max_discount_amount" DECIMAL(10,2),
  "usage_limit" INTEGER,
  "used_count" INTEGER NOT NULL DEFAULT 0,
  "starts_at" TIMESTAMPTZ,
  "expires_at" TIMESTAMPTZ,
  "is_active" BOOLEAN NOT NULL DEFAULT true,
  "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updated_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "coupons_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "coupons_code_key" ON "coupons"("code");

ALTER TABLE "orders"
  ALTER COLUMN "kitchen_id" DROP NOT NULL,
  ALTER COLUMN "delivery_slot_id" DROP NOT NULL,
  ALTER COLUMN "delivery_date" DROP NOT NULL;

ALTER TABLE "orders"
  ADD COLUMN IF NOT EXISTS "shipping_zone_id" UUID,
  ADD COLUMN IF NOT EXISTS "tax_amount" DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS "coupon_code" VARCHAR(50),
  ADD COLUMN IF NOT EXISTS "shipment_status" "ShipmentStatus" NOT NULL DEFAULT 'PENDING_DISPATCH',
  ADD COLUMN IF NOT EXISTS "courier_name" VARCHAR(100),
  ADD COLUMN IF NOT EXISTS "tracking_number" VARCHAR(100),
  ADD COLUMN IF NOT EXISTS "tracking_url" VARCHAR(500),
  ADD COLUMN IF NOT EXISTS "shipped_at" TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS "delivered_at" TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS "estimated_delivery_date" DATE,
  ADD COLUMN IF NOT EXISTS "cancellation_reason" TEXT,
  ADD COLUMN IF NOT EXISTS "cancelled_at" TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS "return_status" "ReturnStatus" NOT NULL DEFAULT 'NONE',
  ADD COLUMN IF NOT EXISTS "return_reason" TEXT,
  ADD COLUMN IF NOT EXISTS "return_requested_at" TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS "return_resolved_at" TIMESTAMPTZ;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'orders_shipping_zone_id_fkey'
  ) THEN
    ALTER TABLE "orders"
      ADD CONSTRAINT "orders_shipping_zone_id_fkey"
      FOREIGN KEY ("shipping_zone_id") REFERENCES "shipping_zones"("id")
      ON DELETE SET NULL ON UPDATE CASCADE;
  END IF;
END
$$;

CREATE INDEX IF NOT EXISTS "orders_shipping_zone_id_idx" ON "orders"("shipping_zone_id");

-- ============================================================================
-- ROLLBACK PLAN:
-- DROP INDEX IF EXISTS "orders_shipping_zone_id_idx";
-- ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "orders_shipping_zone_id_fkey";
-- ALTER TABLE "orders"
--   DROP COLUMN IF EXISTS "return_resolved_at",
--   DROP COLUMN IF EXISTS "return_requested_at",
--   DROP COLUMN IF EXISTS "return_reason",
--   DROP COLUMN IF EXISTS "return_status",
--   DROP COLUMN IF EXISTS "cancelled_at",
--   DROP COLUMN IF EXISTS "cancellation_reason",
--   DROP COLUMN IF EXISTS "estimated_delivery_date",
--   DROP COLUMN IF EXISTS "delivered_at",
--   DROP COLUMN IF EXISTS "shipped_at",
--   DROP COLUMN IF EXISTS "tracking_url",
--   DROP COLUMN IF EXISTS "tracking_number",
--   DROP COLUMN IF EXISTS "courier_name",
--   DROP COLUMN IF EXISTS "shipment_status",
--   DROP COLUMN IF EXISTS "coupon_code",
--   DROP COLUMN IF EXISTS "tax_amount",
--   DROP COLUMN IF EXISTS "shipping_zone_id";
-- DROP TABLE IF EXISTS "coupons";
-- DROP TABLE IF EXISTS "shipping_zones";
-- DROP TYPE IF EXISTS "ReturnStatus";
-- DROP TYPE IF EXISTS "ShipmentStatus";
-- DROP TYPE IF EXISTS "CouponDiscountType";
-- ============================================================================
