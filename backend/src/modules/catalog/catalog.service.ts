import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  OnModuleInit,
} from '@nestjs/common';
import { Prisma, ProductType } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  CUSTOMIZATION_ADDONS_KEY,
  CustomizationAddOnRecord,
  DEFAULT_CUSTOMIZATION_ADDONS,
  DEFAULT_MISSING_CATEGORIES,
  DEFAULT_PRODUCT_ENRICHMENTS,
  defaultAssignedAddOnIdsFor,
} from './catalog-defaults';
import {
  CreateCategoryDto,
  CreateProductDto,
  CustomizationAddOnDto,
  PricingTierInputDto,
  ReorderCategoryItemDto,
  UpdateCategoryDto,
  UpdatePricingTierDto,
  UpdateProductDto,
} from './catalog.dto';
import { validateAdminConfigurationGroups } from './product-configuration.util';
import {
  assertUnitsCompatible,
  normalizeUnit,
} from '../inventory/unit-conversion.util';

export interface AdminProductsQuery {
  search?: string;
  categoryId?: string;
  categoryCode?: string;
  productType?: string;
  isActive?: string;
  sortBy?: string;
  sortDir?: string;
  page?: number;
  limit?: number;
}

@Injectable()
export class CatalogService implements OnModuleInit {
  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit() {
    await this.seedInitialCatalogIfNeeded();
  }

  private static readonly CATALOG_BOOTSTRAP_SEED_KEY = 'catalog_bootstrap_seed_v1';

  async seedInitialCatalogIfNeeded() {
    const alreadyBootstrapped = await this.prisma.platformSetting.findUnique({
      where: { key: CatalogService.CATALOG_BOOTSTRAP_SEED_KEY },
    });
    if (alreadyBootstrapped) {
      return;
    }

    const existingProductCount = await this.prisma.product.count();
    if (existingProductCount > 0) {
      await this.prisma.platformSetting.upsert({
        where: { key: CatalogService.CATALOG_BOOTSTRAP_SEED_KEY },
        update: { value: 'true' },
        create: {
          key: CatalogService.CATALOG_BOOTSTRAP_SEED_KEY,
          value: 'true',
          description:
            'Marks one-time initial catalog bootstrap complete so deleted products are never recreated.',
        },
      });
      return;
    }

    // 1. Ensure missing categories exist (idempotent)
    for (const cat of DEFAULT_MISSING_CATEGORIES) {
      await this.prisma.category.upsert({
        where: { code: cat.code },
        update: {},
        create: cat,
      });
    }

    const categories = await this.prisma.category.findMany();
    const catByCode = new Map(categories.map((c) => [c.code.toUpperCase(), c]));

    // 2. Enrich existing products (only if nutrition not yet populated) or create missing ones
    for (const item of DEFAULT_PRODUCT_ENRICHMENTS) {
      const cat = catByCode.get(item.categoryCode.toUpperCase());
      if (!cat) continue;
      const existing = await this.prisma.product.findUnique({
        where: { sku: item.sku },
      });
      if (!existing) {
        await this.prisma.product.create({
          data: {
            categoryId: cat.id,
            sku: item.sku,
            name: item.name,
            description: item.description,
            shortDescription: item.shortDescription ?? null,
            imageUrl: item.imageUrl,
            productType: item.productType,
            measurementType: item.measurementType,
            basePrice: item.basePrice,
            baseQuantity: item.baseQuantity,
            unitOfMeasure: item.unitOfMeasure,
            portionLabel: item.portionLabel,
            tag: item.tag,
            brand: item.brand ?? null,
            naturalCategory: item.naturalCategory ?? null,
            calories: item.calories,
            protein: item.protein,
            carbs: item.carbs,
            fats: item.fats,
            fibre: item.fibre,
            totalWeightGrams: item.totalWeightGrams,
            isVeg: item.isVeg,
            isHighProtein: item.isHighProtein,
            isSpicy: item.isSpicy,
            isFeatured: item.isFeatured,
            isCustomizable: item.isCustomizable,
            metadataJson: item.metadataJson,
            isActive: true,
          },
        });
      } else if (existing.calories === null) {
        await this.prisma.product.update({
          where: { id: existing.id },
          data: {
            description: existing.description || item.description,
            shortDescription: existing.shortDescription ?? item.shortDescription ?? null,
            imageUrl: existing.imageUrl || item.imageUrl,
            portionLabel: existing.portionLabel ?? item.portionLabel,
            tag: existing.tag ?? item.tag,
            brand: existing.brand ?? item.brand ?? null,
            naturalCategory: existing.naturalCategory ?? item.naturalCategory ?? null,
            calories: item.calories,
            protein: item.protein,
            carbs: item.carbs,
            fats: item.fats,
            fibre: item.fibre,
            totalWeightGrams: item.totalWeightGrams,
            isVeg: item.isVeg,
            isHighProtein: item.isHighProtein,
            isSpicy: item.isSpicy,
            isFeatured: item.isFeatured,
            isCustomizable: item.isCustomizable,
            metadataJson: existing.metadataJson ?? item.metadataJson,
          },
        });
      } else {
        // Targeted data corrections + idempotent add-on assignment
        const currentMeta =
          (existing.metadataJson as Record<string, unknown> | null) ?? {};
        const patchData: Prisma.ProductUpdateInput = {};
        let metaChanged = false;
        const nextMeta: Record<string, unknown> = { ...currentMeta };

        // Fix 2: Correct mismatched Beverage image if still pointing to salad_avocado_crunch.png
        if (
          item.sku === 'BEV-HYDRO-GREEN-ELIXIR' &&
          (!existing.imageUrl ||
            existing.imageUrl.includes('salad_avocado_crunch'))
        ) {
          patchData.imageUrl = item.imageUrl;
        }

        // Fix 4: Populate missing ingredient imagePath on MEAL-MEDITERRANEAN-HARVEST
        if (
          item.sku === 'MEAL-MEDITERRANEAN-HARVEST' &&
          Array.isArray(currentMeta.ingredientBreakdown)
        ) {
          const seedIngs =
            ((item.metadataJson as Record<string, unknown>)
              .ingredientBreakdown as Array<Record<string, unknown>>) ?? [];
          const seedImgByName = new Map(
            seedIngs
              .filter((s) => s.imagePath)
              .map((s) => [String(s.name), String(s.imagePath)]),
          );
          const updatedIngs = (
            currentMeta.ingredientBreakdown as Array<Record<string, unknown>>
          ).map((ing) => {
            if (!ing.imagePath && seedImgByName.has(String(ing.name))) {
              metaChanged = true;
              return { ...ing, imagePath: seedImgByName.get(String(ing.name)) };
            }
            return ing;
          });
          if (metaChanged) nextMeta.ingredientBreakdown = updatedIngs;
        }

        // Fix 6: Initialize explicit assignedAddOnIds for customizable products
        if (
          existing.isCustomizable &&
          !Array.isArray(currentMeta.assignedAddOnIds)
        ) {
          const ingList = Array.isArray(nextMeta.ingredientBreakdown)
            ? (nextMeta.ingredientBreakdown as Array<{ name?: string }>)
            : [];
          nextMeta.assignedAddOnIds = defaultAssignedAddOnIdsFor(ingList);
          metaChanged = true;
        }

        if (metaChanged) {
          patchData.metadataJson = nextMeta as Prisma.InputJsonValue;
        }
        if (Object.keys(patchData).length > 0) {
          await this.prisma.product.update({
            where: { id: existing.id },
            data: patchData,
          });
        }
      }
    }

    // 3. Seed customization add-ons if missing
    const addonsSetting = await this.prisma.platformSetting.findUnique({
      where: { key: CUSTOMIZATION_ADDONS_KEY },
    });
    if (!addonsSetting) {
      await this.prisma.platformSetting.create({
        data: {
          key: CUSTOMIZATION_ADDONS_KEY,
          value: JSON.stringify(DEFAULT_CUSTOMIZATION_ADDONS),
          description: 'Customize Your Salad extra toppings, protein, cheese, fruits & dips',
        },
      });
    }

    await this.prisma.platformSetting.upsert({
      where: { key: CatalogService.CATALOG_BOOTSTRAP_SEED_KEY },
      update: { value: 'true' },
      create: {
        key: CatalogService.CATALOG_BOOTSTRAP_SEED_KEY,
        value: 'true',
        description:
          'Marks one-time initial catalog bootstrap complete so deleted products are never recreated.',
      },
    });
  }

  // =========================================================================
  // PUBLIC CUSTOMER CATALOGUE CONTRACTS (BACKWARDS-COMPATIBLE)
  // =========================================================================

  private static readonly CATEGORY_DIVISIONS_KEY = 'CATALOG_CATEGORY_DIVISIONS';
  private static readonly CATEGORY_ICONS_KEY = 'CATALOG_CATEGORY_ICONS';
  private static readonly DEFAULT_NATURAL_CODES = new Set([
    'VINEGAR',
    'SPICES',
    'SAUCE',
    'OIL',
    'DRESSINGS',
    'SPICES_ROOTS',
    'PANTRY',
    'PANTRY_STORE',
    'NATURAL_PRODUCTS',
  ]);

