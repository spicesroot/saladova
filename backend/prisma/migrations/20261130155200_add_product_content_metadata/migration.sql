-- AlterTable
ALTER TABLE "products" ADD COLUMN     "brand" VARCHAR(80),
ADD COLUMN     "calories" INTEGER,
ADD COLUMN     "carbs" DECIMAL(6,2),
ADD COLUMN     "fats" DECIMAL(6,2),
ADD COLUMN     "fibre" DECIMAL(6,2),
ADD COLUMN     "is_customizable" BOOLEAN NOT NULL DEFAULT true,
ADD COLUMN     "is_featured" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN     "is_high_protein" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN     "is_spicy" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN     "is_veg" BOOLEAN NOT NULL DEFAULT true,
ADD COLUMN     "metadata_json" JSONB,
ADD COLUMN     "natural_category" VARCHAR(40),
ADD COLUMN     "portion_label" VARCHAR(60),
ADD COLUMN     "protein" DECIMAL(6,2),
ADD COLUMN     "short_description" TEXT,
ADD COLUMN     "tag" VARCHAR(80),
ADD COLUMN     "total_weight_grams" INTEGER;

