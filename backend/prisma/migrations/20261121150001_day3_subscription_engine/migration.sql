-- AlterTable
ALTER TABLE "subscription_plans" ADD COLUMN "delivery_fee" DECIMAL(10,2) NOT NULL DEFAULT 0.00,
ADD COLUMN "description" TEXT,
ADD COLUMN "discount_percentage" DECIMAL(5,2) NOT NULL DEFAULT 0.00,
ADD COLUMN "display_order" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN "included_meal_options" JSONB,
ADD COLUMN "is_featured" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN "meal_selection_rules" JSONB,
ADD COLUMN "terms" TEXT;

-- AlterTable
ALTER TABLE "subscriptions" ADD COLUMN "delivery_address_id" UUID,
ADD COLUMN "kitchen_id" UUID,
ADD COLUMN "pause_count" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN "payment_method" VARCHAR(30),
ADD COLUMN "payment_status" "PaymentStatus" NOT NULL DEFAULT 'PENDING',
ADD COLUMN "skip_count" INTEGER NOT NULL DEFAULT 0,
ADD COLUMN "wellness_goal" VARCHAR(50),
ALTER COLUMN "status" SET DEFAULT 'PENDING_PAYMENT';

-- CreateTable
CREATE TABLE "subscription_pauses" (
    "id" UUID NOT NULL,
    "subscription_id" UUID NOT NULL,
    "start_date" DATE NOT NULL,
    "end_date" DATE NOT NULL,
    "pause_days" INTEGER NOT NULL,
    "reason" VARCHAR(255),
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "subscription_pauses_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "subscription_skips" (
    "id" UUID NOT NULL,
    "subscription_id" UUID NOT NULL,
    "delivery_date" DATE NOT NULL,
    "reason" VARCHAR(255),
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "subscription_skips_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "subscription_renewals" (
    "id" UUID NOT NULL,
    "subscription_id" UUID NOT NULL,
    "renewal_number" VARCHAR(50) NOT NULL,
    "previous_expiry_date" DATE NOT NULL,
    "new_expiry_date" DATE NOT NULL,
    "additional_entitlement" INTEGER NOT NULL,
    "amount_paid" DECIMAL(10,2) NOT NULL,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "subscription_renewals_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "subscription_rules" (
    "id" UUID NOT NULL,
    "rule_key" VARCHAR(100) NOT NULL,
    "rule_value" JSONB NOT NULL,
    "description" VARCHAR(255),
    "updated_at" TIMESTAMPTZ NOT NULL,

    CONSTRAINT "subscription_rules_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "wellness_goals" (
    "id" UUID NOT NULL,
    "code" VARCHAR(50) NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "tagline" VARCHAR(150),
    "description" TEXT,
    "recommended_categories" JSONB,
    "target_calories" INTEGER,
    "target_protein" DECIMAL(5,1),
    "target_carbs" DECIMAL(5,1),
    "target_fats" DECIMAL(5,1),
    "display_order" INTEGER NOT NULL DEFAULT 0,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "wellness_goals_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "subscription_pauses_subscription_id_idx" ON "subscription_pauses"("subscription_id");

-- CreateIndex
CREATE INDEX "subscription_skips_subscription_id_idx" ON "subscription_skips"("subscription_id");

-- CreateIndex
CREATE UNIQUE INDEX "subscription_renewals_renewal_number_key" ON "subscription_renewals"("renewal_number");

-- CreateIndex
CREATE INDEX "subscription_renewals_subscription_id_idx" ON "subscription_renewals"("subscription_id");

-- CreateIndex
CREATE UNIQUE INDEX "subscription_rules_rule_key_key" ON "subscription_rules"("rule_key");

-- CreateIndex
CREATE UNIQUE INDEX "wellness_goals_code_key" ON "wellness_goals"("code");

-- AddForeignKey
ALTER TABLE "subscriptions" ADD CONSTRAINT "subscriptions_delivery_address_id_fkey" FOREIGN KEY ("delivery_address_id") REFERENCES "customer_addresses"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscriptions" ADD CONSTRAINT "subscriptions_kitchen_id_fkey" FOREIGN KEY ("kitchen_id") REFERENCES "kitchens"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscription_pauses" ADD CONSTRAINT "subscription_pauses_subscription_id_fkey" FOREIGN KEY ("subscription_id") REFERENCES "subscriptions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscription_skips" ADD CONSTRAINT "subscription_skips_subscription_id_fkey" FOREIGN KEY ("subscription_id") REFERENCES "subscriptions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscription_renewals" ADD CONSTRAINT "subscription_renewals_subscription_id_fkey" FOREIGN KEY ("subscription_id") REFERENCES "subscriptions"("id") ON DELETE CASCADE ON UPDATE CASCADE;