  private async getCategoryDivisionMap(): Promise<Record<string, 'FRESH_FOOD' | 'NATURAL_PRODUCTS'>> {
    const row = await this.prisma.platformSetting.findUnique({
      where: { key: CatalogService.CATEGORY_DIVISIONS_KEY },
      select: { value: true },
    });
    if (!row?.value) {
      return {};
    }
    let raw: unknown;
    try {
      raw = JSON.parse(row.value);
    } catch {
      return {};
    }
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
      return {};
    }
    const out: Record<string, 'FRESH_FOOD' | 'NATURAL_PRODUCTS'> = {};
    for (const [k, v] of Object.entries(raw as Record<string, unknown>)) {
      if (v === 'FRESH_FOOD' || v === 'NATURAL_PRODUCTS') {
        out[k.toUpperCase()] = v;
      }
    }
    return out;
  }

  private resolveCategoryDivision(
    code: string,
    map: Record<string, 'FRESH_FOOD' | 'NATURAL_PRODUCTS'>,
  ): 'FRESH_FOOD' | 'NATURAL_PRODUCTS' {
    const upper = code.trim().toUpperCase();
    if (map[upper]) return map[upper];
    if (CatalogService.DEFAULT_NATURAL_CODES.has(upper)) {
      return 'NATURAL_PRODUCTS';
    }
    return 'FRESH_FOOD';
  }

  private async setCategoryDivision(
    code: string,
    division: 'FRESH_FOOD' | 'NATURAL_PRODUCTS',
    oldCode?: string,
  ) {
    const map = await this.getCategoryDivisionMap();
    if (oldCode && oldCode.toUpperCase() !== code.toUpperCase()) {
      delete map[oldCode.toUpperCase()];
    }
    map[code.toUpperCase()] = division;
    await this.prisma.platformSetting.upsert({
      where: { key: CatalogService.CATEGORY_DIVISIONS_KEY },
      update: { value: JSON.stringify(map) },
      create: {
        key: CatalogService.CATEGORY_DIVISIONS_KEY,
        value: JSON.stringify(map),
        description: 'Maps catalog category codes to FRESH_FOOD (Fresh Menu) or NATURAL_PRODUCTS (Pantry Store).',
      },
    });
  }

  private async getCategoryIconMap(): Promise<Record<string, string>> {
    const row = await this.prisma.platformSetting.findUnique({
      where: { key: CatalogService.CATEGORY_ICONS_KEY },
      select: { value: true },
    });
    if (!row?.value) {
      return {};
    }
    let raw: unknown;
    try {
      raw = JSON.parse(row.value);
    } catch {
      return {};
    }
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
      return {};
    }
    const out: Record<string, string> = {};
    for (const [k, v] of Object.entries(raw as Record<string, unknown>)) {
      if (typeof v === 'string' && v.trim().length > 0) {
        out[k.toUpperCase()] = v.trim();
      }
    }
    return out;
  }

  private resolveCategoryIcon(
    code: string,
    map: Record<string, string>,
  ): string | null {
    return map[code.trim().toUpperCase()] ?? null;
  }

  private async setCategoryIcon(
    code: string,
    iconKey: string | null | undefined,
    oldCode?: string,
  ) {
    const map = await this.getCategoryIconMap();
    if (oldCode && oldCode.toUpperCase() !== code.toUpperCase()) {
      delete map[oldCode.toUpperCase()];
    }
    const trimmed = iconKey?.trim();
    if (trimmed) {
      map[code.toUpperCase()] = trimmed;
    } else {
      delete map[code.toUpperCase()];
    }
    await this.prisma.platformSetting.upsert({
      where: { key: CatalogService.CATEGORY_ICONS_KEY },
      update: { value: JSON.stringify(map) },
      create: {
        key: CatalogService.CATEGORY_ICONS_KEY,
        value: JSON.stringify(map),
        description: 'Maps catalog category codes to Admin UI icon keys.',
      },
    });
  }

  async getCategories() {
    const [categories, divisionMap, iconMap] = await Promise.all([
      this.prisma.category.findMany({
        where: { isActive: true },
        orderBy: { name: 'asc' },
      }),
      this.getCategoryDivisionMap(),
      this.getCategoryIconMap(),
    ]);
    return categories.map((c) => ({
      ...c,
      division: this.resolveCategoryDivision(c.code, divisionMap),
      iconKey: this.resolveCategoryIcon(c.code, iconMap),
      subcategories: [],
    }));
  }

  private filterProductHiddenIngredients<T extends { metadataJson?: unknown }>(
    product: T,
    hiddenNames: Set<string>,
  ): T {
    if (hiddenNames.size === 0 || !product.metadataJson || typeof product.metadataJson !== 'object') {
      return product;
    }
    const meta = product.metadataJson as Record<string, unknown>;
    const nextMeta: Record<string, unknown> = { ...meta };
    let changed = false;

    if (Array.isArray(meta.ingredientBreakdown)) {
      nextMeta.ingredientBreakdown = meta.ingredientBreakdown.filter((row) => {
        if (!row || typeof row !== 'object') return true;
        const n = String((row as Record<string, unknown>).name ?? '').trim().toLowerCase();
        return !n || !hiddenNames.has(n);
      });
      changed = true;
    }
    if (Array.isArray(meta.ingredients)) {
      nextMeta.ingredients = meta.ingredients.filter((item) => {
        const n = String(item ?? '').trim().toLowerCase();
        return !n || !hiddenNames.has(n);
      });
      changed = true;
    }
    if (!changed) return product;
    return { ...product, metadataJson: nextMeta };
  }

  async getProducts(categoryCode?: string) {
    const where: Prisma.ProductWhereInput = { isActive: true };
    if (categoryCode) {
      where.category = { code: categoryCode };
    }

    const products = await this.prisma.product.findMany({
      where,
      include: {
        category: true,
        pricingTiers: { orderBy: { minQty: 'asc' } },
        recipes: {
          where: { isActive: true },
          include: { ingredients: { include: { inventoryItem: true } } },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    const categoryIds = Array.from(
      new Set(products.map((p) => p.categoryId).filter(Boolean)),
    );
    const hiddenByCategory = new Map<string, Set<string>>();
    await Promise.all(
      categoryIds.map(async (catId) => {
        hiddenByCategory.set(
          catId,
          await this.getHiddenIngredientNamesLower(catId),
        );
      }),
    );

    return products.map((p) => {
      const hiddenNames = hiddenByCategory.get(p.categoryId);
      if (!hiddenNames || hiddenNames.size === 0) return p;
      return this.filterProductHiddenIngredients(p, hiddenNames);
    });
  }

  async getSpicesRootsCatalog() {
    return this.prisma.product.findMany({
      where: {
        productType: 'SPICES_ROOTS_PRODUCT',
        isActive: true,
      },
      include: {
        category: true,
        pricingTiers: { orderBy: { minQty: 'asc' } },
        recipes: {
          where: { isActive: true },
          include: { ingredients: { include: { inventoryItem: true } } },
        },
      },
      orderBy: { name: 'asc' },
    });
  }

  async getProductById(id: string) {
    const product = await this.prisma.product.findUnique({
      where: { id },
      include: {
        category: true,
        pricingTiers: { orderBy: { minQty: 'asc' } },
        recipes: {
          where: { isActive: true },
          include: { ingredients: { include: { inventoryItem: true } } },
        },
      },
    });
    if (!product) throw new NotFoundException('Product not found');
    const hiddenNames = await this.getHiddenIngredientNamesLower(
      product.categoryId,
    );
    return this.filterProductHiddenIngredients(product, hiddenNames);
  }

  // =========================================================================
  // ADMIN CATEGORY MANAGEMENT
  // =========================================================================

  async getAdminCategories(params?: { search?: string; isActive?: string; division?: string }) {
    const where: Prisma.CategoryWhereInput = {};
    const search = params?.search?.trim();
    if (search) {
      where.OR = [
        { name: { contains: search, mode: 'insensitive' } },
        { code: { contains: search, mode: 'insensitive' } },
      ];
    }
    if (params?.isActive === 'true') where.isActive = true;
    if (params?.isActive === 'false') where.isActive = false;

    const [categories, divisionMap, iconMap] = await Promise.all([
      this.prisma.category.findMany({
        where,
        include: {
          _count: { select: { products: true } },
        },
        orderBy: { name: 'asc' },
      }),
      this.getCategoryDivisionMap(),
      this.getCategoryIconMap(),
    ]);

    const enriched = categories.map((c) => ({
      ...c,
      division: this.resolveCategoryDivision(c.code, divisionMap),
      iconKey: this.resolveCategoryIcon(c.code, iconMap),
    }));

    if (params?.division === 'FRESH_FOOD' || params?.division === 'NATURAL_PRODUCTS') {
      return enriched.filter((c) => c.division === params.division);
    }
    return enriched;
  }

  async createCategory(dto: CreateCategoryDto, adminUserId: string) {
    const code = this.normalizeCode(dto.code);
    const name = dto.name.trim();
    const existing = await this.prisma.category.findUnique({ where: { code } });
    if (existing) {
      throw new ConflictException(`Category code "${code}" already exists.`);
    }

    let displayOrder = dto.displayOrder;
    if (displayOrder === undefined) {
      const agg = await this.prisma.category.aggregate({
        _max: { displayOrder: true },
      });
      displayOrder = (agg._max.displayOrder ?? 0) + 1;
    }

    const created = await this.prisma.$transaction(async (tx) => {
      const category = await tx.category.create({
        data: {
          code,
          name,
          description: this.trimOrNull(dto.description),
          imageUrl: this.trimOrNull(dto.imageUrl),
          displayOrder,
          isActive: dto.isActive ?? true,
        },
        include: {
          _count: { select: { products: true } },
        },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'CREATE_CATEGORY',
        entityType: 'Category',
        entityId: category.id,
        newValues: {
          code: category.code,
          name: category.name,
          displayOrder: category.displayOrder,
          isActive: category.isActive,
          division: dto.division,
        },
      });

      return category;
    });

    if (dto.division) {
      await this.setCategoryDivision(created.code, dto.division);
    }
    if (dto.iconKey !== undefined) {
      await this.setCategoryIcon(created.code, dto.iconKey);
    }
    const [divisionMap, iconMap] = await Promise.all([
      this.getCategoryDivisionMap(),
      this.getCategoryIconMap(),
    ]);
    return {
      ...created,
      division: dto.division ?? this.resolveCategoryDivision(created.code, divisionMap),
      iconKey: this.resolveCategoryIcon(created.code, iconMap),
    };
  }

  async updateCategory(id: string, dto: UpdateCategoryDto, adminUserId: string) {
    const existing = await this.prisma.category.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Category not found');

    const nextCode = dto.code !== undefined ? this.normalizeCode(dto.code) : existing.code;
    if (nextCode !== existing.code) {
      const dup = await this.prisma.category.findUnique({ where: { code: nextCode } });
      if (dup && dup.id !== id) {
        throw new ConflictException(`Category code "${nextCode}" already exists.`);
      }
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      const row = await tx.category.update({
        where: { id },
        data: {
          code: nextCode,
          name: dto.name !== undefined ? dto.name.trim() : existing.name,
          description:
            dto.description !== undefined
              ? this.trimOrNull(dto.description)
              : existing.description,
          imageUrl:
            dto.imageUrl !== undefined
              ? this.trimOrNull(dto.imageUrl)
              : existing.imageUrl,
          displayOrder:
            dto.displayOrder !== undefined ? dto.displayOrder : existing.displayOrder,
          isActive: dto.isActive !== undefined ? dto.isActive : existing.isActive,
        },
        include: {
          _count: { select: { products: true } },
        },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_CATEGORY',
        entityType: 'Category',
        entityId: id,
        oldValues: {
          code: existing.code,
          name: existing.name,
          displayOrder: existing.displayOrder,
          isActive: existing.isActive,
        },
        newValues: {
          code: row.code,
          name: row.name,
          displayOrder: row.displayOrder,
          isActive: row.isActive,
          division: dto.division,
        },
      });

      return row;
    });

    if (dto.division) {
      await this.setCategoryDivision(updated.code, dto.division, existing.code);
    } else if (nextCode !== existing.code) {
      const map = await this.getCategoryDivisionMap();
      const prevDiv = this.resolveCategoryDivision(existing.code, map);
      await this.setCategoryDivision(updated.code, prevDiv, existing.code);
    }
    if (dto.iconKey !== undefined) {
      await this.setCategoryIcon(updated.code, dto.iconKey, existing.code);
    } else if (nextCode !== existing.code) {
      const iconMap = await this.getCategoryIconMap();
      const prevIcon = this.resolveCategoryIcon(existing.code, iconMap);
      if (prevIcon) {
        await this.setCategoryIcon(updated.code, prevIcon, existing.code);
      }
    }
    const [divisionMap, iconMap] = await Promise.all([
      this.getCategoryDivisionMap(),
      this.getCategoryIconMap(),
    ]);
    return {
      ...updated,
      division: this.resolveCategoryDivision(updated.code, divisionMap),
      iconKey: this.resolveCategoryIcon(updated.code, iconMap),
    };
  }

  async updateCategoryStatus(id: string, isActive: boolean, adminUserId: string) {
    const existing = await this.prisma.category.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Category not found');

    const updated = await this.prisma.$transaction(async (tx) => {
      const row = await tx.category.update({
        where: { id },
        data: { isActive },
        include: {
          _count: { select: { products: true } },
        },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_CATEGORY_STATUS',
        entityType: 'Category',
        entityId: id,
        oldValues: { isActive: existing.isActive },
        newValues: { isActive: row.isActive },
      });

      return row;
    });

    const divisionMap = await this.getCategoryDivisionMap();
    return {
      ...updated,
      division: this.resolveCategoryDivision(updated.code, divisionMap),
    };
  }

  async deleteCategory(
    id: string,
    adminUserId: string,
    cascadeProducts = false,
  ) {
    const existing = await this.prisma.category.findUnique({
      where: { id },
      include: {
        products: {
          select: {
            id: true,
            sku: true,
            name: true,
            _count: { select: { orderItems: true } },
          },
        },
      },
    });
    if (!existing) throw new NotFoundException('Category not found');

    if (existing.code.trim().toUpperCase() === 'SALADS') {
      throw new BadRequestException(
        'The configured Salads category is protected and cannot be deleted.',
      );
    }

    const orderLinkedProducts = existing.products.filter(
      (p) => p._count.orderItems > 0,
    );
    if (orderLinkedProducts.length > 0) {
      throw new BadRequestException(
        `Cannot delete "${existing.name}" because ${orderLinkedProducts.length} product(s) have historical order references. Deactivate the category instead.`,
      );
    }

    if (existing.products.length > 0 && !cascadeProducts) {
      throw new BadRequestException(
        `Cannot delete "${existing.name}" because it has ${existing.products.length} product(s). Pass cascadeProducts=true to delete dummy products with it, or deactivate the category instead.`,
      );
    }

    await this.prisma.$transaction(async (tx) => {
      if (existing.products.length > 0) {
        await tx.product.deleteMany({ where: { categoryId: id } });
      }
      await tx.platformSetting.deleteMany({
        where: { key: this.getCategoryAddOnsKey(id) },
      });
      await tx.category.delete({ where: { id } });
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'DELETE_CATEGORY',
        entityType: 'Category',
        entityId: id,
        oldValues: {
          code: existing.code,
          name: existing.name,
          deletedProductCount: existing.products.length,
          deletedProductSkus: existing.products.map((p) => p.sku),
        },
      });
    });

    const map = await this.getCategoryDivisionMap();
    if (map[existing.code.toUpperCase()]) {
      delete map[existing.code.toUpperCase()];
      await this.prisma.platformSetting.upsert({
        where: { key: CatalogService.CATEGORY_DIVISIONS_KEY },
        update: { value: JSON.stringify(map) },
        create: {
          key: CatalogService.CATEGORY_DIVISIONS_KEY,
          value: JSON.stringify(map),
        },
      });
    }

    return {
      deletedId: id,
      code: existing.code,
      deletedProductCount: existing.products.length,
    };
  }

  async reorderCategories(items: ReorderCategoryItemDto[], adminUserId: string) {
    const ids = items.map((i) => i.id);
    const existing = await this.prisma.category.findMany({
      where: { id: { in: ids } },
      select: { id: true, displayOrder: true },
    });

    if (existing.length !== new Set(ids).size) {
      throw new BadRequestException('One or more category IDs are invalid or duplicated.');
    }

    await this.prisma.$transaction(async (tx) => {
      for (const item of items) {
        await tx.category.update({
          where: { id: item.id },
          data: { displayOrder: item.displayOrder },
        });
      }

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'REORDER_CATEGORIES',
        entityType: 'Category',
        entityId: items[0].id,
        oldValues: existing,
        newValues: items,
      });
    });

    return this.getAdminCategories();
  }

  // =========================================================================
  // ADMIN PRODUCT MANAGEMENT
  // =========================================================================

  async getAdminProducts(query: AdminProductsQuery) {
    const where: Prisma.ProductWhereInput = {};
    const search = query.search?.trim();
    if (search) {
      where.OR = [
        { name: { contains: search, mode: 'insensitive' } },
        { sku: { contains: search, mode: 'insensitive' } },
      ];
    }
    if (query.categoryId) {
      where.categoryId = query.categoryId;
    } else if (query.categoryCode) {
      where.category = { code: query.categoryCode };
    }
    if (query.productType && Object.values(ProductType).includes(query.productType as ProductType)) {
      where.productType = query.productType as ProductType;
    }
    if (query.isActive === 'true') where.isActive = true;
    if (query.isActive === 'false') where.isActive = false;

    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(query.limit) || 25));
    const sortDir: Prisma.SortOrder = query.sortDir === 'asc' ? 'asc' : 'desc';

    const orderBy: Prisma.ProductOrderByWithRelationInput = switchSortOrder(
      query.sortBy,
      sortDir,
    );

    const [items, total] = await Promise.all([
      this.prisma.product.findMany({
        where,
        include: {
          category: true,
          pricingTiers: { orderBy: { minQty: 'asc' } },
          _count: { select: { orderItems: true, recipes: true, savedProducts: true } },
        },
        orderBy,
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.product.count({ where }),
    ]);

    return {
      items,
      total,
      page,
      limit,
      totalPages: Math.max(1, Math.ceil(total / limit)),
    };
  }

  async getAdminProductById(id: string) {
    const product = await this.prisma.product.findUnique({
      where: { id },
      include: {
        category: true,
        pricingTiers: { orderBy: { minQty: 'asc' } },
        _count: { select: { orderItems: true, recipes: true, savedProducts: true } },
      },
    });
    if (!product) throw new NotFoundException('Product not found');
    return product;
  }

  async getAdminProductFormContext(productId?: string, categoryId?: string) {
    const [
      product,
      categories,
      inventoryItems,
    ] = await Promise.all([
      productId ? this.getAdminProductById(productId) : Promise.resolve(null),
      this.getAdminCategories(),
      this.getInventoryItemsForRecipe(),
    ]);
    const defaultSaladCategory = categories.find(
      (c) => c.code.trim().toUpperCase() === 'SALADS',
    );
    const effectiveCategoryId =
      product?.categoryId ??
      (categoryId && categoryId.trim().length > 0
        ? categoryId.trim()
        : defaultSaladCategory?.id ?? null);
    const hasCategory =
      effectiveCategoryId !== null &&
      categories.some((c) => c.id === effectiveCategoryId);

    const [ingredientLibrary, addOns] = await Promise.all([
      this.getIngredientLibrary(false, effectiveCategoryId ?? undefined),
      hasCategory
        ? this.getCategoryAddOnItems(effectiveCategoryId!, true)
        : Promise.resolve([]),
    ]);

    return {
      product,
      categories,
      inventoryItems,
      addOns,
      ingredientLibrary,
    };
  }

  async createProduct(dto: CreateProductDto, adminUserId: string) {
    const sku = this.normalizeCode(dto.sku);
    const name = dto.name.trim();

    const category = await this.prisma.category.findUnique({
      where: { id: dto.categoryId },
    });
    if (!category) {
      throw new BadRequestException('Selected category does not exist.');
    }

    const existingSku = await this.prisma.product.findUnique({ where: { sku } });
    if (existingSku) {
      throw new ConflictException(`Product SKU "${sku}" already exists.`);
    }

    const baseQuantity = dto.baseQuantity ?? 1;
    const minQuantity = dto.minQuantity ?? 1;
    const maxQuantity = dto.maxQuantity ?? 10;
    const quantityStep = dto.quantityStep ?? 1;

    this.validateProductBounds({
      basePrice: dto.basePrice,
      baseQuantity,
      minQuantity,
      maxQuantity,
      quantityStep,
    });

    const tiers = dto.pricingTiers ?? [];
    if (tiers.length > 0) {
      this.validatePricingTiers(tiers);
    }
    validateAdminConfigurationGroups(dto.metadataJson);

    try {
      return await this.prisma.$transaction(async (tx) => {
        const product = await tx.product.create({
          data: {
            category: { connect: { id: dto.categoryId } },
            sku,
            name,
            description: this.trimOrNull(dto.description),
            imageUrl: this.trimOrNull(dto.imageUrl),
            productType: dto.productType,
            measurementType: dto.measurementType,
            basePrice: dto.basePrice,
            baseQuantity,
            unitOfMeasure: dto.unitOfMeasure?.trim() || 'UNIT',
            minQuantity,
            maxQuantity,
            quantityStep,
            calories: dto.calories ?? null,
            protein: dto.protein ?? null,
            carbs: dto.carbs ?? null,
            fats: dto.fats ?? null,
            fibre: dto.fibre ?? null,
            totalWeightGrams: dto.totalWeightGrams ?? null,
            isVeg: dto.isVeg ?? true,
            isHighProtein: dto.isHighProtein ?? false,
            isSpicy: dto.isSpicy ?? false,
            isFeatured: dto.isFeatured ?? false,
            isCustomizable: dto.isCustomizable ?? true,
            tag: this.trimOrNull(dto.tag),
            brand: this.trimOrNull(dto.brand),
            shortDescription: this.trimOrNull(dto.shortDescription),
            portionLabel: this.trimOrNull(dto.portionLabel),
            naturalCategory: this.trimOrNull(dto.naturalCategory),
            metadataJson: dto.metadataJson
              ? (dto.metadataJson as Prisma.InputJsonValue)
              : Prisma.JsonNull,
            isActive: dto.isActive ?? true,
            ...(tiers.length > 0
              ? {
                  pricingTiers: {
                    create: tiers.map((t) => ({
                      minQty: t.minQty,
                      maxQty: t.maxQty ?? null,
                      unitPrice: t.unitPrice,
                    })),
                  },
                }
              : {}),
          },
          include: {
            category: true,
            pricingTiers: { orderBy: { minQty: 'asc' } },
            _count: { select: { orderItems: true, recipes: true, savedProducts: true } },
          },
        });

        await this.writeAuditLog(tx, {
          adminUserId,
          action: 'CREATE_PRODUCT',
          entityType: 'Product',
          entityId: product.id,
          newValues: {
            sku: product.sku,
            name: product.name,
            categoryId: product.categoryId,
            productType: product.productType,
            basePrice: Number(product.basePrice),
            isActive: product.isActive,
          },
        });

        const ingList = dto.metadataJson?.ingredientBreakdown;
        if (Array.isArray(ingList)) {
          await this.syncProductRecipeFromMetadata(
            tx,
            product.id,
            product.name,
            ingList as Array<Record<string, unknown>>,
          );
        }

        return product;
      });
    } catch (error: unknown) {
      if (error instanceof Prisma.PrismaClientKnownRequestError) {
        if (error.code === 'P2002') {
          throw new ConflictException(`Product SKU "${sku}" already exists.`);
        }
        if (error.code === 'P2000') {
          throw new BadRequestException(
            'One of the product text fields (SKU, name, unit, or image URL) exceeds the maximum allowed database length.',
          );
        }
        if (error.code === 'P2003') {
          throw new BadRequestException('Selected category or reference does not exist.');
        }
      }
      throw error;
    }
  }

  async updateProduct(id: string, dto: UpdateProductDto, adminUserId: string) {
    const existing = await this.prisma.product.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Product not found');

    if (dto.categoryId !== undefined && dto.categoryId !== existing.categoryId) {
      const category = await this.prisma.category.findUnique({
        where: { id: dto.categoryId },
      });
      if (!category) {
        throw new BadRequestException('Selected category does not exist.');
      }
    }

    const nextSku = dto.sku !== undefined ? this.normalizeCode(dto.sku) : existing.sku;
    if (nextSku !== existing.sku) {
      const dup = await this.prisma.product.findUnique({ where: { sku: nextSku } });
      if (dup && dup.id !== id) {
        throw new ConflictException(`Product SKU "${nextSku}" already exists.`);
      }
    }

    const basePrice =
      dto.basePrice !== undefined ? dto.basePrice : Number(existing.basePrice);
    const baseQuantity =
      dto.baseQuantity !== undefined ? dto.baseQuantity : Number(existing.baseQuantity);
    const minQuantity =
      dto.minQuantity !== undefined ? dto.minQuantity : Number(existing.minQuantity);
    const maxQuantity =
      dto.maxQuantity !== undefined && dto.maxQuantity !== null
        ? dto.maxQuantity
        : Number(existing.maxQuantity ?? 10);
    const quantityStep =
      dto.quantityStep !== undefined ? dto.quantityStep : Number(existing.quantityStep);

    this.validateProductBounds({
      basePrice,
      baseQuantity,
      minQuantity,
      maxQuantity,
      quantityStep,
    });
    if (dto.metadataJson !== undefined) {
      validateAdminConfigurationGroups(dto.metadataJson);
    }

    if (dto.categoryId && dto.categoryId !== existing.categoryId) {
      const cat = await this.prisma.category.findUnique({
        where: { id: dto.categoryId },
        select: { id: true },
      });
      if (!cat) {
        throw new BadRequestException('Selected category does not exist.');
      }
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.product.update({
        where: { id },
        data: {
          category: { connect: { id: dto.categoryId ?? existing.categoryId } },
          sku: nextSku,
          name: dto.name !== undefined ? dto.name.trim() : existing.name,
          description:
            dto.description !== undefined
              ? this.trimOrNull(dto.description)
              : existing.description,
          imageUrl:
            dto.imageUrl !== undefined
              ? this.trimOrNull(dto.imageUrl)
              : existing.imageUrl,
          productType: dto.productType ?? existing.productType,
          measurementType: dto.measurementType ?? existing.measurementType,
          basePrice,
          baseQuantity,
          unitOfMeasure:
            dto.unitOfMeasure !== undefined
              ? dto.unitOfMeasure.trim()
              : existing.unitOfMeasure,
          minQuantity,
          maxQuantity,
          quantityStep,
          calories:
            dto.calories !== undefined ? dto.calories : existing.calories,
          protein: dto.protein !== undefined ? dto.protein : existing.protein,
          carbs: dto.carbs !== undefined ? dto.carbs : existing.carbs,
          fats: dto.fats !== undefined ? dto.fats : existing.fats,
          fibre: dto.fibre !== undefined ? dto.fibre : existing.fibre,
          totalWeightGrams:
            dto.totalWeightGrams !== undefined
              ? dto.totalWeightGrams
              : existing.totalWeightGrams,
          isVeg: dto.isVeg !== undefined ? dto.isVeg : existing.isVeg,
          isHighProtein:
            dto.isHighProtein !== undefined
              ? dto.isHighProtein
              : existing.isHighProtein,
          isSpicy: dto.isSpicy !== undefined ? dto.isSpicy : existing.isSpicy,
          isFeatured:
            dto.isFeatured !== undefined ? dto.isFeatured : existing.isFeatured,
          isCustomizable:
            dto.isCustomizable !== undefined
              ? dto.isCustomizable
              : existing.isCustomizable,
          tag:
            dto.tag !== undefined ? this.trimOrNull(dto.tag) : existing.tag,
          brand:
            dto.brand !== undefined
              ? this.trimOrNull(dto.brand)
              : existing.brand,
          shortDescription:
            dto.shortDescription !== undefined
              ? this.trimOrNull(dto.shortDescription)
              : existing.shortDescription,
          portionLabel:
            dto.portionLabel !== undefined
              ? this.trimOrNull(dto.portionLabel)
              : existing.portionLabel,
          naturalCategory:
            dto.naturalCategory !== undefined
              ? this.trimOrNull(dto.naturalCategory)
              : existing.naturalCategory,
          metadataJson:
            dto.metadataJson !== undefined
              ? dto.metadataJson
                ? (dto.metadataJson as Prisma.InputJsonValue)
                : Prisma.JsonNull
              : (existing.metadataJson ?? Prisma.JsonNull),
          isActive: dto.isActive !== undefined ? dto.isActive : existing.isActive,
        },
        include: {
          category: true,
          pricingTiers: { orderBy: { minQty: 'asc' } },
          recipes: {
            where: { isActive: true },
            include: { ingredients: { include: { inventoryItem: true } } },
          },
          _count: { select: { orderItems: true, recipes: true, savedProducts: true } },
        },
      });

      // Fix 5: Atomic single-source-of-truth sync from ingredientBreakdown -> ProductRecipe
      const ingList = dto.metadataJson?.ingredientBreakdown;
      if (Array.isArray(ingList)) {
        await this.syncProductRecipeFromMetadata(
          tx,
          id,
          updated.name,
          ingList as Array<Record<string, unknown>>,
        );
      }

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_PRODUCT',
        entityType: 'Product',
        entityId: id,
        oldValues: {
          sku: existing.sku,
          name: existing.name,
          basePrice: Number(existing.basePrice),
          isActive: existing.isActive,
        },
        newValues: {
          sku: updated.sku,
          name: updated.name,
          basePrice: Number(updated.basePrice),
          isActive: updated.isActive,
        },
      });

      return updated;
    });
  }

  async updateProductStatus(id: string, isActive: boolean, adminUserId: string) {
    const existing = await this.prisma.product.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Product not found');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.product.update({
        where: { id },
        data: { isActive },
        include: {
          category: true,
          pricingTiers: { orderBy: { minQty: 'asc' } },
          _count: { select: { orderItems: true, recipes: true, savedProducts: true } },
        },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_PRODUCT_STATUS',
        entityType: 'Product',
        entityId: id,
        oldValues: { isActive: existing.isActive },
        newValues: { isActive: updated.isActive },
      });

      return updated;
    });
  }

  async deleteProduct(id: string, adminUserId: string) {
    const existing = await this.prisma.product.findUnique({
      where: { id },
      include: {
        _count: {
          select: {
            orderItems: true,
            recipes: true,
            pricingTiers: true,
            savedProducts: true,
          },
        },
      },
    });
    if (!existing) throw new NotFoundException('Product not found');

    if (existing._count.orderItems > 0) {
      throw new BadRequestException(
        `Cannot permanently delete "${existing.name}" because it has ${existing._count.orderItems} order item reference(s). Use Hide / Deactivate instead to remove it from customer listings while preserving order and subscription history.`,
      );
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.product.delete({ where: { id } });
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'DELETE_PRODUCT',
        entityType: 'Product',
        entityId: id,
        oldValues: {
          sku: existing.sku,
          name: existing.name,
          categoryId: existing.categoryId,
        },
      });
    });

    return {
      deletedId: id,
      sku: existing.sku,
      name: existing.name,
    };
  }

  // =========================================================================
  // ADMIN PRICING TIER MANAGEMENT (QUANTITY-BASED)
  // =========================================================================

  async getAdminPricingCatalog(search?: string) {
    const where: Prisma.ProductWhereInput = {};
    const q = search?.trim();
    if (q) {
      where.OR = [
        { name: { contains: q, mode: 'insensitive' } },
        { sku: { contains: q, mode: 'insensitive' } },
      ];
    }

    return this.prisma.product.findMany({
      where,
      include: {
        category: true,
        pricingTiers: { orderBy: { minQty: 'asc' } },
      },
      orderBy: [{ isActive: 'desc' }, { name: 'asc' }],
    });
  }

  async getProductPricingTiers(productId: string) {
    const product = await this.prisma.product.findUnique({
      where: { id: productId },
      select: { id: true },
    });
    if (!product) throw new NotFoundException('Product not found');

    return this.prisma.pricingTier.findMany({
      where: { productId },
      orderBy: { minQty: 'asc' },
    });
  }

  async createPricingTier(
    productId: string,
    dto: PricingTierInputDto,
    adminUserId: string,
  ) {
    const product = await this.prisma.product.findUnique({
      where: { id: productId },
      include: { pricingTiers: { orderBy: { minQty: 'asc' } } },
    });
    if (!product) throw new NotFoundException('Product not found');

    const candidate = {
      minQty: dto.minQty,
      maxQty: dto.maxQty ?? null,
      unitPrice: dto.unitPrice,
    };

    const existingAsInputs = product.pricingTiers.map((t) => ({
      minQty: Number(t.minQty),
      maxQty: t.maxQty !== null ? Number(t.maxQty) : null,
      unitPrice: Number(t.unitPrice),
    }));

    this.validatePricingTiers([...existingAsInputs, candidate]);

    return this.prisma.$transaction(async (tx) => {
      const created = await tx.pricingTier.create({
        data: {
          productId,
          minQty: candidate.minQty,
          maxQty: candidate.maxQty,
          unitPrice: candidate.unitPrice,
        },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'CREATE_PRICING_TIER',
        entityType: 'PricingTier',
        entityId: created.id,
        newValues: {
          productId,
          minQty: created.minQty,
          maxQty: created.maxQty,
          unitPrice: Number(created.unitPrice),
        },
      });

      return created;
    });
  }

  async updatePricingTier(
    tierId: string,
    dto: UpdatePricingTierDto,
    adminUserId: string,
  ) {
    const existing = await this.prisma.pricingTier.findUnique({
      where: { id: tierId },
    });
    if (!existing) throw new NotFoundException('Pricing tier not found');

    const siblings = await this.prisma.pricingTier.findMany({
      where: { productId: existing.productId, id: { not: tierId } },
      orderBy: { minQty: 'asc' },
    });

    const nextMinQty =
      dto.minQty !== undefined ? dto.minQty : Number(existing.minQty);
    const nextMaxQty =
      dto.maxQty !== undefined
        ? dto.maxQty
        : existing.maxQty !== null
          ? Number(existing.maxQty)
          : null;
    const nextUnitPrice =
      dto.unitPrice !== undefined ? dto.unitPrice : Number(existing.unitPrice);

    const candidate = {
      minQty: nextMinQty,
      maxQty: nextMaxQty,
      unitPrice: nextUnitPrice,
    };

    const siblingInputs = siblings.map((t) => ({
      minQty: Number(t.minQty),
      maxQty: t.maxQty !== null ? Number(t.maxQty) : null,
      unitPrice: Number(t.unitPrice),
    }));

    this.validatePricingTiers([...siblingInputs, candidate]);

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.pricingTier.update({
        where: { id: tierId },
        data: {
          minQty: candidate.minQty,
          maxQty: candidate.maxQty,
          unitPrice: candidate.unitPrice,
        },
      });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_PRICING_TIER',
        entityType: 'PricingTier',
        entityId: tierId,
        oldValues: {
          minQty: existing.minQty,
          maxQty: existing.maxQty,
          unitPrice: Number(existing.unitPrice),
        },
        newValues: {
          minQty: updated.minQty,
          maxQty: updated.maxQty,
          unitPrice: Number(updated.unitPrice),
        },
      });

      return updated;
    });
  }

  async deletePricingTier(tierId: string, adminUserId: string) {
    const existing = await this.prisma.pricingTier.findUnique({
      where: { id: tierId },
    });
    if (!existing) throw new NotFoundException('Pricing tier not found');

    await this.prisma.$transaction(async (tx) => {
      await tx.pricingTier.delete({ where: { id: tierId } });

      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'DELETE_PRICING_TIER',
        entityType: 'PricingTier',
        entityId: tierId,
        oldValues: {
          productId: existing.productId,
          minQty: existing.minQty,
          maxQty: existing.maxQty,
          unitPrice: Number(existing.unitPrice),
        },
      });
    });

    return { deleted: true, id: tierId };
  }

  // =========================================================================
  // VALIDATION & AUDIT HELPERS
  // =========================================================================

  private normalizeCode(raw: string): string {
    return raw.trim().toUpperCase();
  }

  private trimOrNull(raw: string | null | undefined): string | null {
    if (raw === undefined || raw === null) return null;
    const trimmed = raw.trim();
    return trimmed.length === 0 ? null : trimmed;
  }

  private validateProductBounds(bounds: {
    basePrice: number;
    baseQuantity: number;
    minQuantity: number;
    maxQuantity: number | null;
    quantityStep: number;
  }) {
    if (bounds.basePrice <= 0) {
      throw new BadRequestException('Base price must be greater than 0.');
    }
    if (bounds.baseQuantity <= 0 || bounds.minQuantity <= 0 || bounds.quantityStep <= 0) {
      throw new BadRequestException(
        'Base quantity, minimum quantity, and quantity step must be greater than 0.',
      );
    }
    if (bounds.maxQuantity !== null && bounds.maxQuantity < bounds.minQuantity) {
      throw new BadRequestException(
        'Maximum quantity cannot be less than minimum quantity.',
      );
    }
  }

  private validatePricingTiers(
    tiers: Array<{ minQty: number; maxQty?: number | null; unitPrice: number }>,
  ) {
    for (const tier of tiers) {
      if (tier.minQty < 1) {
        throw new BadRequestException('Tier minimum quantity must be at least 1.');
      }
      if (tier.maxQty !== null && tier.maxQty !== undefined && tier.maxQty < tier.minQty) {
        throw new BadRequestException(
          `Tier maxQty (${tier.maxQty}) cannot be less than minQty (${tier.minQty}).`,
        );
      }
      if (tier.unitPrice <= 0) {
        throw new BadRequestException('Tier unit price must be greater than 0.');
      }
    }

    const sorted = [...tiers].sort((a, b) => a.minQty - b.minQty);
    for (let i = 0; i < sorted.length - 1; i++) {
      const current = sorted[i];
      const next = sorted[i + 1];
      const currentEnd = current.maxQty ?? Number.POSITIVE_INFINITY;
      if (currentEnd >= next.minQty) {
        throw new BadRequestException(
          `Pricing tier ${current.minQty}–${current.maxQty ?? '∞'} overlaps with ${next.minQty}–${next.maxQty ?? '∞'}.`,
        );
      }
    }
  }

  private async writeAuditLog(
    tx: Prisma.TransactionClient,
    params: {
      adminUserId: string;
      action: string;
      entityType: string;
      entityId: string;
      oldValues?: unknown;
      newValues?: unknown;
    },
  ) {
    await tx.auditLog.create({
      data: {
        adminUserId: params.adminUserId,
        action: params.action,
        resourceType: params.entityType,
        resourceId: params.entityId,
        diffJson: {
          ...(params.oldValues !== undefined ? { oldValues: params.oldValues } : {}),
          ...(params.newValues !== undefined ? { newValues: params.newValues } : {}),
        } as Prisma.InputJsonValue,
      },
    });
  }

  private getCategoryAddOnsKey(categoryId: string): string {
    return `category_addons_${categoryId}`;
  }

  private parseAddOnsList(
    rawJson: string | null | undefined,
    fallbackDefaults: boolean,
  ): CustomizationAddOnRecord[] {
    let items: CustomizationAddOnRecord[] = fallbackDefaults
      ? DEFAULT_CUSTOMIZATION_ADDONS.map((a) => ({ ...a }))
      : [];
    if (rawJson) {
      try {
        const parsed = JSON.parse(rawJson);
        if (Array.isArray(parsed) && (parsed.length > 0 || !fallbackDefaults)) {
          items = parsed.map((raw: Record<string, unknown>, idx: number) => ({
            id: String(raw.id ?? `addon-${idx + 1}`),
            name: String(raw.name ?? ''),
            categoryKey: (String(raw.categoryKey ?? 'TOPPINGS') as CustomizationAddOnRecord['categoryKey']),
            websiteSubCategory: String(raw.websiteSubCategory ?? 'FRESH_VEGGIES'),
            grams: Number(raw.grams ?? 30),
            price: Number(raw.price ?? 30),
            imagePath: String(raw.imagePath ?? ''),
            isVeg: raw.isVeg !== false,
            displayOrder: Number(raw.displayOrder ?? idx + 1),
            isActive: raw.isActive !== false,
          }));
        }
      } catch {
        // fallback to defaults / empty
      }
    }
    items.sort((a, b) => a.displayOrder - b.displayOrder);
    return items;
  }

  private normalizeAddOnsList(
    items: CustomizationAddOnDto[],
  ): CustomizationAddOnRecord[] {
    return items.map((item, idx) => ({
      id: item.id?.trim() || `addon-${Date.now()}-${idx + 1}`,
      name: item.name.trim(),
      categoryKey: item.categoryKey.trim().toUpperCase() as CustomizationAddOnRecord['categoryKey'],
      websiteSubCategory:
        item.websiteSubCategory?.trim() || 'FRESH_VEGGIES',
      grams: Math.max(1, Math.round(item.grams)),
      price: Number(item.price),
      imagePath: item.imagePath.trim(),
      isVeg: item.isVeg !== false,
      displayOrder:
        item.displayOrder !== undefined && item.displayOrder > 0
          ? item.displayOrder
          : idx + 1,
      isActive: item.isActive !== false,
    }));
  }

  async getCustomizationAddOns(includeInactive = false): Promise<CustomizationAddOnRecord[]> {
    const row = await this.prisma.platformSetting.findUnique({
      where: { key: CUSTOMIZATION_ADDONS_KEY },
    });
    const items = this.parseAddOnsList(row?.value, true);
    if (includeInactive) return items;
    const hiddenNames = await this.getHiddenIngredientNamesLower();
    return items.filter(
      (i) => i.isActive && !hiddenNames.has(i.name.trim().toLowerCase()),
    );
  }

  async updateCustomizationAddOns(
    items: CustomizationAddOnDto[],
    adminUserId: string,
  ): Promise<CustomizationAddOnRecord[]> {
    const normalized = this.normalizeAddOnsList(items);

    await this.prisma.$transaction(async (tx) => {
      await tx.platformSetting.upsert({
        where: { key: CUSTOMIZATION_ADDONS_KEY },
        update: { value: JSON.stringify(normalized) },
        create: {
          key: CUSTOMIZATION_ADDONS_KEY,
          value: JSON.stringify(normalized),
          description:
            'Customize Your Salad extra toppings, protein, cheese, fruits & dips',
        },
      });
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_CUSTOMIZATION_ADDONS',
        entityType: 'PlatformSetting',
        entityId: CUSTOMIZATION_ADDONS_KEY,
        newValues: { count: normalized.length },
      });
    });

    return this.getCustomizationAddOns(true);
  }

  private async ensureCategoryAddOnsInitialized(
    category: { id: string; code: string; name: string },
  ) {
    const settingKey = this.getCategoryAddOnsKey(category.id);
    const existing = await this.prisma.platformSetting.findUnique({
      where: { key: settingKey },
    });
    if (existing) {
      return existing;
    }

    if (category.code.toUpperCase() !== 'SALADS') {
      return null;
    }

    // One-time idempotent initialization for Salads from product_customization_addons.
    // Never modifies or deletes product_customization_addons, and never runs again once created.
    const sourceRow = await this.prisma.platformSetting.findUnique({
      where: { key: CUSTOMIZATION_ADDONS_KEY },
    });
    const sourceItems = this.parseAddOnsList(sourceRow?.value, true);

    await this.prisma.platformSetting.createMany({
      data: [
        {
          key: settingKey,
          value: JSON.stringify(sourceItems),
          description: `Ingredients & toppings for category ${category.name} (${category.code})`,
        },
      ],
      skipDuplicates: true,
    });

    return this.prisma.platformSetting.findUnique({
      where: { key: settingKey },
    });
  }

  async getCategoryAddOnItems(
    categoryId: string,
    includeInactive = false,
  ): Promise<CustomizationAddOnRecord[]> {
    const category = await this.prisma.category.findUnique({
      where: { id: categoryId },
      select: { id: true, code: true, name: true },
    });
    if (!category) {
      throw new NotFoundException(`Category "${categoryId}" not found.`);
    }
    if (category.code.trim().toUpperCase() !== 'SALADS') {
      const lib = await this.getIngredientLibrary(includeInactive, category.id);
      if (lib.hasLibrary) {
        return lib.items.map((item, idx) => ({
          id: item.id,
          name: item.name,
          categoryKey: item.groupKey as CustomizationAddOnRecord['categoryKey'],
          websiteSubCategory: '',
          isVeg: true,
          grams: typeof item.grams === 'number' ? item.grams : 0,
          price: typeof item.price === 'number' ? item.price : 0,
          imagePath: item.imagePath,
          displayOrder: item.displayOrder ?? idx + 1,
          isActive: item.isVisible !== false,
        }));
      }
    }
    const row = await this.ensureCategoryAddOnsInitialized(category);
    const items = this.parseAddOnsList(row?.value, false);
    if (includeInactive) return items;
    const hiddenNames = await this.getHiddenIngredientNamesLower(category.id);
    return items.filter(
      (i) => i.isActive && !hiddenNames.has(i.name.trim().toLowerCase()),
    );
  }

  async getCategoryAddOns(
    categoryId: string,
    includeInactive = false,
  ): Promise<{
    category: { id: string; code: string; name: string };
    items: CustomizationAddOnRecord[];
  }> {
    const category = await this.prisma.category.findUnique({
      where: { id: categoryId },
      select: { id: true, code: true, name: true },
    });
    if (!category) {
      throw new NotFoundException(`Category "${categoryId}" not found.`);
    }
    const row = await this.ensureCategoryAddOnsInitialized(category);
    const items = this.parseAddOnsList(row?.value, false);
    return {
      category,
      items: includeInactive ? items : items.filter((i) => i.isActive),
    };
  }

  async updateCategoryAddOns(
    categoryId: string,
    items: CustomizationAddOnDto[],
    adminUserId: string,
  ): Promise<{
    category: { id: string; code: string; name: string };
    items: CustomizationAddOnRecord[];
  }> {
    const category = await this.prisma.category.findUnique({
      where: { id: categoryId },
      select: { id: true, code: true, name: true },
    });
    if (!category) {
      throw new NotFoundException(`Category "${categoryId}" not found.`);
    }
    const settingKey = this.getCategoryAddOnsKey(categoryId);
    const normalized = this.normalizeAddOnsList(items);

    await this.prisma.$transaction(async (tx) => {
      await tx.platformSetting.upsert({
        where: { key: settingKey },
        update: { value: JSON.stringify(normalized) },
        create: {
          key: settingKey,
          value: JSON.stringify(normalized),
          description: `Ingredients & toppings for category ${category.name} (${category.code})`,
        },
      });
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_CATEGORY_ADDONS',
        entityType: 'Category',
        entityId: categoryId,
        newValues: {
          categoryCode: category.code,
          categoryName: category.name,
          count: normalized.length,
        },
      });
    });

    return this.getCategoryAddOns(categoryId, true);
  }

  // =========================================================================
  // INDEPENDENT INGREDIENT & TOPPING LIBRARY (SIDEBAR MENU)
  // =========================================================================

  private static readonly INGREDIENT_LIBRARY_KEY = 'ingredient_library_catalog';

  private static readonly DEFAULT_INGREDIENT_GROUPS = [
    { key: 'VEGGIES', label: 'Veggies', displayOrder: 1 },
    { key: 'TOPPINGS', label: 'Toppings', displayOrder: 2 },
    { key: 'PROTEIN', label: 'Protein', displayOrder: 3 },
    { key: 'CHEESE', label: 'Cheese', displayOrder: 4 },
    { key: 'FRUITS_NUTS', label: 'Fruits & Nuts', displayOrder: 5 },
    { key: 'DIPS', label: 'Dips & Dressings', displayOrder: 6 },
  ];

  private resolveVeggieImagePath(name: string, existingUrl?: string | null): string {
    const trimmed = (existingUrl ?? '').trim();
    if (trimmed.length > 0) return trimmed;
    const low = name.toLowerCase();
    if (low.includes('cucumber')) {
      return 'assets/images/ingredients/ingredient_persian_cucumbers.webp';
    }
    return 'assets/images/ingredients/ingredient_baby_spinach.webp';
  }

  private async ensureIngredientLibraryInitialized() {
    const existing = await this.prisma.platformSetting.findUnique({
      where: { key: CatalogService.INGREDIENT_LIBRARY_KEY },
    });
    if (existing?.value) {
      return existing;
    }

    // 1. Read existing 26 add-on items without modifying product_customization_addons
    const addonsRow = await this.prisma.platformSetting.findUnique({
      where: { key: CUSTOMIZATION_ADDONS_KEY },
    });
    const addons = this.parseAddOnsList(addonsRow?.value, true);

    const items: Array<{
      id: string;
      name: string;
      groupKey: string;
      imagePath: string;
      displayOrder: number;
    }> = [];
    const seenNames = new Set<string>();

    // 2. Collect unique existing Veggies from byos_ingredients (BASE_GREENS / VEGGIES)
    const veggieRows = await this.prisma.byosIngredient.findMany({
      where: {
        isActive: true,
        category: { code: { in: ['BASE_GREENS', 'VEGGIES'] } },
      },
      orderBy: { name: 'asc' },
      select: { id: true, name: true, imageUrl: true },
    });

    let orderCounter = 1;
    for (const v of veggieRows) {
      const cleanName = v.name.trim();
      const low = cleanName.toLowerCase();
      if (!cleanName || low.includes('phase2b') || low.includes('temp ')) {
        continue;
      }
      const dedupeKey = `VEGGIES:${low}`;
      if (!seenNames.has(dedupeKey)) {
        seenNames.add(dedupeKey);
        items.push({
          id: `veg-${v.id}`,
          name: cleanName,
          groupKey: 'VEGGIES',
          imagePath: this.resolveVeggieImagePath(cleanName, v.imageUrl),
          displayOrder: orderCounter++,
        });
      }
    }

    // Include Persian Cucumbers if not already present from byos_ingredients
    if (!seenNames.has('VEGGIES:persian cucumbers')) {
      seenNames.add('VEGGIES:persian cucumbers');
      items.push({
        id: 'veg-persian-cucumbers',
        name: 'Persian Cucumbers',
        groupKey: 'VEGGIES',
        imagePath: 'assets/images/ingredients/ingredient_persian_cucumbers.webp',
        displayOrder: orderCounter++,
      });
    }

    // 3. Map existing 26 items into Toppings (8), Protein (4), Cheese (3), Fruits & Nuts (5), Dips & Dressings (6)
    for (const a of addons) {
      const cleanName = a.name.trim();
      const groupKey = a.categoryKey.trim().toUpperCase();
      if (!cleanName) continue;
      const dedupeKey = `${groupKey}:${cleanName.toLowerCase()}`;
      if (!seenNames.has(dedupeKey)) {
        seenNames.add(dedupeKey);
        items.push({
          id: a.id,
          name: cleanName,
          groupKey,
          imagePath: a.imagePath,
          displayOrder: a.displayOrder || orderCounter++,
        });
      }
    }

    const payload = {
      groups: CatalogService.DEFAULT_INGREDIENT_GROUPS,
      items,
    };

    await this.prisma.platformSetting.createMany({
      data: [
        {
          key: CatalogService.INGREDIENT_LIBRARY_KEY,
          value: JSON.stringify(payload),
          description:
            'Independent Ingredients & Toppings library organized by group',
        },
      ],
      skipDuplicates: true,
    });

    return this.prisma.platformSetting.findUnique({
      where: { key: CatalogService.INGREDIENT_LIBRARY_KEY },
    });
  }

  async getHiddenIngredientNamesLower(categoryId?: string): Promise<Set<string>> {
    const lib = await this.getIngredientLibrary(true, categoryId);
    return new Set(
      lib.items
        .filter((i) => i.isVisible === false)
        .map((i) => i.name.trim().toLowerCase())
        .filter((n) => n.length > 0),
    );
  }

  private static categoryLibraryKey(categoryId: string): string {
    return `ingredient_library_cat_${categoryId.trim()}`;
  }

  private async resolveLibraryTarget(categoryId?: string): Promise<{
    settingKey: string;
    isSaladBaseline: boolean;
    category: { id: string; code: string; name: string } | null;
  }> {
    const cleanId = (categoryId ?? '').trim();
    if (!cleanId) {
      return {
        settingKey: CatalogService.INGREDIENT_LIBRARY_KEY,
        isSaladBaseline: true,
        category: null,
      };
    }
    const category = await this.prisma.category.findUnique({
      where: { id: cleanId },
      select: { id: true, code: true, name: true },
    });
    if (!category) {
      throw new NotFoundException(`Category "${cleanId}" not found.`);
    }
    if (category.code.trim().toUpperCase() === 'SALADS') {
      return {
        settingKey: CatalogService.INGREDIENT_LIBRARY_KEY,
        isSaladBaseline: true,
        category,
      };
    }
    return {
      settingKey: CatalogService.categoryLibraryKey(category.id),
      isSaladBaseline: false,
      category,
    };
  }

  async getIngredientLibraryCategories() {
    const [categories, divMap, settings] = await Promise.all([
      this.prisma.category.findMany({
        where: { isActive: true },
        orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
        select: { id: true, code: true, name: true, displayOrder: true },
      }),
      this.getCategoryDivisionMap(),
      this.prisma.platformSetting.findMany({
        where: {
          OR: [
            { key: CatalogService.INGREDIENT_LIBRARY_KEY },
            { key: { startsWith: 'ingredient_library_cat_' } },
          ],
        },
        select: { key: true, value: true },
      }),
    ]);

    const settingByKey = new Map(settings.map((s) => [s.key, s.value]));
    const freshCategories = categories.filter(
      (c) => this.resolveCategoryDivision(c.code, divMap) === 'FRESH_FOOD',
    );

    return freshCategories.map((c) => {
      const isSaladBaseline = c.code.trim().toUpperCase() === 'SALADS';
      const key = isSaladBaseline
        ? CatalogService.INGREDIENT_LIBRARY_KEY
        : CatalogService.categoryLibraryKey(c.id);
      const raw = settingByKey.get(key);
      let groupCount = 0;
      let itemCount = 0;
      const hasLibrary = Boolean(raw && raw.trim().length > 0) || isSaladBaseline;
      if (raw) {
        try {
          const parsed = JSON.parse(raw) as {
            groups?: unknown[];
            items?: unknown[];
          };
          groupCount = Array.isArray(parsed.groups) ? parsed.groups.length : 0;
          itemCount = Array.isArray(parsed.items) ? parsed.items.length : 0;
        } catch {
          // ignore malformed JSON
        }
      }
      return {
        id: c.id,
        code: c.code,
        name: c.name,
        isSaladBaseline,
        hasLibrary,
        groupCount,
        itemCount,
      };
    });
  }

  async getIngredientLibrary(includeHidden = true, categoryId?: string) {
    const target = await this.resolveLibraryTarget(categoryId);
    const row = target.isSaladBaseline
      ? await this.ensureIngredientLibraryInitialized()
      : await this.prisma.platformSetting.findUnique({
          where: { key: target.settingKey },
        });
    const emptyLibrary = {
      categoryId: target.category?.id ?? null,
      isSaladBaseline: target.isSaladBaseline,
      hasLibrary: false,
      groups: [] as Array<{ key: string; label: string; displayOrder?: number }>,
      items: [] as Array<{
        id: string;
        name: string;
        groupKey: string;
        imagePath: string;
        displayOrder?: number;
        isVisible: boolean;
        price?: number;
        grams?: number;
        inventoryItemId?: string;
        unitOfMeasure?: string;
      }>,
    };
    if (!row?.value) {
      return target.isSaladBaseline
        ? {
            ...emptyLibrary,
            hasLibrary: true,
            groups: CatalogService.DEFAULT_INGREDIENT_GROUPS,
          }
        : emptyLibrary;
    }
    try {
      const parsed = JSON.parse(row.value) as {
        groups?: Array<{ key: string; label: string; displayOrder?: number }>;
        items?: Array<{
          id: string;
          name: string;
          groupKey: string;
          imagePath: string;
          displayOrder?: number;
          isVisible?: boolean;
          price?: number;
          grams?: number;
          inventoryItemId?: string;
          unitOfMeasure?: string;
        }>;
      };
      const groups =
        Array.isArray(parsed.groups) && parsed.groups.length > 0
          ? [...parsed.groups].sort(
              (a, b) => (a.displayOrder ?? 999) - (b.displayOrder ?? 999),
            )
          : target.isSaladBaseline
            ? CatalogService.DEFAULT_INGREDIENT_GROUPS
            : [];
      let items = Array.isArray(parsed.items)
        ? parsed.items
            .map((i) => ({
              ...i,
              isVisible: i.isVisible !== false,
            }))
            .sort(
              (a, b) => (a.displayOrder ?? 999) - (b.displayOrder ?? 999),
            )
        : [];
      if (!includeHidden) {
        items = items.filter((i) => i.isVisible !== false);
      }
      const enrichedItems = await this.enrichIngredientLibraryItems(items);
      return {
        categoryId: target.category?.id ?? null,
        isSaladBaseline: target.isSaladBaseline,
        hasLibrary: true,
        groups,
        items: enrichedItems,
      };
    } catch {
      return emptyLibrary;
    }
  }

  private async validateIngredientInventoryLink(
    inventoryItemId?: string | null,
    unitOfMeasure?: string,
  ): Promise<{ inventoryItemId?: string; unitOfMeasure?: string }> {
    const cleanInvId =
      typeof inventoryItemId === 'string' ? inventoryItemId.trim() : '';
    const cleanUnit =
      typeof unitOfMeasure === 'string' && unitOfMeasure.trim()
        ? normalizeUnit(unitOfMeasure)
        : undefined;

    if (!cleanInvId) {
      return { unitOfMeasure: cleanUnit };
    }

    const invItem = await this.prisma.inventoryItem.findUnique({
      where: { id: cleanInvId },
    });
    if (!invItem) {
      throw new NotFoundException(
        `Linked inventory item "${cleanInvId}" does not exist.`,
      );
    }
    if (cleanUnit) {
      assertUnitsCompatible(
        cleanUnit,
        invItem.unitOfMeasure,
        `Ingredient link to "${invItem.name}"`,
      );
    }
    return {
      inventoryItemId: invItem.id,
      unitOfMeasure: cleanUnit ?? normalizeUnit(invItem.unitOfMeasure),
    };
  }

  private async enrichIngredientLibraryItems<
    T extends {
      id: string;
      name: string;
      groupKey: string;
      imagePath: string;
      displayOrder?: number;
      isVisible: boolean;
      price?: number;
      grams?: number;
      inventoryItemId?: string;
      unitOfMeasure?: string;
    },
  >(items: T[]) {
    if (items.length === 0) return items;

    const invIds = Array.from(
      new Set(
        items
          .map((i) => i.inventoryItemId?.trim())
          .filter((id): id is string => Boolean(id)),
      ),
    );

    const [invItems, allAddOns, byosIngredients] = await Promise.all([
      invIds.length > 0
        ? this.prisma.inventoryItem.findMany({
            where: { id: { in: invIds } },
            select: {
              id: true,
              sku: true,
              name: true,
              division: true,
              unitOfMeasure: true,
              availableStock: true,
            },
          })
        : Promise.resolve([]),
      this.getCustomizationAddOns(true),
      this.prisma.byosIngredient.findMany({
        select: {
          name: true,
          extraPortionPrice: true,
          standardPortionQty: true,
          inventoryItemId: true,
          unitOfMeasure: true,
        },
      }),
    ]);

    const invById = new Map(invItems.map((inv) => [inv.id, inv]));
    const addonById = new Map(allAddOns.map((a) => [a.id, a]));
    const addonByName = new Map(
      allAddOns.map((a) => [a.name.trim().toLowerCase(), a]),
    );
    const byosByName = new Map(
      byosIngredients.map((b) => [b.name.trim().toLowerCase(), b]),
    );

    return items.map((item) => {
      const key = item.name.trim().toLowerCase();
      const addon = addonById.get(item.id) ?? addonByName.get(key);
      const byos = byosByName.get(key);
      const itemPrice =
        typeof item.price === 'number' && item.price > 0 ? item.price : null;
      const itemGrams =
        typeof item.grams === 'number' && item.grams > 0 ? item.grams : null;
      const price =
        itemPrice ??
        addon?.price ??
        (byos ? Number(byos.extraPortionPrice) : 0);
      const grams =
        itemGrams ??
        addon?.grams ??
        (byos ? Math.round(Number(byos.standardPortionQty)) : 0);
      const linkedInvId =
        item.inventoryItemId?.trim() || byos?.inventoryItemId || undefined;
      const linkedInv = linkedInvId ? invById.get(linkedInvId) : undefined;
      return {
        ...item,
        price: Number.isFinite(price) ? price : 0,
        grams: Number.isFinite(grams) ? grams : 0,
        ...(linkedInvId ? { inventoryItemId: linkedInvId } : {}),
        ...(item.unitOfMeasure || linkedInv?.unitOfMeasure || byos?.unitOfMeasure
          ? {
              unitOfMeasure:
                item.unitOfMeasure ??
                linkedInv?.unitOfMeasure ??
                byos?.unitOfMeasure,
            }
          : {}),
        ...(linkedInv ? { inventoryItem: linkedInv } : {}),
      };
    });
  }

  async duplicateIngredientLibrary(
    input: { sourceCategoryId?: string; targetCategoryId: string },
    adminUserId: string,
  ) {
    const targetCategoryId = (input.targetCategoryId ?? '').trim();
    if (!targetCategoryId) {
      throw new BadRequestException('Target category is required.');
    }
    const target = await this.resolveLibraryTarget(targetCategoryId);
    if (target.isSaladBaseline) {
      throw new BadRequestException(
        'The Salads baseline library cannot be overwritten by duplication.',
      );
    }

    const [source, allAddOns, byosIngredients] = await Promise.all([
      this.getIngredientLibrary(true, input.sourceCategoryId),
      this.getCustomizationAddOns(true),
      this.prisma.byosIngredient.findMany({
        select: {
          name: true,
          extraPortionPrice: true,
          standardPortionQty: true,
        },
      }),
    ]);

    if (!source.hasLibrary || source.groups.length === 0) {
      throw new BadRequestException('Source ingredient library is empty.');
    }

    const addonById = new Map(allAddOns.map((a) => [a.id, a]));
    const addonByName = new Map(
      allAddOns.map((a) => [a.name.trim().toLowerCase(), a]),
    );
    const byosByName = new Map(
      byosIngredients.map((b) => [b.name.trim().toLowerCase(), b]),
    );

    const copiedGroups = source.groups.map((g, idx) => ({
      key: g.key,
      label: g.label,
      displayOrder: g.displayOrder ?? idx + 1,
    }));

    const stamp = Date.now();
    const copiedItems = source.items.map((item, idx) => {
      const nameKey = item.name.trim().toLowerCase();
      const addon = addonById.get(item.id) ?? addonByName.get(nameKey);
      const byos = byosByName.get(nameKey);
      const price =
        typeof item.price === 'number'
          ? item.price
          : addon?.price ?? (byos ? Number(byos.extraPortionPrice) : 0);
      const grams =
        typeof item.grams === 'number'
          ? item.grams
          : addon?.grams ??
            (byos ? Math.round(Number(byos.standardPortionQty)) : 0);
      return {
        id: `ing-${stamp}-${idx}-${Math.random().toString(36).slice(2, 6)}`,
        name: item.name,
        groupKey: item.groupKey,
        imagePath: item.imagePath,
        displayOrder: item.displayOrder ?? idx + 1,
        isVisible: item.isVisible !== false,
        price: Number.isFinite(price) ? price : 0,
        grams: Number.isFinite(grams) ? grams : 0,
      };
    });

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        { groups: copiedGroups, items: copiedItems },
        target.settingKey,
        target.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'DUPLICATE_INGREDIENT_LIBRARY',
        entityType: 'PlatformSetting',
        entityId: target.settingKey,
        newValues: {
          sourceCategoryId: input.sourceCategoryId ?? 'SALADS',
          targetCategoryId,
          groupCount: copiedGroups.length,
          itemCount: copiedItems.length,
        },
      });
    });

    return this.getIngredientLibrary(true, targetCategoryId);
  }

  async addIngredientLibraryGroup(
    label: string,
    adminUserId: string,
    categoryId?: string,
  ) {
    const cleanLabel = label.trim();
    if (!cleanLabel) {
      throw new BadRequestException('Group name is required.');
    }
    const target = await this.resolveLibraryTarget(categoryId);
    const current = await this.getIngredientLibrary(true, categoryId);
    const baseKey =
      cleanLabel
        .toUpperCase()
        .replace(/[^A-Z0-9]+/g, '_')
        .replace(/^_+|_+$/g, '')
        .slice(0, 32) || 'GROUP';

    let key = baseKey;
    let suffix = 2;
    const existingKeys = new Set(current.groups.map((g) => g.key.toUpperCase()));
    while (existingKeys.has(key)) {
      key = `${baseKey}_${suffix++}`;
    }

    if (
      current.groups.some(
        (g) => g.label.trim().toLowerCase() === cleanLabel.toLowerCase(),
      )
    ) {
      throw new ConflictException(`Group "${cleanLabel}" already exists.`);
    }

    const updated = {
      groups: [
        ...current.groups,
        {
          key,
          label: cleanLabel,
          displayOrder: current.groups.length + 1,
        },
      ],
      items: current.items,
    };

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        updated,
        target.settingKey,
        target.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'ADD_INGREDIENT_LIBRARY_GROUP',
        entityType: 'PlatformSetting',
        entityId: target.settingKey,
        newValues: { key, label: cleanLabel, categoryId: categoryId ?? null },
      });
    });

    return this.getIngredientLibrary(true, categoryId);
  }

  async renameIngredientLibraryGroup(
    groupKey: string,
    label: string,
    adminUserId: string,
    categoryId?: string,
  ) {
    const cleanKey = groupKey.trim().toUpperCase();
    const cleanLabel = label.trim();
    if (!cleanKey) {
      throw new BadRequestException('Group key is required.');
    }
    if (!cleanLabel) {
      throw new BadRequestException('Group name is required.');
    }
    const targetLib = await this.resolveLibraryTarget(categoryId);
    const current = await this.getIngredientLibrary(true, categoryId);
    const groupIdx = current.groups.findIndex(
      (g) => g.key.toUpperCase() === cleanKey,
    );
    if (groupIdx === -1) {
      throw new NotFoundException(`Ingredient group "${cleanKey}" not found.`);
    }
    if (
      current.groups.some(
        (g, idx) =>
          idx !== groupIdx &&
          g.label.trim().toLowerCase() === cleanLabel.toLowerCase(),
      )
    ) {
      throw new ConflictException(`Group "${cleanLabel}" already exists.`);
    }

    const oldLabel = current.groups[groupIdx].label;
    const nextGroups = current.groups.map((g, idx) =>
      idx === groupIdx ? { ...g, label: cleanLabel } : g,
    );

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        { groups: nextGroups, items: current.items },
        targetLib.settingKey,
        targetLib.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'RENAME_INGREDIENT_LIBRARY_GROUP',
        entityType: 'PlatformSetting',
        entityId: targetLib.settingKey,
        oldValues: { key: cleanKey, label: oldLabel },
        newValues: { key: cleanKey, label: cleanLabel },
      });
    });

    return this.getIngredientLibrary(true, categoryId);
  }

  async deleteIngredientLibraryGroup(
    groupKey: string,
    adminUserId: string,
    categoryId?: string,
  ) {
    const cleanKey = groupKey.trim().toUpperCase();
    if (!cleanKey) {
      throw new BadRequestException('Group key is required.');
    }
    const targetLib = await this.resolveLibraryTarget(categoryId);
    const current = await this.getIngredientLibrary(true, categoryId);
    const target = current.groups.find((g) => g.key.toUpperCase() === cleanKey);
    if (!target) {
      throw new NotFoundException(`Ingredient group "${cleanKey}" not found.`);
    }
    if (current.groups.length <= 1) {
      throw new BadRequestException(
        'Cannot delete the last remaining ingredient group.',
      );
    }

    const nextGroups = current.groups
      .filter((g) => g.key.toUpperCase() !== cleanKey)
      .map((g, idx) => ({ ...g, displayOrder: idx + 1 }));
    const nextItems = current.items.filter(
      (i) => i.groupKey.toUpperCase() !== cleanKey,
    );

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        { groups: nextGroups, items: nextItems },
        targetLib.settingKey,
        targetLib.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'DELETE_INGREDIENT_LIBRARY_GROUP',
        entityType: 'PlatformSetting',
        entityId: targetLib.settingKey,
        oldValues: {
          key: target.key,
          label: target.label,
          removedItemCount: current.items.length - nextItems.length,
        },
      });
    });

    return this.getIngredientLibrary(true, categoryId);
  }

  private async saveIngredientLibrary(
    tx: Prisma.TransactionClient,
    payload: {
      groups: Array<{ key: string; label: string; displayOrder?: number }>;
      items: Array<{
        id: string;
        name: string;
        groupKey: string;
        imagePath: string;
        displayOrder?: number;
        isVisible?: boolean;
        price?: number;
        grams?: number;
      }>;
    },
    settingKey = CatalogService.INGREDIENT_LIBRARY_KEY,
    categoryName?: string,
  ) {
    await tx.platformSetting.upsert({
      where: { key: settingKey },
      update: { value: JSON.stringify(payload) },
      create: {
        key: settingKey,
        value: JSON.stringify(payload),
        description: categoryName
          ? `Ingredients & Toppings library for category ${categoryName}`
          : 'Independent Ingredients & Toppings library organized by group',
      },
    });
  }

  async addIngredientLibraryItem(
    input: {
      name?: string;
      groupKey?: string;
      imagePath?: string;
      isVisible?: boolean;
      price?: number;
      grams?: number;
      categoryId?: string;
      inventoryItemId?: string;
      unitOfMeasure?: string;
    },
    adminUserId: string,
  ) {
    const cleanName = (input.name ?? '').trim();
    if (!cleanName) {
      throw new BadRequestException('Ingredient name is required.');
    }
    const cleanGroupKey = (input.groupKey ?? '').trim().toUpperCase();
    if (!cleanGroupKey) {
      throw new BadRequestException('Ingredient group is required.');
    }

    const targetLib = await this.resolveLibraryTarget(input.categoryId);
    const current = await this.getIngredientLibrary(true, input.categoryId);
    if (!current.groups.some((g) => g.key.toUpperCase() === cleanGroupKey)) {
      throw new BadRequestException(
        `Ingredient group "${cleanGroupKey}" does not exist.`,
      );
    }

    const linkInfo = await this.validateIngredientInventoryLink(
      input.inventoryItemId,
      input.unitOfMeasure,
    );

    const newItem = {
      id: `ing-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
      name: cleanName,
      groupKey: cleanGroupKey,
      imagePath: (input.imagePath ?? '').trim(),
      displayOrder: current.items.length + 1,
      isVisible: input.isVisible !== false,
      ...(typeof input.price === 'number' ? { price: input.price } : {}),
      ...(typeof input.grams === 'number' ? { grams: input.grams } : {}),
      ...(linkInfo.inventoryItemId
        ? { inventoryItemId: linkInfo.inventoryItemId }
        : {}),
      ...(linkInfo.unitOfMeasure
        ? { unitOfMeasure: linkInfo.unitOfMeasure }
        : {}),
    };

    const updated = {
      groups: current.groups,
      items: [...current.items, newItem],
    };

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        updated,
        targetLib.settingKey,
        targetLib.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'ADD_INGREDIENT_LIBRARY_ITEM',
        entityType: 'PlatformSetting',
        entityId: newItem.id,
        newValues: newItem,
      });
    });

    return this.getIngredientLibrary(true, input.categoryId);
  }

  async updateIngredientLibraryItem(
    itemId: string,
    input: {
      name?: string;
      imagePath?: string;
      groupKey?: string;
      isVisible?: boolean;
      price?: number;
      grams?: number;
      categoryId?: string;
      inventoryItemId?: string | null;
      unitOfMeasure?: string;
    },
    adminUserId: string,
  ) {
    const targetLib = await this.resolveLibraryTarget(input.categoryId);
    const current = await this.getIngredientLibrary(true, input.categoryId);
    const idx = current.items.findIndex((i) => i.id === itemId);
    if (idx === -1) {
      throw new NotFoundException(`Ingredient "${itemId}" not found.`);
    }

    const existing = current.items[idx];
    const nextName =
      input.name !== undefined ? input.name.trim() : existing.name;
    if (!nextName) {
      throw new BadRequestException('Ingredient name is required.');
    }

    const nextGroupKey =
      input.groupKey !== undefined
        ? input.groupKey.trim().toUpperCase()
        : existing.groupKey;
    if (!current.groups.some((g) => g.key.toUpperCase() === nextGroupKey)) {
      throw new BadRequestException(
        `Ingredient group "${nextGroupKey}" does not exist.`,
      );
    }

    const nextInventoryItemId =
      input.inventoryItemId === null
        ? undefined
        : input.inventoryItemId !== undefined
          ? input.inventoryItemId
          : existing.inventoryItemId;
    const linkInfo = await this.validateIngredientInventoryLink(
      nextInventoryItemId,
      input.unitOfMeasure ?? existing.unitOfMeasure,
    );

    const nextItem = {
      ...existing,
      name: nextName,
      groupKey: nextGroupKey,
      imagePath:
        input.imagePath !== undefined
          ? input.imagePath.trim()
          : existing.imagePath,
      isVisible:
        input.isVisible !== undefined
          ? input.isVisible
          : existing.isVisible !== false,
      ...(typeof input.price === 'number'
        ? { price: input.price }
        : typeof existing.price === 'number'
          ? { price: existing.price }
          : {}),
      ...(typeof input.grams === 'number'
        ? { grams: input.grams }
        : typeof existing.grams === 'number'
          ? { grams: existing.grams }
          : {}),
      ...(linkInfo.inventoryItemId
        ? { inventoryItemId: linkInfo.inventoryItemId }
        : { inventoryItemId: undefined }),
      ...(linkInfo.unitOfMeasure
        ? { unitOfMeasure: linkInfo.unitOfMeasure }
        : {}),
    };

    const nextItems = [...current.items];
    nextItems[idx] = nextItem;

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        {
          groups: current.groups,
          items: nextItems,
        },
        targetLib.settingKey,
        targetLib.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'UPDATE_INGREDIENT_LIBRARY_ITEM',
        entityType: 'PlatformSetting',
        entityId: itemId,
        newValues: nextItem,
      });
    });

    return this.getIngredientLibrary(true, input.categoryId);
  }

  async deleteIngredientLibraryItem(
    itemId: string,
    adminUserId: string,
    categoryId?: string,
  ) {
    const targetLib = await this.resolveLibraryTarget(categoryId);
    const current = await this.getIngredientLibrary(true, categoryId);
    const target = current.items.find((i) => i.id === itemId);
    if (!target) {
      throw new NotFoundException(`Ingredient "${itemId}" not found.`);
    }

    const nextItems = current.items.filter((i) => i.id !== itemId);

    await this.prisma.$transaction(async (tx) => {
      await this.saveIngredientLibrary(
        tx,
        {
          groups: current.groups,
          items: nextItems,
        },
        targetLib.settingKey,
        targetLib.category?.name,
      );
      await this.writeAuditLog(tx, {
        adminUserId,
        action: 'DELETE_INGREDIENT_LIBRARY_ITEM',
        entityType: 'PlatformSetting',
        entityId: itemId,
        newValues: { deletedName: target.name, groupKey: target.groupKey },
      });
    });

    return this.getIngredientLibrary(true, categoryId);
  }

  async getInventoryItemsForRecipe() {
    return this.prisma.inventoryItem.findMany({
      where: { isActive: true },
      select: {
        id: true,
        sku: true,
        name: true,
        category: true,
        unitOfMeasure: true,
      },
      orderBy: { name: 'asc' },
    });
  }

  private async syncProductRecipeFromMetadata(
    tx: Prisma.TransactionClient,
    productId: string,
    productName: string,
    ingredientList: Array<Record<string, unknown>>,
  ) {
    const linkedRows = ingredientList.filter(
      (r) =>
        typeof r.inventoryItemId === 'string' &&
        r.inventoryItemId.trim().length > 0 &&
        Number(r.grams ?? 0) > 0,
    );
    if (linkedRows.length === 0) return;

    const existingActive = await tx.productRecipe.findFirst({
      where: { productId, isActive: true },
      include: { ingredients: { include: { inventoryItem: true } } },
      orderBy: { version: 'desc' },
    });

    // Preserve packaging items (e.g. bowls/lids) from existing active recipe
    const preservedPackaging = (existingActive?.ingredients ?? [])
      .filter((i) => i.inventoryItem.category === 'PACKAGING')
      .map((i) => ({
        inventoryItemId: i.inventoryItemId,
        quantityPerPortion: Number(i.quantityPerPortion),
        unitOfMeasure: i.unitOfMeasure,
      }));

    // Validate inventory items and unit compatibility before replacing active recipe
    const linkedInvIds = Array.from(
      new Set(linkedRows.map((r) => String(r.inventoryItemId).trim())),
    );
    const invItems = await tx.inventoryItem.findMany({
      where: { id: { in: linkedInvIds } },
    });
    const invItemMap = new Map(invItems.map((it) => [it.id, it]));

    // Deduplicate by inventoryItemId (last wins if same item referenced)
    const byInvId = new Map<
      string,
      { inventoryItemId: string; quantityPerPortion: number; unitOfMeasure: string }
    >();
    for (const pkg of preservedPackaging) {
      byInvId.set(pkg.inventoryItemId, pkg);
    }
    for (const row of linkedRows) {
      const invId = String(row.inventoryItemId).trim();
      const invItem = invItemMap.get(invId);
      if (!invItem) {
        throw new NotFoundException(
          `Recipe references non-existent inventory item "${invId}".`,
        );
      }
      const rawUnit = String(row.unit ?? invItem.unitOfMeasure ?? 'g').trim() || 'g';
      assertUnitsCompatible(
        rawUnit,
        invItem.unitOfMeasure,
        `Recipe ingredient "${invItem.name}"`,
      );
      byInvId.set(invId, {
        inventoryItemId: invId,
        quantityPerPortion: Number(row.grams ?? 0),
        unitOfMeasure: normalizeUnit(rawUnit),
      });
    }

    if (existingActive) {
      await tx.productRecipe.update({
        where: { id: existingActive.id },
        data: { isActive: false },
      });
    }

    const nextVersion = existingActive ? existingActive.version + 1 : 1;
    await tx.productRecipe.create({
      data: {
        productId,
        version: nextVersion,
        isActive: true,
        notes: `Synced recipe v${nextVersion} for ${productName}`,
        ingredients: {
          create: Array.from(byInvId.values()),
        },
      },
    });
  }
}

function switchSortOrder(
  sortBy: string | undefined,
  sortDir: Prisma.SortOrder,
): Prisma.ProductOrderByWithRelationInput {
  switch (sortBy) {
    case 'name':
      return { name: sortDir };
    case 'sku':
      return { sku: sortDir };
    case 'basePrice':
      return { basePrice: sortDir };
    case 'updatedAt':
      return { updatedAt: sortDir };
    default:
      return { createdAt: sortDir };
  }
}
