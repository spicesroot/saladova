import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, ProductType } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateCategoryDto,
  CreateProductDto,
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
export class CatalogService {
  constructor(private readonly prisma: PrismaService) {}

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

    return products;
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
    return product;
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

  async getAdminProductFormContext(productId?: string, _categoryId?: string) {
    const [
      product,
      categories,
      inventoryItems,
    ] = await Promise.all([
      productId ? this.getAdminProductById(productId) : Promise.resolve(null),
      this.getAdminCategories(),
      this.getInventoryItemsForRecipe(),
    ]);

    return {
      product,
      categories,
      inventoryItems,
      addOns: [],
      ingredientLibrary: [],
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
