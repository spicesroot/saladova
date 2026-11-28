-- AlterTable
ALTER TABLE "byos_categories"
ADD COLUMN "description" TEXT,
ADD COLUMN "is_active" BOOLEAN NOT NULL DEFAULT true;

-- AlterTable
ALTER TABLE "byos_ingredients"
ADD COLUMN "description" TEXT,
ADD COLUMN "image_url" TEXT,
ADD COLUMN "portion_step" DECIMAL(6,2) NOT NULL DEFAULT 1.0,
ADD COLUMN "max_portions" INTEGER NOT NULL DEFAULT 5,
ADD COLUMN "fibre_grams" DECIMAL(6,1) NOT NULL DEFAULT 0.0,
ADD COLUMN "is_active" BOOLEAN NOT NULL DEFAULT true;
