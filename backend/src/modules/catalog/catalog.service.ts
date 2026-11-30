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

  async seedInitialCatalogIfNeeded() {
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
  }

  // =========================================================================
  // PUBLIC CUSTOMER CATALOGUE CONTRACTS (BACKWARDS-COMPATIBLE)
  // =========================================================================

  async getCategories() {
    const categories = await this.prisma.category.findMany({
      where: { isActive: true },
      orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
    });
    return categories.map((c) => ({
      ...c,
      subcategories: [],
    }));
  }

  async getProducts(categoryCode?: string) {
    const where: Prisma.ProductWhereInput = { isActive: true };
    if (categoryCode) {
      where.category = { code: categoryCode };
    }

    return this.prisma.product.findMany({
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

  async getAdminCategories(params?: { search?: string; isActive?: string }) {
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

    return this.prisma.category.findMany({
      where,
      include: {
        _count: { select: { products: true } },
      },
      orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
    });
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

    return this.prisma.$transaction(async (tx) => {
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
        },
      });

      return category;
    });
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

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.category.update({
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
          code: updated.code,
          name: updated.name,
          displayOrder: updated.displayOrder,
          isActive: updated.isActive,
        },
      });

      return updated;
    });
  }

  async updateCategoryStatus(id: string, isActive: boolean, adminUserId: string) {
    const existing = await this.prisma.category.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Category not found');

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.category.update({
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
        newValues: { isActive: updated.isActive },
      });

      return updated;
    });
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
    const maxQuantity = dto.maxQuantity ?? null;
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

    return this.prisma.$transaction(async (tx) => {
      const product = await tx.product.create({
        data: {
          categoryId: dto.categoryId,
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

      return product;
    });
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
      dto.maxQuantity !== undefined
        ? dto.maxQuantity
        : existing.maxQuantity !== null
          ? Number(existing.maxQuantity)
          : null;
    const quantityStep =
      dto.quantityStep !== undefined ? dto.quantityStep : Number(existing.quantityStep);

    this.validateProductBounds({
      basePrice,
      baseQuantity,
      minQuantity,
      maxQuantity,
      quantityStep,
    });

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.product.update({
        where: { id },
        data: {
          categoryId: dto.categoryId ?? existing.categoryId,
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

  async getCustomizationAddOns(includeInactive = false): Promise<CustomizationAddOnRecord[]> {
    const row = await this.prisma.platformSetting.findUnique({
      where: { key: CUSTOMIZATION_ADDONS_KEY },
    });
    let items: CustomizationAddOnRecord[] = DEFAULT_CUSTOMIZATION_ADDONS.map(
      (a) => ({ ...a }),
    );
    if (row?.value) {
      try {
        const parsed = JSON.parse(row.value);
        if (Array.isArray(parsed) && parsed.length > 0) {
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
        // fallback to defaults
      }
    }
    items.sort((a, b) => a.displayOrder - b.displayOrder);
    return includeInactive ? items : items.filter((i) => i.isActive);
  }

  async updateCustomizationAddOns(
    items: CustomizationAddOnDto[],
    adminUserId: string,
  ): Promise<CustomizationAddOnRecord[]> {
    const normalized: CustomizationAddOnRecord[] = items.map((item, idx) => ({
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
      byInvId.set(invId, {
        inventoryItemId: invId,
        quantityPerPortion: Number(row.grams ?? 0),
        unitOfMeasure: String(row.unit ?? 'g').trim() || 'g',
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
