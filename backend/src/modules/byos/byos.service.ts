import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  CalculateByosDto,
  CreateByosCategoryDto,
  CreateByosIngredientDto,
  ReorderByosCategoryItemDto,
  UpdateByosCategoryDto,
  UpdateByosIngredientDto,
  UpdateByosSettingsDto,
} from './byos.dto';

const BYOS_BASE_PRICE_KEY = 'byos_base_price';
const DEFAULT_BYOS_BASE_PRICE = 249.0;

@Injectable()
export class ByosService {
  constructor(private readonly prisma: PrismaService) {}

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

  private isIngredientAvailable(ing: {
    isActive: boolean;
    isInStock: boolean;
    inventoryItem?: { isActive: boolean; availableStock: Prisma.Decimal } | null;
  }): boolean {
    if (!ing.isActive || !ing.isInStock) return false;
    if (ing.inventoryItem) {
      if (!ing.inventoryItem.isActive) return false;
      if (Number(ing.inventoryItem.availableStock) <= 0) return false;
    }
    return true;
  }

  // =========================================================================
  // PUBLIC CUSTOMER BYOS CONFIG & CALCULATION (SHARED BY WEB, ANDROID, iOS)
  // =========================================================================

  async getByosConfig(platform?: string) {
    const [baseSaladPrice, categories, visibilities] = await Promise.all([
      this.getBaseSaladPrice(),
      this.prisma.byosCategory.findMany({
        where: { isActive: true },
        orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
        include: {
          ingredients: {
            where: { isActive: true },
            orderBy: { name: 'asc' },
            include: {
              inventoryItem: {
                select: {
                  id: true,
                  sku: true,
                  name: true,
                  isActive: true,
                  availableStock: true,
                  unitOfMeasure: true,
                },
              },
            },
          },
        },
      }),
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

    const mappedCategories = categories
      .filter((c) => !hiddenKeys.has(`byos.category.${c.code}`))
      .map((cat) => ({
        ...cat,
        ingredients: cat.ingredients
          .filter((ing) => !hiddenKeys.has(`byos.ingredient.${ing.id}`))
          .map((ing) => {
            const effectiveInStock = this.isIngredientAvailable(ing);
            return {
              ...ing,
              isInStock: effectiveInStock,
            };
          }),
      }));

    return {
      baseSaladPrice,
      categories: mappedCategories,
    };
  }

  async calculateCustomSalad(dto: CalculateByosDto) {
    if (!dto.selections || dto.selections.length === 0) {
      throw new BadRequestException('At least one ingredient must be selected.');
    }

    const [baseSaladPrice, categories] = await Promise.all([
      this.getBaseSaladPrice(),
      this.prisma.byosCategory.findMany({
        where: { isActive: true },
        orderBy: { displayOrder: 'asc' },
      }),
    ]);

    const activeCategoryMap = new Map(categories.map((c) => [c.id, c]));

    const ingredientIds = Array.from(
      new Set(dto.selections.map((s) => s.ingredientId)),
    );
    const ingredients = await this.prisma.byosIngredient.findMany({
      where: { id: { in: ingredientIds } },
      include: {
        category: true,
        inventoryItem: {
          select: { isActive: true, availableStock: true },
        },
      },
    });

    const ingredientMap = new Map(ingredients.map((i) => [i.id, i]));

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
      const ing = ingredientMap.get(sel.ingredientId);
      if (!ing) {
        throw new BadRequestException(
          `Ingredient ID '${sel.ingredientId}' not found.`,
        );
      }
      if (!activeCategoryMap.has(ing.byosCategoryId)) {
        throw new BadRequestException(
          `Category for ingredient '${ing.name}' is currently inactive.`,
        );
      }
      if (!this.isIngredientAvailable(ing)) {
        throw new BadRequestException(
          `Ingredient '${ing.name}' is currently out of stock or unavailable.`,
        );
      }
      if (sel.portions > ing.maxPortions) {
        throw new BadRequestException(
          `Ingredient '${ing.name}' exceeds max allowed portions (${ing.maxPortions}).`,
        );
      }

      categoryCounts[ing.byosCategoryId] =
        (categoryCounts[ing.byosCategoryId] || 0) + sel.portions;

      const portionQty = Number(ing.standardPortionQty) * sel.portions;
      const extraPrice = Number(ing.extraPortionPrice) * sel.portions;
      const cals = Number(ing.calories) * sel.portions;
      const protein = Number(ing.proteinGrams) * sel.portions;
      const carbs = Number(ing.carbsGrams) * sel.portions;
      const fats = Number(ing.fatsGrams) * sel.portions;
      const fibre = Number(ing.fibreGrams) * sel.portions;

      extraIngredientsPrice += extraPrice;
      totalCalories += cals;
      totalProteinGrams += protein;
      totalCarbsGrams += carbs;
      totalFatsGrams += fats;
      totalFibreGrams += fibre;
      totalWeightGrams += portionQty;

      itemizedSummary.push({
        ingredientId: ing.id,
        byosCategoryId: ing.byosCategoryId,
        categoryCode: ing.category.code,
        category: ing.category.name,
        name: ing.name,
        unitOfMeasure: ing.unitOfMeasure,
        standardPortionQty: Number(ing.standardPortionQty),
        portions: sel.portions,
        weightGrams: parseFloat(portionQty.toFixed(2)),
        extraPortionPrice: Number(ing.extraPortionPrice),
        extraPrice: parseFloat(extraPrice.toFixed(2)),
        calories: parseFloat(cals.toFixed(1)),
        proteinGrams: parseFloat(protein.toFixed(1)),
        carbsGrams: parseFloat(carbs.toFixed(1)),
        fatsGrams: parseFloat(fats.toFixed(1)),
        fibreGrams: parseFloat(fibre.toFixed(1)),
      });
    }

    for (const cat of categories) {
      const count = categoryCounts[cat.id] || 0;
      if (cat.isMandatory && count < Math.max(1, cat.minSelections)) {
        throw new BadRequestException(
          `Category '${cat.name}' is mandatory. Please select at least ${Math.max(1, cat.minSelections)} option(s).`,
        );
      }
      if (!cat.isMandatory && cat.minSelections > 0 && count < cat.minSelections) {
        throw new BadRequestException(
          `Category '${cat.name}' requires at least ${cat.minSelections} selection(s).`,
        );
      }
      if (count > cat.maxSelections) {
        throw new BadRequestException(
          `Category '${cat.name}' exceeds the maximum allowed selection of ${cat.maxSelections}.`,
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
    const [baseSaladPrice, categories, ingredients] = await Promise.all([
      this.getBaseSaladPrice(),
      this.prisma.byosCategory.findMany({
        orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
        include: { _count: { select: { ingredients: true } } },
      }),
      this.prisma.byosIngredient.findMany({
        include: {
          inventoryItem: { select: { isActive: true, availableStock: true } },
        },
      }),
    ]);

    const activeCategories = categories.filter((c) => c.isActive).length;
    const activeIngredients = ingredients.filter((i) => i.isActive).length;
    const inStockIngredients = ingredients.filter((i) =>
      this.isIngredientAvailable(i),
    ).length;
    const linkedInventoryCount = ingredients.filter(
      (i) => i.inventoryItemId !== null,
    ).length;

    return {
      baseSaladPrice,
      totalCategories: categories.length,
      activeCategories,
      totalIngredients: ingredients.length,
      activeIngredients,
      inStockIngredients,
      outOfStockIngredients: activeIngredients - inStockIngredients,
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

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_BYOS_SETTINGS',
        resourceType: 'PlatformSetting',
        resourceId: BYOS_BASE_PRICE_KEY,
        diffJson: {
          oldBaseSaladPrice: oldPrice,
          newBaseSaladPrice: dto.baseSaladPrice,
        },
      });

      return {
        baseSaladPrice: dto.baseSaladPrice,
        settingKey: BYOS_BASE_PRICE_KEY,
      };
    });
  }

  // =========================================================================
  // ADMIN BYOS CATEGORY MANAGEMENT
  // =========================================================================

  async getAdminCategories(params?: { search?: string; isActive?: string }) {
    const where: Prisma.ByosCategoryWhereInput = {};
    const search = params?.search?.trim();
    if (search) {
      where.OR = [
        { name: { contains: search, mode: 'insensitive' } },
        { code: { contains: search, mode: 'insensitive' } },
      ];
    }
    if (params?.isActive === 'true') where.isActive = true;
    if (params?.isActive === 'false') where.isActive = false;

    return this.prisma.byosCategory.findMany({
      where,
      include: {
        _count: { select: { ingredients: true } },
        ingredients: {
          orderBy: { name: 'asc' },
          select: { id: true, name: true, isActive: true, isInStock: true },
        },
      },
      orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
    });
  }

  async createCategory(dto: CreateByosCategoryDto, adminUserId: string) {
    const code = dto.code.trim().toUpperCase();
    const existing = await this.prisma.byosCategory.findUnique({ where: { code } });
    if (existing) {
      throw new ConflictException(`BYOS category code "${code}" already exists.`);
    }

    const minSel = dto.minSelections ?? 0;
    const maxSel = dto.maxSelections ?? 5;
    if (maxSel < minSel) {
      throw new BadRequestException(
        'Max selections cannot be less than min selections.',
      );
    }

    let displayOrder = dto.displayOrder;
    if (displayOrder === undefined) {
      const agg = await this.prisma.byosCategory.aggregate({
        _max: { displayOrder: true },
      });
      displayOrder = (agg._max.displayOrder ?? 0) + 1;
    }

    return this.prisma.$transaction(async (tx) => {
      const cat = await tx.byosCategory.create({
        data: {
          code,
          name: dto.name.trim(),
          description: this.trimOrNull(dto.description),
          displayOrder,
          isMandatory: dto.isMandatory ?? false,
          minSelections: minSel,
          maxSelections: maxSel,
          isActive: dto.isActive ?? true,
        },
        include: { _count: { select: { ingredients: true } } },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'CREATE_BYOS_CATEGORY',
        resourceType: 'ByosCategory',
        resourceId: cat.id,
        diffJson: cat,
      });

      return cat;
    });
  }

  async updateCategory(
    id: string,
    dto: UpdateByosCategoryDto,
    adminUserId: string,
  ) {
    const existing = await this.prisma.byosCategory.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('BYOS category not found.');

    const nextCode =
      dto.code !== undefined ? dto.code.trim().toUpperCase() : existing.code;
    if (nextCode !== existing.code) {
      const dup = await this.prisma.byosCategory.findUnique({
        where: { code: nextCode },
      });
      if (dup && dup.id !== id) {
        throw new ConflictException(`BYOS category code "${nextCode}" already exists.`);
      }
    }

    const minSel = dto.minSelections ?? existing.minSelections;
    const maxSel = dto.maxSelections ?? existing.maxSelections;
    if (maxSel < minSel) {
      throw new BadRequestException(
        'Max selections cannot be less than min selections.',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.byosCategory.update({
        where: { id },
        data: {
          code: nextCode,
          name: dto.name !== undefined ? dto.name.trim() : existing.name,
          description:
            dto.description !== undefined
              ? this.trimOrNull(dto.description)
              : existing.description,
          displayOrder: dto.displayOrder ?? existing.displayOrder,
          isMandatory: dto.isMandatory ?? existing.isMandatory,
          minSelections: minSel,
          maxSelections: maxSel,
          isActive: dto.isActive ?? existing.isActive,
        },
        include: { _count: { select: { ingredients: true } } },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_BYOS_CATEGORY',
        resourceType: 'ByosCategory',
        resourceId: id,
        diffJson: { old: existing, new: updated },
      });

      return updated;
    });
  }

  async updateCategoryStatus(
    id: string,
    isActive: boolean,
    adminUserId: string,
  ) {
    const existing = await this.prisma.byosCategory.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('BYOS category not found.');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.byosCategory.update({
        where: { id },
        data: { isActive },
        include: { _count: { select: { ingredients: true } } },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_BYOS_CATEGORY_STATUS',
        resourceType: 'ByosCategory',
        resourceId: id,
        diffJson: { isActive: existing.isActive, nextIsActive: isActive },
      });

      return updated;
    });
  }

  async reorderCategories(
    items: ReorderByosCategoryItemDto[],
    adminUserId: string,
  ) {
    const ids = items.map((i) => i.id);
    const existing = await this.prisma.byosCategory.findMany({
      where: { id: { in: ids } },
      select: { id: true, displayOrder: true },
    });

    if (existing.length !== new Set(ids).size) {
      throw new BadRequestException(
        'One or more BYOS category IDs are invalid or duplicated.',
      );
    }

    await this.prisma.$transaction(async (tx) => {
      for (const item of items) {
        await tx.byosCategory.update({
          where: { id: item.id },
          data: { displayOrder: item.displayOrder },
        });
      }

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'REORDER_BYOS_CATEGORIES',
        resourceType: 'ByosCategory',
        resourceId: items[0].id,
        diffJson: { old: existing, new: items },
      });
    });

    return this.getAdminCategories();
  }

  // =========================================================================
  // ADMIN BYOS INGREDIENT MANAGEMENT
  // =========================================================================

  async getAdminIngredients(params?: {
    search?: string;
    categoryId?: string;
    isActive?: string;
    isInStock?: string;
  }) {
    const where: Prisma.ByosIngredientWhereInput = {};
    const search = params?.search?.trim();
    if (search) {
      where.name = { contains: search, mode: 'insensitive' };
    }
    if (params?.categoryId) where.byosCategoryId = params.categoryId;
    if (params?.isActive === 'true') where.isActive = true;
    if (params?.isActive === 'false') where.isActive = false;
    if (params?.isInStock === 'true') where.isInStock = true;
    if (params?.isInStock === 'false') where.isInStock = false;

    const list = await this.prisma.byosIngredient.findMany({
      where,
      include: {
        category: true,
        inventoryItem: {
          select: {
            id: true,
            sku: true,
            name: true,
            currentStock: true,
            availableStock: true,
            unitOfMeasure: true,
            isActive: true,
          },
        },
      },
      orderBy: [{ category: { displayOrder: 'asc' } }, { name: 'asc' }],
    });

    return list.map((ing) => ({
      ...ing,
      effectiveInStock: this.isIngredientAvailable(ing),
    }));
  }

  async getInventoryItemsForLinking() {
    return this.prisma.inventoryItem.findMany({
      where: { isActive: true },
      orderBy: { name: 'asc' },
      select: {
        id: true,
        sku: true,
        name: true,
        category: true,
        unitOfMeasure: true,
        availableStock: true,
      },
    });
  }

  async createIngredient(dto: CreateByosIngredientDto, adminUserId: string) {
    const cat = await this.prisma.byosCategory.findUnique({
      where: { id: dto.byosCategoryId },
    });
    if (!cat) {
      throw new BadRequestException('Selected BYOS category does not exist.');
    }

    if (dto.inventoryItemId) {
      const inv = await this.prisma.inventoryItem.findUnique({
        where: { id: dto.inventoryItemId },
      });
      if (!inv) {
        throw new BadRequestException('Linked inventory item does not exist.');
      }
    }

    return this.prisma.$transaction(async (tx) => {
      const created = await tx.byosIngredient.create({
        data: {
          byosCategoryId: dto.byosCategoryId,
          name: dto.name.trim(),
          description: this.trimOrNull(dto.description),
          imageUrl: this.trimOrNull(dto.imageUrl),
          unitOfMeasure: dto.unitOfMeasure?.trim() || 'g',
          standardPortionQty: dto.standardPortionQty,
          portionStep: dto.portionStep ?? 1.0,
          maxPortions: dto.maxPortions ?? 5,
          extraPortionPrice: dto.extraPortionPrice ?? 0.0,
          calories: dto.calories,
          proteinGrams: dto.proteinGrams,
          carbsGrams: dto.carbsGrams,
          fatsGrams: dto.fatsGrams,
          fibreGrams: dto.fibreGrams ?? 0.0,
          isInStock: dto.isInStock ?? true,
          isActive: dto.isActive ?? true,
          inventoryItemId: dto.inventoryItemId ?? null,
        },
        include: { category: true, inventoryItem: true },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'CREATE_BYOS_INGREDIENT',
        resourceType: 'ByosIngredient',
        resourceId: created.id,
        diffJson: {
          name: created.name,
          byosCategoryId: created.byosCategoryId,
          extraPortionPrice: Number(created.extraPortionPrice),
        },
      });

      return {
        ...created,
        effectiveInStock: this.isIngredientAvailable(created),
      };
    });
  }

  async updateIngredient(
    id: string,
    dto: UpdateByosIngredientDto,
    adminUserId: string,
  ) {
    const existing = await this.prisma.byosIngredient.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('BYOS ingredient not found.');

    if (dto.byosCategoryId && dto.byosCategoryId !== existing.byosCategoryId) {
      const cat = await this.prisma.byosCategory.findUnique({
        where: { id: dto.byosCategoryId },
      });
      if (!cat) {
        throw new BadRequestException('Selected BYOS category does not exist.');
      }
    }

    if (dto.inventoryItemId) {
      const inv = await this.prisma.inventoryItem.findUnique({
        where: { id: dto.inventoryItemId },
      });
      if (!inv) {
        throw new BadRequestException('Linked inventory item does not exist.');
      }
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.byosIngredient.update({
        where: { id },
        data: {
          byosCategoryId: dto.byosCategoryId ?? existing.byosCategoryId,
          name: dto.name !== undefined ? dto.name.trim() : existing.name,
          description:
            dto.description !== undefined
              ? this.trimOrNull(dto.description)
              : existing.description,
          imageUrl:
            dto.imageUrl !== undefined
              ? this.trimOrNull(dto.imageUrl)
              : existing.imageUrl,
          unitOfMeasure:
            dto.unitOfMeasure !== undefined
              ? dto.unitOfMeasure.trim()
              : existing.unitOfMeasure,
          standardPortionQty:
            dto.standardPortionQty ?? existing.standardPortionQty,
          portionStep: dto.portionStep ?? existing.portionStep,
          maxPortions: dto.maxPortions ?? existing.maxPortions,
          extraPortionPrice: dto.extraPortionPrice ?? existing.extraPortionPrice,
          calories: dto.calories ?? existing.calories,
          proteinGrams: dto.proteinGrams ?? existing.proteinGrams,
          carbsGrams: dto.carbsGrams ?? existing.carbsGrams,
          fatsGrams: dto.fatsGrams ?? existing.fatsGrams,
          fibreGrams: dto.fibreGrams ?? existing.fibreGrams,
          isInStock: dto.isInStock ?? existing.isInStock,
          isActive: dto.isActive ?? existing.isActive,
          inventoryItemId:
            dto.inventoryItemId !== undefined
              ? dto.inventoryItemId
              : existing.inventoryItemId,
        },
        include: { category: true, inventoryItem: true },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_BYOS_INGREDIENT',
        resourceType: 'ByosIngredient',
        resourceId: id,
        diffJson: {
          oldName: existing.name,
          newName: updated.name,
          oldExtraPrice: Number(existing.extraPortionPrice),
          newExtraPrice: Number(updated.extraPortionPrice),
        },
      });

      return {
        ...updated,
        effectiveInStock: this.isIngredientAvailable(updated),
      };
    });
  }

  async updateIngredientStatus(
    id: string,
    isActive: boolean,
    adminUserId: string,
  ) {
    const existing = await this.prisma.byosIngredient.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('BYOS ingredient not found.');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.byosIngredient.update({
        where: { id },
        data: { isActive },
        include: { category: true, inventoryItem: true },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_BYOS_INGREDIENT_STATUS',
        resourceType: 'ByosIngredient',
        resourceId: id,
        diffJson: { isActive: existing.isActive, nextIsActive: isActive },
      });

      return {
        ...updated,
        effectiveInStock: this.isIngredientAvailable(updated),
      };
    });
  }

  async updateIngredientStock(
    id: string,
    isInStock: boolean,
    adminUserId: string,
  ) {
    const existing = await this.prisma.byosIngredient.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('BYOS ingredient not found.');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.byosIngredient.update({
        where: { id },
        data: { isInStock },
        include: { category: true, inventoryItem: true },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_BYOS_INGREDIENT_STOCK',
        resourceType: 'ByosIngredient',
        resourceId: id,
        diffJson: { isInStock: existing.isInStock, nextIsInStock: isInStock },
      });

      return {
        ...updated,
        effectiveInStock: this.isIngredientAvailable(updated),
      };
    });
  }

  private trimOrNull(raw: string | null | undefined): string | null {
    if (raw === undefined || raw === null) return null;
    const trimmed = raw.trim();
    return trimmed.length === 0 ? null : trimmed;
  }

  private async writeAuditLog(
    tx: Prisma.TransactionClient,
    params: {
      adminUserId: string;
      action: string;
      resourceType: string;
      resourceId: string;
      diffJson?: unknown;
    },
  ) {
    await tx.auditLog.create({
      data: {
        adminUserId: params.adminUserId,
        action: params.action,
        resourceType: params.resourceType,
        resourceId: params.resourceId,
        diffJson: params.diffJson as Prisma.InputJsonValue | undefined,
      },
    });
  }
}
