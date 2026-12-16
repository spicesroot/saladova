import { BadRequestException, Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { CatalogService } from '../catalog/catalog.service';
import { CalculateByosDto, UpdateByosSettingsDto } from './byos.dto';

const BYOS_BASE_PRICE_KEY = 'byos_base_price';
const DEFAULT_BYOS_BASE_PRICE = 249.0;

interface GroupRule {
  isMandatory: boolean;
  minSelections: number;
  maxSelections: number;
  description: string;
}

const DEFAULT_GROUP_RULES: Record<string, GroupRule> = {
  VEGGIES: {
    isMandatory: false,
    minSelections: 0,
    maxSelections: 5,
    description: 'Choose fresh crisp veggies for your bowl.',
  },
  TOPPINGS: {
    isMandatory: false,
    minSelections: 0,
    maxSelections: 5,
    description: 'Add roasted & crunchy toppings.',
  },
  PROTEIN: {
    isMandatory: false,
    minSelections: 0,
    maxSelections: 3,
    description: 'Add high-protein portions.',
  },
  CHEESE: {
    isMandatory: false,
    minSelections: 0,
    maxSelections: 3,
    description: 'Add artisanal cheeses.',
  },
  FRUITS_NUTS: {
    isMandatory: false,
    minSelections: 0,
    maxSelections: 3,
    description: 'Add fresh fruits & crunchy nuts.',
  },
  DIPS: {
    isMandatory: false,
    minSelections: 0,
    maxSelections: 2,
    description: 'Finish with house dips & dressings.',
  },
};

interface NutritionMeta {
  unitOfMeasure: string;
  standardPortionQty: number;
  maxPortions: number;
  extraPortionPrice: number;
  calories: number;
  proteinGrams: number;
  carbsGrams: number;
  fatsGrams: number;
  fibreGrams: number;
}

const DEFAULT_NUTRITION_META: NutritionMeta = {
  unitOfMeasure: 'g',
  standardPortionQty: 50,
  maxPortions: 3,
  extraPortionPrice: 0,
  calories: 40,
  proteinGrams: 1.5,
  carbsGrams: 5.0,
  fatsGrams: 0.5,
  fibreGrams: 1.5,
};

@Injectable()
export class ByosService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly catalogService: CatalogService,
  ) {}

  async getBaseSaladPrice(): Promise<number> {
    const setting = await this.prisma.platformSetting.findUnique({
      where: { key: BYOS_BASE_PRICE_KEY },
    });
    const parsed = setting ? Number(setting.value) : NaN;
    if (!Number.isFinite(parsed) || parsed <= 0) {
      return DEFAULT_BYOS_BASE_PRICE;
    }
    return parsed;
  }

  private resolveGroupRule(groupKey: string, groupLabel: string): GroupRule {
    return (
      DEFAULT_GROUP_RULES[groupKey.toUpperCase()] ?? {
        isMandatory: false,
        minSelections: 0,
        maxSelections: 5,
        description: `Select from ${groupLabel}.`,
      }
    );
  }

  /**
   * Optional read-only nutrition/portion metadata lookup from legacy byosIngredient
   * rows by normalized ingredient name. Never adds or exposes non-library items.
   */
  private async getNutritionLookupByName(): Promise<Map<string, NutritionMeta>> {
    const rows = await this.prisma.byosIngredient.findMany({
      select: {
        name: true,
        unitOfMeasure: true,
        standardPortionQty: true,
        maxPortions: true,
        extraPortionPrice: true,
        calories: true,
        proteinGrams: true,
        carbsGrams: true,
        fatsGrams: true,
        fibreGrams: true,
      },
    });
    const map = new Map<string, NutritionMeta>();
    for (const r of rows) {
      const key = r.name.trim().toLowerCase();
      if (!key || map.has(key)) continue;
      map.set(key, {
        unitOfMeasure: r.unitOfMeasure || 'g',
        standardPortionQty: Number(r.standardPortionQty) || 50,
        maxPortions: r.maxPortions || 3,
        extraPortionPrice: Number(r.extraPortionPrice) || 0,
        calories: Number(r.calories) || 40,
        proteinGrams: Number(r.proteinGrams) || 1.5,
        carbsGrams: Number(r.carbsGrams) || 5.0,
        fatsGrams: Number(r.fatsGrams) || 0.5,
        fibreGrams: Number(r.fibreGrams) || 1.5,
      });
    }
    return map;
  }

  // =========================================================================
  // PUBLIC CUSTOMER BYOS CONFIG & CALCULATION (SINGLE SOURCE: INGREDIENT LIBRARY)
  // =========================================================================

  async getByosConfig(platform?: string) {
    const [baseSaladPrice, library, nutritionMap, visibilities] =
      await Promise.all([
        this.getBaseSaladPrice(),
        this.catalogService.getIngredientLibrary(false),
        this.getNutritionLookupByName(),
        platform
          ? this.prisma.uiVisibilityConfig.findMany({
              where: { componentKey: { startsWith: 'byos.' } },
            })
          : Promise.resolve([]),
      ]);

    const normalizedPlatform = platform?.trim().toUpperCase();
    const hiddenKeys = new Set<string>();
    if (normalizedPlatform) {
      for (const v of visibilities) {
        if (v.currentState === 'HIDE') {
          hiddenKeys.add(v.componentKey);
          continue;
        }
        const overrides = v.platformOverrides as Record<string, string> | null;
        if (overrides && overrides[normalizedPlatform] === 'HIDE') {
          hiddenKeys.add(v.componentKey);
        }
      }
    }

    const categories = library.groups
      .filter((g) => !hiddenKeys.has(`byos.category.${g.key}`))
      .map((group) => {
        const rule = this.resolveGroupRule(group.key, group.label);
        const groupItems = library.items
          .filter(
            (item) =>
              item.groupKey === group.key &&
              !hiddenKeys.has(`byos.ingredient.${item.id}`),
          )
          .map((item) => {
            const meta =
              nutritionMap.get(item.name.trim().toLowerCase()) ??
              DEFAULT_NUTRITION_META;
            return {
              id: item.id,
              byosCategoryId: group.key,
              name: item.name,
              imageUrl: item.imagePath || null,
              unitOfMeasure: meta.unitOfMeasure,
              standardPortionQty: meta.standardPortionQty,
              portionStep: 1.0,
              maxPortions: meta.maxPortions,
              extraPortionPrice: meta.extraPortionPrice,
              calories: meta.calories,
              proteinGrams: meta.proteinGrams,
              carbsGrams: meta.carbsGrams,
              fatsGrams: meta.fatsGrams,
              fibreGrams: meta.fibreGrams,
              isInStock: true,
              isActive: true,
            };
          });

        return {
          id: group.key,
          code: group.key,
          name: group.label,
          description: rule.description,
          displayOrder: group.displayOrder,
          isMandatory: rule.isMandatory,
          minSelections: rule.minSelections,
          maxSelections: rule.maxSelections,
          isActive: true,
          ingredients: groupItems,
        };
      });

    return {
      baseSaladPrice,
      categories,
    };
  }

  async calculateCustomSalad(dto: CalculateByosDto) {
    if (!dto.selections || dto.selections.length === 0) {
      throw new BadRequestException(
        'At least one ingredient must be selected.',
      );
    }

    const [baseSaladPrice, library, nutritionMap] = await Promise.all([
      this.getBaseSaladPrice(),
      this.catalogService.getIngredientLibrary(false),
      this.getNutritionLookupByName(),
    ]);

    const groupMap = new Map(library.groups.map((g) => [g.key, g]));
    const itemMap = new Map(library.items.map((i) => [i.id, i]));

    let extraIngredientsPrice = 0.0;
    let totalCalories = 0.0;
    let totalProteinGrams = 0.0;
    let totalCarbsGrams = 0.0;
    let totalFatsGrams = 0.0;
    let totalFibreGrams = 0.0;
    let totalWeightGrams = 0.0;

    const categoryCounts: Record<string, number> = {};
    const itemizedSummary: Array<Record<string, unknown>> = [];

    for (const sel of dto.selections) {
      const item = itemMap.get(sel.ingredientId);
      if (!item) {
        throw new BadRequestException(
          `Ingredient '${sel.ingredientId}' is unavailable or hidden.`,
        );
      }
      const group = groupMap.get(item.groupKey);
      if (!group) {
        throw new BadRequestException(
          `Group for ingredient '${item.name}' does not exist.`,
        );
      }

      const meta =
        nutritionMap.get(item.name.trim().toLowerCase()) ??
        DEFAULT_NUTRITION_META;

      if (sel.portions > meta.maxPortions) {
        throw new BadRequestException(
          `Ingredient '${item.name}' exceeds max allowed portions (${meta.maxPortions}).`,
        );
      }

      categoryCounts[group.key] =
        (categoryCounts[group.key] || 0) + sel.portions;

      const portionQty = meta.standardPortionQty * sel.portions;
      const extraPrice = meta.extraPortionPrice * sel.portions;
      const cals = meta.calories * sel.portions;
      const protein = meta.proteinGrams * sel.portions;
      const carbs = meta.carbsGrams * sel.portions;
      const fats = meta.fatsGrams * sel.portions;
      const fibre = meta.fibreGrams * sel.portions;

      extraIngredientsPrice += extraPrice;
      totalCalories += cals;
      totalProteinGrams += protein;
      totalCarbsGrams += carbs;
      totalFatsGrams += fats;
      totalFibreGrams += fibre;
      totalWeightGrams += portionQty;

      itemizedSummary.push({
        ingredientId: item.id,
        ...(item.inventoryItemId ? { inventoryItemId: item.inventoryItemId } : {}),
        byosCategoryId: group.key,
        categoryCode: group.key,
        category: group.label,
        name: item.name,
        unitOfMeasure: item.unitOfMeasure ?? meta.unitOfMeasure,
        standardPortionQty: meta.standardPortionQty,
        portions: sel.portions,
        weightGrams: parseFloat(portionQty.toFixed(2)),
        extraPortionPrice: meta.extraPortionPrice,
        extraPrice: parseFloat(extraPrice.toFixed(2)),
        calories: parseFloat(cals.toFixed(1)),
        proteinGrams: parseFloat(protein.toFixed(1)),
        carbsGrams: parseFloat(carbs.toFixed(1)),
        fatsGrams: parseFloat(fats.toFixed(1)),
        fibreGrams: parseFloat(fibre.toFixed(1)),
      });
    }

    for (const group of library.groups) {
      const rule = this.resolveGroupRule(group.key, group.label);
      const count = categoryCounts[group.key] || 0;
      if (count > rule.maxSelections) {
        throw new BadRequestException(
          `Group '${group.label}' exceeds the maximum allowed selection of ${rule.maxSelections}.`,
        );
      }
    }

    const totalPrice = baseSaladPrice + extraIngredientsPrice;

    return {
      success: true,
      data: {
        baseSaladPrice: parseFloat(baseSaladPrice.toFixed(2)),
        extraIngredientsPrice: parseFloat(extraIngredientsPrice.toFixed(2)),
        totalPrice: parseFloat(totalPrice.toFixed(2)),
        totalWeightGrams: parseFloat(totalWeightGrams.toFixed(1)),
        nutrition: {
          calories: parseFloat(totalCalories.toFixed(1)),
          proteinGrams: parseFloat(totalProteinGrams.toFixed(1)),
          carbsGrams: parseFloat(totalCarbsGrams.toFixed(1)),
          fatsGrams: parseFloat(totalFatsGrams.toFixed(1)),
          fibreGrams: parseFloat(totalFibreGrams.toFixed(1)),
        },
        itemizedSummary,
      },
    };
  }

  // =========================================================================
  // ADMIN BYOS OVERVIEW & SETTINGS
  // =========================================================================

  async getAdminOverview() {
    const [baseSaladPrice, library] = await Promise.all([
      this.getBaseSaladPrice(),
      this.catalogService.getIngredientLibrary(true),
    ]);

    const totalIngredients = library.items.length;
    const visibleIngredients = library.items.filter((i) => i.isVisible).length;
    const categories = library.groups.map((g) => {
      const count = library.items.filter((i) => i.groupKey === g.key).length;
      const rule = this.resolveGroupRule(g.key, g.label);
      return {
        id: g.key,
        code: g.key,
        name: g.label,
        displayOrder: g.displayOrder,
        isMandatory: rule.isMandatory,
        minSelections: rule.minSelections,
        maxSelections: rule.maxSelections,
        isActive: true,
        _count: { ingredients: count },
      };
    });

    const linkedInventoryCount = library.items.filter(
      (i) => typeof i.inventoryItemId === 'string' && i.inventoryItemId.trim().length > 0,
    ).length;

    return {
      baseSaladPrice,
      totalCategories: library.groups.length,
      activeCategories: library.groups.length,
      totalIngredients,
      activeIngredients: visibleIngredients,
      inStockIngredients: visibleIngredients,
      outOfStockIngredients: totalIngredients - visibleIngredients,
      linkedInventoryCount,
      categories,
    };
  }

  async getAdminSettings() {
    const baseSaladPrice = await this.getBaseSaladPrice();
    return {
      baseSaladPrice,
      settingKey: BYOS_BASE_PRICE_KEY,
    };
  }

  async updateAdminSettings(dto: UpdateByosSettingsDto, adminUserId: string) {
    if (dto.baseSaladPrice <= 0) {
      throw new BadRequestException('Base salad price must be greater than 0.');
    }

    const oldPrice = await this.getBaseSaladPrice();
    const nextPriceStr = dto.baseSaladPrice.toFixed(2).replace(/\.00$/, '');

    return this.prisma.$transaction(async (tx) => {
      await tx.platformSetting.upsert({
        where: { key: BYOS_BASE_PRICE_KEY },
        update: { value: nextPriceStr },
        create: {
          key: BYOS_BASE_PRICE_KEY,
          value: nextPriceStr,
          description: 'Central Build Your Own Salad base bowl price in INR',
        },
      });

      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_BYOS_SETTINGS',
          resourceType: 'PlatformSetting',
          resourceId: BYOS_BASE_PRICE_KEY,
          diffJson: {
            oldBaseSaladPrice: oldPrice,
            newBaseSaladPrice: dto.baseSaladPrice,
          } as Prisma.InputJsonValue,
        },
      });

      return {
        baseSaladPrice: dto.baseSaladPrice,
        settingKey: BYOS_BASE_PRICE_KEY,
      };
    });
  }
}
