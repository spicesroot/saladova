-- CreateTable
CREATE TABLE "saved_products" (
    "id" UUID NOT NULL,
    "customer_id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "saved_products_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "saved_products_customer_id_idx" ON "saved_products"("customer_id");

-- CreateIndex
CREATE UNIQUE INDEX "saved_products_customer_id_product_id_key" ON "saved_products"("customer_id", "product_id");

-- AddForeignKey
ALTER TABLE "saved_products" ADD CONSTRAINT "saved_products_customer_id_fkey" FOREIGN KEY ("customer_id") REFERENCES "customers"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "saved_products" ADD CONSTRAINT "saved_products_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE CASCADE ON UPDATE CASCADE;
