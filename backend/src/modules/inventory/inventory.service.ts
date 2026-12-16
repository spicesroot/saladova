import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Prisma } from '@prisma/client';
import {
  CreateInventoryItemDto,
  UpdateInventoryItemDto,
  ManualStockAdjustmentDto,
  CreateRecipeDto,
} from './inventory.dto';
import {
  assertUnitsCompatible,
  convertQuantity,
  normalizeUnit,
} from './unit-conversion.util';

@Injectable()
export class InventoryService {
  constructor(private readonly prisma: PrismaService) {}

  private buildDivisionWhere(division?: string): Record<string, unknown> {
    const clean = (division ?? '').trim().toUpperCase();
    if (!clean) return {};
    if (clean === 'UNCLASSIFIED') return { division: null };
    if (clean === 'SALADOVA_FRESH' || clean === 'SPICES_ROOTS_PANTRY') {
      return { division: clean };
    }
    throw new BadRequestException(
      `Invalid business division "${division}". Expected SALADOVA_FRESH, SPICES_ROOTS_PANTRY, or UNCLASSIFIED.`,
    );
  }

  async getItems(query?: {
    category?: string;
    division?: string;
    search?: string;
    lowStockOnly?: boolean;
  }) {
    const where: any = {
      isActive: true,
      ...this.buildDivisionWhere(query?.division),
    };
    if (query?.category) where.category = query.category;
    if (query?.search) {
      where.OR = [
        { name: { contains: query.search, mode: 'insensitive' } },
        { sku: { contains: query.search, mode: 'insensitive' } },
      ];
    }

    const items = await this.prisma.inventoryItem.findMany({
      where,
      include: { supplier: true },
      orderBy: [{ category: 'asc' }, { name: 'asc' }],
    });

    if (query?.lowStockOnly) {
      return items.filter((i) => Number(i.availableStock) <= Number(i.reorderLevel));
    }
    return items;
  }

  async getItemById(id: string) {
    const item = await this.prisma.inventoryItem.findUnique({
      where: { id },
      include: {
        supplier: true,
        movements: {
          take: 20,
          orderBy: { createdAt: 'desc' },
          include: { adminUser: { select: { fullName: true, email: true } } },
        },
      },
    });
    if (!item) throw new NotFoundException(`Inventory item with ID ${id} not found.`);
    return item;
  }

  async createItem(dto: CreateInventoryItemDto, adminUserId: string) {
    const existing = await this.prisma.inventoryItem.findUnique({
      where: { sku: dto.sku },
    });
    if (existing) {
      throw new BadRequestException(`Item with SKU ${dto.sku} already exists.`);
    }

    const canonicalUnit = normalizeUnit(dto.unitOfMeasure);
    const initialStock = dto.currentStock ?? 0;
    const item = await this.prisma.inventoryItem.create({
      data: {
        sku: dto.sku,
        name: dto.name,
        division: (dto.division as any) ?? null,
        category: dto.category,
        unitOfMeasure: canonicalUnit,
        currentStock: initialStock,
        reservedStock: 0,
        availableStock: initialStock,
        reorderLevel: dto.reorderLevel ?? 10,
        maxStock: dto.maxStock ?? 100,
        unitCost: dto.unitCost ?? 0,
        storageInstructions: dto.storageInstructions,
        supplierId: dto.supplierId,
      },
    });

    if (initialStock > 0) {
      await this.prisma.inventoryMovement.create({
        data: {
          inventoryItemId: item.id,
          movementType: 'STOCK_RECEIVED',
          quantity: initialStock,
          unitOfMeasure: item.unitOfMeasure,
          previousStock: 0,
          newStock: initialStock,
          referenceType: 'MANUAL_CREATION',
          reason: 'Initial stock intake at creation',
          adminUserId,
        },
      });
    }

    return item;
  }

  async updateItem(id: string, dto: UpdateInventoryItemDto, adminUserId: string) {
    const existing = await this.getItemById(id);
    const updated = await this.prisma.inventoryItem.update({
      where: { id },
      data: {
        name: dto.name,
        ...(dto.division !== undefined ? { division: dto.division as any } : {}),
        category: dto.category,
        reorderLevel: dto.reorderLevel,
        maxStock: dto.maxStock,
        unitCost: dto.unitCost,
        storageInstructions: dto.storageInstructions,
        supplierId: dto.supplierId,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_INVENTORY_ITEM',
        resourceType: 'INVENTORY_ITEM',
        resourceId: id,
        diffJson: { previous: existing, updated: dto } as any,
      },
    });

    return updated;
  }

  async manualStockAdjustment(dto: ManualStockAdjustmentDto, adminUserId: string) {
    const item = await this.getItemById(dto.inventoryItemId);
    const current = Number(item.currentStock);
    const reserved = Number(item.reservedStock);
    const inputUnit = dto.unitOfMeasure
      ? normalizeUnit(dto.unitOfMeasure)
      : item.unitOfMeasure;
    const rawDelta = Number(dto.quantityDelta);
    const delta = convertQuantity(rawDelta, inputUnit, item.unitOfMeasure);
    const conversionNote =
      inputUnit !== normalizeUnit(item.unitOfMeasure)
        ? ` (${rawDelta} ${inputUnit} -> ${delta} ${item.unitOfMeasure})`
        : '';

    const newCurrent = current + delta;
    if (newCurrent < 0) {
      throw new BadRequestException(
        `Negative inventory not allowed. Current stock is ${current} ${item.unitOfMeasure}, adjustment of ${delta} would result in ${newCurrent}.`,
      );
    }

    const newAvailable = newCurrent - reserved;
    if (newAvailable < 0) {
      throw new BadRequestException(
        `Adjustment would compromise reserved stock. Available stock would be ${newAvailable} ${item.unitOfMeasure}.`,
      );
    }

    const [updatedItem, movement] = await this.prisma.$transaction([
      this.prisma.inventoryItem.update({
        where: { id: item.id },
        data: {
          currentStock: newCurrent,
          availableStock: newAvailable,
        },
      }),
      this.prisma.inventoryMovement.create({
        data: {
          inventoryItemId: item.id,
          movementType: dto.movementType as any,
          quantity: Math.abs(delta),
          unitOfMeasure: item.unitOfMeasure,
          previousStock: current,
          newStock: newCurrent,
          referenceType: 'MANUAL_ADJUSTMENT',
          reason: `${dto.reason}${conversionNote}`,
          adminUserId,
          batchNumber: dto.batchNumber,
          expiryDate: dto.expiryDate ? new Date(dto.expiryDate) : null,
        },
      }),
      this.prisma.auditLog.create({
        data: {
          adminUserId,
          action: 'MANUAL_STOCK_ADJUSTMENT',
          resourceType: 'INVENTORY_ITEM',
          resourceId: item.id,
          diffJson: {
            sku: item.sku,
            movementType: dto.movementType,
            delta,
            previousStock: current,
            newStock: newCurrent,
            reason: dto.reason,
          },
        },
      }),
    ]);

    return {
      success: true,
      message: `Stock updated for ${item.name}: ${current} -> ${newCurrent} ${item.unitOfMeasure}`,
      item: updatedItem,
      movement,
    };
  }

  async getMovements(query?: { itemId?: string; type?: string; limit?: number }) {
    const where: any = {};
    if (query?.itemId) where.inventoryItemId = query.itemId;
    if (query?.type) where.movementType = query.type;

    return this.prisma.inventoryMovement.findMany({
      where,
      take: Math.min(100, Math.max(1, Number(query?.limit || 50))),
      orderBy: { createdAt: 'desc' },
      include: {
        inventoryItem: { select: { id: true, sku: true, name: true, unitOfMeasure: true } },
        adminUser: { select: { fullName: true, email: true } },
      },
    });
  }

  async getLowStockAlerts(division?: string) {
    const items = await this.prisma.inventoryItem.findMany({
      where: {
        isActive: true,
        ...this.buildDivisionWhere(division),
      },
      include: { supplier: true },
    });
    return items.filter((i) => Number(i.availableStock) <= Number(i.reorderLevel));
  }

  async getValuationSummary(division?: string) {
    const items = await this.prisma.inventoryItem.findMany({
      where: {
        isActive: true,
        ...this.buildDivisionWhere(division),
      },
    });
    let totalValuation = 0;
    let lowStockCount = 0;
    let outOfStockCount = 0;

    for (const i of items) {
      const stock = Number(i.currentStock);
      const cost = Number(i.unitCost);
      const available = Number(i.availableStock);
      const reorder = Number(i.reorderLevel);

      totalValuation += stock * cost;
      if (available <= 0) outOfStockCount++;
      else if (available <= reorder) lowStockCount++;
    }

    return {
      totalItems: items.length,
      totalValuation: parseFloat(totalValuation.toFixed(2)),
      lowStockCount,
      outOfStockCount,
    };
  }

  // Recipes
  async getRecipes(productId?: string) {
    const where: any = { isActive: true };
    if (productId) where.productId = productId;

    return this.prisma.productRecipe.findMany({
      where,
      include: {
        product: true,
        ingredients: {
          include: { inventoryItem: true },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createOrUpdateRecipe(dto: CreateRecipeDto, adminUserId: string) {
    const product = await this.prisma.product.findUnique({
      where: { id: dto.productId },
    });
    if (!product) throw new NotFoundException('Product not found.');

    const invIds = Array.from(new Set(dto.ingredients.map((i) => i.inventoryItemId)));
    const invItems = await this.prisma.inventoryItem.findMany({
      where: { id: { in: invIds } },
    });
    const invMap = new Map(invItems.map((it) => [it.id, it]));
    const normalizedIngredients = dto.ingredients.map((ing) => {
      const invItem = invMap.get(ing.inventoryItemId);
      if (!invItem) {
        throw new NotFoundException(`Inventory item with ID ${ing.inventoryItemId} not found.`);
      }
      assertUnitsCompatible(
        ing.unitOfMeasure,
        invItem.unitOfMeasure,
        `Recipe ingredient "${invItem.name}"`,
      );
      return {
        inventoryItemId: ing.inventoryItemId,
        quantityPerPortion: ing.quantityPerPortion,
        unitOfMeasure: normalizeUnit(ing.unitOfMeasure),
      };
    });

    const existingRecipe = await this.prisma.productRecipe.findFirst({
      where: { productId: dto.productId, isActive: true },
      orderBy: { version: 'desc' },
    });

    const newVersion = existingRecipe ? existingRecipe.version + 1 : 1;

    // Deactivate previous recipe version
    if (existingRecipe) {
      await this.prisma.productRecipe.update({
        where: { id: existingRecipe.id },
        data: { isActive: false },
      });
    }

    const recipe = await this.prisma.productRecipe.create({
      data: {
        productId: dto.productId,
        version: newVersion,
        isActive: true,
        notes: dto.notes || `Production recipe v${newVersion} for ${product.name}`,
        ingredients: {
          create: normalizedIngredients,
        },
      },
      include: {
        product: true,
        ingredients: { include: { inventoryItem: true } },
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_PRODUCT_RECIPE',
        resourceType: 'PRODUCT_RECIPE',
        resourceId: recipe.id,
        diffJson: { product: product.name, version: newVersion, ingredientsCount: dto.ingredients.length },
      },
    });

    // Bidirectional sync: update matching inventoryItemId quantities in metadataJson.ingredientBreakdown
    const meta = (product.metadataJson as Record<string, unknown> | null) ?? null;
    if (meta && Array.isArray(meta.ingredientBreakdown)) {
      const byInvId = new Map(
        dto.ingredients.map((i) => [
          i.inventoryItemId,
          { grams: Number(i.quantityPerPortion), unit: i.unitOfMeasure },
        ]),
      );
      let changed = false;
      const updatedBreakdown = (
        meta.ingredientBreakdown as Array<Record<string, unknown>>
      ).map((row) => {
        const invId = row.inventoryItemId?.toString();
        if (invId && byInvId.has(invId)) {
          changed = true;
          const match = byInvId.get(invId)!;
          return { ...row, grams: match.grams, unit: match.unit };
        }
        return row;
      });
      if (changed) {
        await this.prisma.product.update({
          where: { id: product.id },
          data: {
            metadataJson: {
              ...meta,
              ingredientBreakdown: updatedBreakdown,
            } as Prisma.InputJsonValue,
          },
        });
      }
    }

    return recipe;
  }

  // Operational Inventory Allocation / Reservation for Kitchen Orders
  async reserveOrderInventory(orderId: string, adminUserId?: string, txClient?: Prisma.TransactionClient) {
    const runInTransaction = async (tx: Prisma.TransactionClient) => {
      const order = await tx.order.findUnique({
        where: { id: orderId },
        include: {
          items: {
            include: {
              product: {
                include: {
                  recipes: {
                    where: { isActive: true },
                    include: { ingredients: { include: { inventoryItem: true } } },
                    take: 1,
                  },
                },
              },
            },
          },
        },
      });

      if (!order) throw new NotFoundException('Order not found.');
      if (order.allocatedInventoryAt) {
        // Idempotency: Already allocated
        return { success: true, message: 'Inventory already reserved for this order.', orderId };
      }

      const requiredQuantities = await this.calculateRequiredInventoryForOrder(order, tx);

      if (requiredQuantities.size === 0) {
        await tx.order.update({
          where: { id: order.id },
          data: { allocatedInventoryAt: new Date() },
        });
        return { success: true, message: 'No inventory required for order.', orderId: order.id };
      }

      // Sort inventory IDs deterministically to guarantee deadlock-free row locking
      const sortedInvIds = Array.from(requiredQuantities.keys()).sort();

      // First pass: Acquire exclusive row locks in deterministic order and verify stock sufficiency
      const lockedItems: Array<{
        id: string;
        sku: string;
        name: string;
        currentStock: number;
        reservedStock: number;
        availableStock: number;
        unitOfMeasure: string;
        reqQuantity: number;
        reqUnit: string;
        ingredientNames: string[];
      }> = [];

      for (const invId of sortedInvIds) {
        const req = requiredQuantities.get(invId)!;

        // Exclusive row lock in PostgreSQL
        const rows = await tx.$queryRaw<Array<{
          id: string;
          sku: string;
          name: string;
          current_stock: any;
          reserved_stock: any;
          available_stock: any;
          unit_of_measure: string;
        }>>`
          SELECT id, sku, name, current_stock, reserved_stock, available_stock, unit_of_measure
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;

        if (!rows || rows.length === 0) {
          throw new NotFoundException(`Inventory item with ID ${invId} not found.`);
        }

        const rawItem = rows[0];
        const currentAvailable = Number(rawItem.available_stock);
        const convertedQty = convertQuantity(
          req.quantity,
          req.unit,
          rawItem.unit_of_measure,
        );

        if (currentAvailable < convertedQty) {
          throw new BadRequestException(
            `Insufficient inventory for "${rawItem.name}" (SKU: ${rawItem.sku}). Requested: ${convertedQty} ${rawItem.unit_of_measure}, Available: ${currentAvailable} ${rawItem.unit_of_measure}.`,
          );
        }

        lockedItems.push({
          id: rawItem.id,
          sku: rawItem.sku,
          name: rawItem.name,
          currentStock: Number(rawItem.current_stock),
          reservedStock: Number(rawItem.reserved_stock),
          availableStock: currentAvailable,
          unitOfMeasure: rawItem.unit_of_measure,
          reqQuantity: convertedQty,
          reqUnit: rawItem.unit_of_measure,
          ingredientNames: req.ingredientNames,
        });
      }

      // Second pass: All items confirmed available under exclusive locks. Perform reservations.
      for (const item of lockedItems) {
        const newReserved = item.reservedStock + item.reqQuantity;
        const newAvailable = item.currentStock - newReserved;

        await tx.inventoryItem.update({
          where: { id: item.id },
          data: {
            reservedStock: newReserved,
            availableStock: newAvailable,
          },
        });

        const traceSuffix =
          item.ingredientNames.length > 0
            ? ` [${item.ingredientNames.join(', ')}]`
            : '';

        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: item.id,
            movementType: 'STOCK_RESERVED',
            quantity: item.reqQuantity,
            unitOfMeasure: item.reqUnit,
            previousStock: item.currentStock,
            newStock: item.currentStock,
            referenceType: 'ORDER',
            referenceId: order.id,
            reason: `Reserved for Order #${order.orderNumber}${traceSuffix}`,
            adminUserId: adminUserId || null,
          },
        });
      }

      await tx.order.update({
        where: { id: order.id },
        data: { allocatedInventoryAt: new Date() },
      });

      return {
        success: true,
        message: `Inventory successfully reserved for order #${order.orderNumber}.`,
        orderId: order.id,
      };
    };

    if (txClient) {
      return runInTransaction(txClient);
    }
    return this.prisma.$transaction(runInTransaction);
  }

  // Operational Inventory Consumption when order is packed/dispatched/delivered
  async consumeOrderInventory(orderId: string, adminUserId?: string, txClient?: Prisma.TransactionClient) {
    const runInTransaction = async (tx: Prisma.TransactionClient) => {
      const order = await tx.order.findUnique({
        where: { id: orderId },
        include: {
          items: {
            include: {
              product: {
                include: {
                  recipes: {
                    where: { isActive: true },
                    include: { ingredients: { include: { inventoryItem: true } } },
                    take: 1,
                  },
                },
              },
            },
          },
        },
      });

      if (!order) throw new NotFoundException('Order not found.');
      if (order.consumedInventoryAt) {
        // Idempotency: Already consumed
        return { success: true, message: 'Inventory already consumed for this order.', orderId };
      }

      const requiredQuantities = await this.calculateRequiredInventoryForOrder(order, tx);

      // Sort inventory IDs deterministically to guarantee deadlock-free row locking
      const sortedInvIds = Array.from(requiredQuantities.keys()).sort();

      for (const invId of sortedInvIds) {
        const req = requiredQuantities.get(invId)!;

        // Exclusive row lock in PostgreSQL
        const rows = await tx.$queryRaw<Array<{
          id: string;
          current_stock: any;
          reserved_stock: any;
          unit_of_measure: string;
        }>>`
          SELECT id, current_stock, reserved_stock, unit_of_measure
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;

        if (!rows || rows.length === 0) continue;
        const item = rows[0];

        const convertedQty = convertQuantity(
          req.quantity,
          req.unit,
          item.unit_of_measure,
        );
        const currentStock = Number(item.current_stock);
        const currentReserved = Number(item.reserved_stock);
        const newStock = Math.max(0, Math.round((currentStock - convertedQty) * 10000) / 10000);
        const newReserved = Math.max(0, Math.round((currentReserved - convertedQty) * 10000) / 10000);
        const newAvailable = Math.round((newStock - newReserved) * 10000) / 10000;

        await tx.inventoryItem.update({
          where: { id: invId },
          data: {
            currentStock: newStock,
            reservedStock: newReserved,
            availableStock: newAvailable,
          },
        });

        const traceSuffix =
          req.ingredientNames.length > 0
            ? ` [${req.ingredientNames.join(', ')}]`
            : '';

        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: invId,
            movementType: 'STOCK_CONSUMED',
            quantity: convertedQty,
            unitOfMeasure: item.unit_of_measure,
            previousStock: currentStock,
            newStock,
            referenceType: 'ORDER',
            referenceId: order.id,
            reason: `Consumed in fulfilment for Order #${order.orderNumber}${traceSuffix}`,
            adminUserId: adminUserId || null,
          },
        });
      }

      await tx.order.update({
        where: { id: order.id },
        data: { consumedInventoryAt: new Date() },
      });

      return {
        success: true,
        message: `Inventory successfully consumed for order #${order.orderNumber}.`,
        orderId: order.id,
      };
    };

    if (txClient) {
      return runInTransaction(txClient);
    }
    return this.prisma.$transaction(runInTransaction);
  }

  // Release stock if an order is cancelled
  async releaseOrderInventory(orderId: string, adminUserId?: string, reason?: string, txClient?: Prisma.TransactionClient) {
    const runInTransaction = async (tx: Prisma.TransactionClient) => {
      const order = await tx.order.findUnique({
        where: { id: orderId },
        include: {
          items: {
            include: {
              product: {
                include: {
                  recipes: {
                    where: { isActive: true },
                    include: { ingredients: { include: { inventoryItem: true } } },
                    take: 1,
                  },
                },
              },
            },
          },
        },
      });

      if (!order || !order.allocatedInventoryAt || order.consumedInventoryAt) {
        return { success: true, message: 'No reserved inventory to release.' };
      }

      const requiredQuantities = await this.calculateRequiredInventoryForOrder(order, tx);

      // Sort inventory IDs deterministically to guarantee deadlock-free row locking
      const sortedInvIds = Array.from(requiredQuantities.keys()).sort();

      for (const invId of sortedInvIds) {
        const req = requiredQuantities.get(invId)!;

        // Exclusive row lock in PostgreSQL
        const rows = await tx.$queryRaw<Array<{
          id: string;
          current_stock: any;
          reserved_stock: any;
          unit_of_measure: string;
        }>>`
          SELECT id, current_stock, reserved_stock, unit_of_measure
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;

        if (!rows || rows.length === 0) continue;
        const item = rows[0];

        const convertedQty = convertQuantity(
          req.quantity,
          req.unit,
          item.unit_of_measure,
        );
        const currentStock = Number(item.current_stock);
        const currentReserved = Number(item.reserved_stock);
        const newReserved = Math.max(0, currentReserved - convertedQty);
        const newAvailable = currentStock - newReserved;

        await tx.inventoryItem.update({
          where: { id: invId },
          data: {
            reservedStock: newReserved,
            availableStock: newAvailable,
          },
        });

        const traceSuffix =
          req.ingredientNames.length > 0
            ? ` [${req.ingredientNames.join(', ')}]`
            : '';

        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: invId,
            movementType: 'STOCK_RELEASED',
            quantity: convertedQty,
            unitOfMeasure: item.unit_of_measure,
            previousStock: currentStock,
            newStock: currentStock,
            referenceType: 'ORDER',
            referenceId: order.id,
            reason:
              reason ||
              `Released from cancelled Order #${order.orderNumber}${traceSuffix}`,
            adminUserId: adminUserId || null,
          },
        });
      }

      await tx.order.update({
        where: { id: order.id },
        data: { allocatedInventoryAt: null },
      });

      return {
        success: true,
        message: `Reserved inventory released for order #${order.orderNumber}.`,
      };
    };

    if (txClient) {
      return runInTransaction(txClient);
    }
    return this.prisma.$transaction(runInTransaction);
  }

  // -------------------------------------------------------------
  // SUBSCRIPTION DELIVERY INVENTORY LIFECYCLE
  // -------------------------------------------------------------

  async reserveSubscriptionDeliveryInventory(
    subDeliveryId: string,
    adminUserId?: string,
    txClient?: Prisma.TransactionClient,
  ) {
    const runInTransaction = async (tx: Prisma.TransactionClient) => {
      const subDelivery = await tx.subscriptionDelivery.findUnique({
        where: { id: subDeliveryId },
        include: { subscription: true },
      });
      if (!subDelivery) {
        throw new NotFoundException('Subscription delivery not found.');
      }
      if (subDelivery.allocatedInventoryAt) {
        return {
          success: true,
          message: 'Inventory already reserved for this subscription delivery.',
          subDeliveryId,
        };
      }

      const requiredQuantities =
        await this.calculateRequiredInventoryForSubscriptionDelivery(
          subDelivery,
          tx,
        );

      if (requiredQuantities.size === 0) {
        await tx.subscriptionDelivery.update({
          where: { id: subDelivery.id },
          data: { allocatedInventoryAt: new Date() },
        });
        return {
          success: true,
          message: 'No inventory required for subscription delivery.',
          subDeliveryId: subDelivery.id,
        };
      }

      const sortedInvIds = Array.from(requiredQuantities.keys()).sort();
      const lockedItems: Array<{
        id: string;
        sku: string;
        name: string;
        currentStock: number;
        reservedStock: number;
        unitOfMeasure: string;
        reqQuantity: number;
        ingredientNames: string[];
      }> = [];

      for (const invId of sortedInvIds) {
        const req = requiredQuantities.get(invId)!;
        const rows = await tx.$queryRaw<
          Array<{
            id: string;
            sku: string;
            name: string;
            current_stock: any;
            reserved_stock: any;
            available_stock: any;
            unit_of_measure: string;
          }>
        >`
          SELECT id, sku, name, current_stock, reserved_stock, available_stock, unit_of_measure
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;
        if (!rows || rows.length === 0) {
          throw new NotFoundException(`Inventory item with ID ${invId} not found.`);
        }
        const rawItem = rows[0];
        const currentAvailable = Number(rawItem.available_stock);
        const convertedQty = convertQuantity(
          req.quantity,
          req.unit,
          rawItem.unit_of_measure,
        );
        if (currentAvailable < convertedQty) {
          throw new BadRequestException(
            `Insufficient inventory for "${rawItem.name}" (SKU: ${rawItem.sku}). Requested: ${convertedQty} ${rawItem.unit_of_measure}, Available: ${currentAvailable} ${rawItem.unit_of_measure}.`,
          );
        }
        lockedItems.push({
          id: rawItem.id,
          sku: rawItem.sku,
          name: rawItem.name,
          currentStock: Number(rawItem.current_stock),
          reservedStock: Number(rawItem.reserved_stock),
          unitOfMeasure: rawItem.unit_of_measure,
          reqQuantity: convertedQty,
          ingredientNames: req.ingredientNames,
        });
      }

      const subNum = subDelivery.subscription?.subscriptionNumber ?? subDelivery.id;
      for (const item of lockedItems) {
        const newReserved = item.reservedStock + item.reqQuantity;
        const newAvailable = item.currentStock - newReserved;
        await tx.inventoryItem.update({
          where: { id: item.id },
          data: { reservedStock: newReserved, availableStock: newAvailable },
        });
        const traceSuffix =
          item.ingredientNames.length > 0
            ? ` [${item.ingredientNames.join(', ')}]`
            : '';
        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: item.id,
            movementType: 'STOCK_RESERVED',
            quantity: item.reqQuantity,
            unitOfMeasure: item.unitOfMeasure,
            previousStock: item.currentStock,
            newStock: item.currentStock,
            referenceType: 'SUBSCRIPTION_DELIVERY',
            referenceId: subDelivery.id,
            reason: `Reserved for Subscription #${subNum}${traceSuffix}`,
            adminUserId: adminUserId || null,
          },
        });
      }

      await tx.subscriptionDelivery.update({
        where: { id: subDelivery.id },
        data: { allocatedInventoryAt: new Date() },
      });

      return {
        success: true,
        message: `Inventory reserved for subscription delivery #${subNum}.`,
        subDeliveryId: subDelivery.id,
      };
    };

    if (txClient) return runInTransaction(txClient);
    return this.prisma.$transaction(runInTransaction);
  }

  async consumeSubscriptionDeliveryInventory(
    subDeliveryId: string,
    adminUserId?: string,
    txClient?: Prisma.TransactionClient,
  ) {
    const runInTransaction = async (tx: Prisma.TransactionClient) => {
      const subDelivery = await tx.subscriptionDelivery.findUnique({
        where: { id: subDeliveryId },
        include: { subscription: true },
      });
      if (!subDelivery) {
        throw new NotFoundException('Subscription delivery not found.');
      }
      if (subDelivery.consumedInventoryAt) {
        return {
          success: true,
          message: 'Inventory already consumed for this subscription delivery.',
          subDeliveryId,
        };
      }

      const requiredQuantities =
        await this.calculateRequiredInventoryForSubscriptionDelivery(
          subDelivery,
          tx,
        );
      const sortedInvIds = Array.from(requiredQuantities.keys()).sort();
      const subNum = subDelivery.subscription?.subscriptionNumber ?? subDelivery.id;

      for (const invId of sortedInvIds) {
        const req = requiredQuantities.get(invId)!;
        const rows = await tx.$queryRaw<
          Array<{
            id: string;
            current_stock: any;
            reserved_stock: any;
            unit_of_measure: string;
          }>
        >`
          SELECT id, current_stock, reserved_stock, unit_of_measure
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;
        if (!rows || rows.length === 0) continue;
        const item = rows[0];
        const convertedQty = convertQuantity(
          req.quantity,
          req.unit,
          item.unit_of_measure,
        );
        const currentStock = Number(item.current_stock);
        const currentReserved = Number(item.reserved_stock);
        const newStock = Math.max(0, Math.round((currentStock - convertedQty) * 10000) / 10000);
        const newReserved = subDelivery.allocatedInventoryAt
          ? Math.max(0, Math.round((currentReserved - convertedQty) * 10000) / 10000)
          : currentReserved;
        const newAvailable = Math.max(0, Math.round((newStock - newReserved) * 10000) / 10000);

        await tx.inventoryItem.update({
          where: { id: invId },
          data: {
            currentStock: newStock,
            reservedStock: newReserved,
            availableStock: newAvailable,
          },
        });

        const traceSuffix =
          req.ingredientNames.length > 0
            ? ` [${req.ingredientNames.join(', ')}]`
            : '';
        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: invId,
            movementType: 'STOCK_CONSUMED',
            quantity: convertedQty,
            unitOfMeasure: item.unit_of_measure,
            previousStock: currentStock,
            newStock,
            referenceType: 'SUBSCRIPTION_DELIVERY',
            referenceId: subDelivery.id,
            reason: `Consumed in fulfilment for Subscription #${subNum}${traceSuffix}`,
            adminUserId: adminUserId || null,
          },
        });
      }

      await tx.subscriptionDelivery.update({
        where: { id: subDelivery.id },
        data: { consumedInventoryAt: new Date() },
      });

      return {
        success: true,
        message: `Inventory consumed for subscription delivery #${subNum}.`,
        subDeliveryId: subDelivery.id,
      };
    };

    if (txClient) return runInTransaction(txClient);
    return this.prisma.$transaction(runInTransaction);
  }

  async releaseSubscriptionDeliveryInventory(
    subDeliveryId: string,
    adminUserId?: string,
    reason?: string,
    txClient?: Prisma.TransactionClient,
  ) {
    const runInTransaction = async (tx: Prisma.TransactionClient) => {
      const subDelivery = await tx.subscriptionDelivery.findUnique({
        where: { id: subDeliveryId },
        include: { subscription: true },
      });
      if (
        !subDelivery ||
        !subDelivery.allocatedInventoryAt ||
        subDelivery.consumedInventoryAt
      ) {
        return {
          success: true,
          message: 'No reserved inventory to release for subscription delivery.',
        };
      }

      const requiredQuantities =
        await this.calculateRequiredInventoryForSubscriptionDelivery(
          subDelivery,
          tx,
        );
      const sortedInvIds = Array.from(requiredQuantities.keys()).sort();
      const subNum = subDelivery.subscription?.subscriptionNumber ?? subDelivery.id;

      for (const invId of sortedInvIds) {
        const req = requiredQuantities.get(invId)!;
        const rows = await tx.$queryRaw<
          Array<{
            id: string;
            current_stock: any;
            reserved_stock: any;
            unit_of_measure: string;
          }>
        >`
          SELECT id, current_stock, reserved_stock, unit_of_measure
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;
        if (!rows || rows.length === 0) continue;
        const item = rows[0];
        const convertedQty = convertQuantity(
          req.quantity,
          req.unit,
          item.unit_of_measure,
        );
        const currentStock = Number(item.current_stock);
        const currentReserved = Number(item.reserved_stock);
        const newReserved = Math.max(0, currentReserved - convertedQty);
        const newAvailable = currentStock - newReserved;

        await tx.inventoryItem.update({
          where: { id: invId },
          data: { reservedStock: newReserved, availableStock: newAvailable },
        });
        const traceSuffix =
          req.ingredientNames.length > 0
            ? ` [${req.ingredientNames.join(', ')}]`
            : '';
        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: invId,
            movementType: 'STOCK_RELEASED',
            quantity: convertedQty,
            unitOfMeasure: item.unit_of_measure,
            previousStock: currentStock,
            newStock: currentStock,
            referenceType: 'SUBSCRIPTION_DELIVERY',
            referenceId: subDelivery.id,
            reason:
              reason ||
              `Released from cancelled Subscription #${subNum}${traceSuffix}`,
            adminUserId: adminUserId || null,
          },
        });
      }

      await tx.subscriptionDelivery.update({
        where: { id: subDelivery.id },
        data: { allocatedInventoryAt: null },
      });

      return {
        success: true,
        message: `Reserved inventory released for subscription delivery #${subNum}.`,
      };
    };

    if (txClient) return runInTransaction(txClient);
    return this.prisma.$transaction(runInTransaction);
  }

  async calculateRequiredInventoryForSubscriptionDelivery(
    subDelivery: any,
    txClient?: Prisma.TransactionClient,
  ): Promise<Map<string, { quantity: number; unit: string; ingredientNames: string[] }>> {
    const client = txClient || this.prisma;
    const requiredQuantities: Map<
      string,
      { quantity: number; unit: string; ingredientNames: string[] }
    > = new Map();
    const meal = (subDelivery?.mealSnapshot as any) || {};
    const quantityMultiplier = Number(meal.quantity ?? 1) || 1;

    // 1. BYOS custom selections inside mealSnapshot
    const selections = Array.isArray(meal.selections)
      ? meal.selections
      : Array.isArray(meal.customConfiguration?.selections)
        ? meal.customConfiguration.selections
        : [];
    if (selections.length > 0) {
      const libLookup = await this.loadIngredientLibraryLookup(client);
      await this.accumulateByosSelections(
        client,
        selections,
        quantityMultiplier,
        libLookup,
        requiredQuantities,
      );
      return requiredQuantities;
    }

    // 2. Product-based subscription meal (by productId or name)
    let product: any = null;
    if (typeof meal.productId === 'string' && meal.productId.trim()) {
      product = await client.product.findUnique({
        where: { id: meal.productId.trim() },
        include: {
          recipes: {
            where: { isActive: true },
            include: { ingredients: { include: { inventoryItem: true } } },
            take: 1,
          },
        },
      });
    } else if (typeof meal.name === 'string' && meal.name.trim()) {
      product = await client.product.findFirst({
        where: {
          name: { equals: meal.name.trim(), mode: 'insensitive' },
          isActive: true,
        },
        include: {
          recipes: {
            where: { isActive: true },
            include: { ingredients: { include: { inventoryItem: true } } },
            take: 1,
          },
        },
      });
    }

    if (
      product &&
      product.productType !== 'SPICES_ROOTS_PRODUCT' &&
      product.recipes &&
      product.recipes.length > 0
    ) {
      const recipe = product.recipes[0];
      for (const ing of recipe.ingredients) {
        const targetUnit = ing.inventoryItem?.unitOfMeasure ?? ing.unitOfMeasure;
        const totalQty = Number(ing.quantityPerPortion) * quantityMultiplier;
        this.addRequirement(
          requiredQuantities,
          ing.inventoryItemId,
          totalQty,
          ing.unitOfMeasure,
          targetUnit,
          ing.inventoryItem?.name,
        );
      }
    }

    return requiredQuantities;
  }

  private async accumulateByosSelections(
    client: Prisma.TransactionClient | PrismaService,
    selections: any[],
    orderQty: number,
    ingredientLibLookup: Map<
      string,
      {
        id: string;
        name: string;
        inventoryItemId?: string;
        grams?: number;
        unitOfMeasure?: string;
      }
    >,
    requiredQuantities: Map<
      string,
      { quantity: number; unit: string; ingredientNames: string[] }
    >,
  ) {
    for (const sel of selections) {
      const portions = Number(sel.portions ?? 1) || 1;
      const libEntry = sel.ingredientId
        ? ingredientLibLookup.get(String(sel.ingredientId))
        : undefined;
      const directInvId =
        typeof sel.inventoryItemId === 'string' && sel.inventoryItemId.trim()
          ? sel.inventoryItemId.trim()
          : libEntry?.inventoryItemId;

      if (directInvId) {
        const invItem = await client.inventoryItem.findUnique({
          where: { id: directInvId },
        });
        if (invItem) {
          const rawQty =
            Number(sel.grams ?? libEntry?.grams ?? 0) * portions * orderQty;
          const sourceUnit =
            (typeof sel.unitOfMeasure === 'string' && sel.unitOfMeasure.trim()) ||
            libEntry?.unitOfMeasure ||
            'g';
          if (rawQty > 0) {
            this.addRequirement(
              requiredQuantities,
              invItem.id,
              rawQty,
              sourceUnit,
              invItem.unitOfMeasure,
              libEntry?.name ?? sel.name ?? invItem.name,
            );
          }
        }
        continue;
      }

      if (sel.ingredientId) {
        const byosIng = await client.byosIngredient.findUnique({
          where: { id: sel.ingredientId },
          include: { inventoryItem: true },
        });
        if (byosIng && byosIng.inventoryItemId) {
          const portionQty =
            Number(byosIng.standardPortionQty) * portions * orderQty;
          const targetUnit =
            byosIng.inventoryItem?.unitOfMeasure ?? byosIng.unitOfMeasure;
          this.addRequirement(
            requiredQuantities,
            byosIng.inventoryItemId,
            portionQty,
            byosIng.unitOfMeasure,
            targetUnit,
            byosIng.name,
          );
        }
      }
    }
  }

  private addRequirement(
    requiredQuantities: Map<
      string,
      { quantity: number; unit: string; ingredientNames: string[] }
    >,
    inventoryItemId: string,
    quantity: number,
    fromUnit: string,
    targetUnit: string,
    ingredientName?: string,
  ) {
    const converted = convertQuantity(quantity, fromUnit, targetUnit);
    const current = requiredQuantities.get(inventoryItemId) || {
      quantity: 0,
      unit: targetUnit,
      ingredientNames: [],
    };
    current.quantity = Math.round((current.quantity + converted) * 10000) / 10000;
    if (ingredientName && !current.ingredientNames.includes(ingredientName)) {
      current.ingredientNames.push(ingredientName);
    }
    requiredQuantities.set(inventoryItemId, current);
  }

  private async loadIngredientLibraryLookup(
    client: Prisma.TransactionClient | PrismaService,
  ): Promise<
    Map<
      string,
      {
        id: string;
        name: string;
        inventoryItemId?: string;
        grams?: number;
        unitOfMeasure?: string;
      }
    >
  > {
    const map = new Map<
      string,
      {
        id: string;
        name: string;
        inventoryItemId?: string;
        grams?: number;
        unitOfMeasure?: string;
      }
    >();
    const settings = await client.platformSetting.findMany({
      where: {
        OR: [
          { key: 'ingredient_library' },
          { key: { startsWith: 'ingredient_library_' } },
        ],
      },
    });
    for (const row of settings) {
      if (!row.value) continue;
      try {
        const parsed = JSON.parse(row.value) as { items?: Array<Record<string, unknown>> };
        if (!Array.isArray(parsed.items)) continue;
        for (const item of parsed.items) {
          const id = typeof item.id === 'string' ? item.id.trim() : '';
          if (!id) continue;
          map.set(id, {
            id,
            name: typeof item.name === 'string' ? item.name.trim() : id,
            inventoryItemId:
              typeof item.inventoryItemId === 'string' && item.inventoryItemId.trim()
                ? item.inventoryItemId.trim()
                : undefined,
            grams: typeof item.grams === 'number' ? item.grams : undefined,
            unitOfMeasure:
              typeof item.unitOfMeasure === 'string' && item.unitOfMeasure.trim()
                ? item.unitOfMeasure.trim()
                : undefined,
          });
        }
      } catch {
        // Ignore malformed platformSetting JSON
      }
    }
    return map;
  }

  // Helper: Calculate exact required inventory for an order, cleanly distinguishing finished goods vs recipes vs BYOS
  async calculateRequiredInventoryForOrder(
    order: any,
    txClient?: Prisma.TransactionClient,
    options?: { excludeSpicesRoots?: boolean },
  ): Promise<Map<string, { quantity: number; unit: string; ingredientNames: string[] }>> {
    const client = txClient || this.prisma;
    const requiredQuantities: Map<
      string,
      { quantity: number; unit: string; ingredientNames: string[] }
    > = new Map();
    let ingredientLibLookup: Map<
      string,
      {
        id: string;
        name: string;
        inventoryItemId?: string;
        grams?: number;
        unitOfMeasure?: string;
      }
    > | null = null;

    for (const item of order.items) {
      const orderQty = Number(item.quantity);

      // 1. Natural Products (Finished Goods)
      if (item.product?.productType === 'SPICES_ROOTS_PRODUCT') {
        if (options?.excludeSpicesRoots) {
          continue;
        }
        let invItem = null;

        // A. Check if the product has a dedicated finished-good recipe mapping first
        if (item.product.recipes && item.product.recipes.length > 0) {
          const recipe = item.product.recipes[0];
          for (const ing of recipe.ingredients) {
            const ingItem = ing.inventoryItem;
            if (ingItem) {
              const ingSku = (ingItem.sku || '').toUpperCase();
              // Ensure it is not an accidental fresh salad ingredient mapping
              const isAccidentalSaladIng =
                ingSku.includes('BOWL') ||
                ingSku.includes('ROMAINE') ||
                ingSku.includes('AVOCADO') ||
                ingSku.includes('QUINOA') ||
                ingSku.includes('PANEER') ||
                ingSku.includes('TOFU');
              if (!isAccidentalSaladIng) {
                invItem = ingItem;
                break;
              }
            }
          }
        }

        // B. If not resolved from a clean recipe, find directly by SKU or Name in InventoryItem
        if (!invItem) {
          invItem = await client.inventoryItem.findFirst({
            where: {
              OR: [
                { sku: item.product.sku },
                { sku: `INV-${item.product.sku}` },
                { sku: (item.product.sku ?? '').replace('SPICES-', 'INV-SPICES-') },
                { name: item.product.name },
                { name: { contains: item.product.name, mode: 'insensitive' } },
              ],
              isActive: true,
            },
          });
        }

        if (invItem) {
          this.addRequirement(
            requiredQuantities,
            invItem.id,
            orderQty,
            invItem.unitOfMeasure,
            invItem.unitOfMeasure,
            item.product.name,
          );
        }
        continue; // Crucial: Finished goods must NEVER fall through to fresh salad recipes!
      }

      // 2. Standard Fresh Food Products (Salads, Bowls, Meals)
      if (item.product?.recipes && item.product.recipes.length > 0) {
        const recipe = item.product.recipes[0];
        for (const ing of recipe.ingredients) {
          const targetUnit = ing.inventoryItem?.unitOfMeasure ?? ing.unitOfMeasure;
          const totalQty = Number(ing.quantityPerPortion) * orderQty;
          this.addRequirement(
            requiredQuantities,
            ing.inventoryItemId,
            totalQty,
            ing.unitOfMeasure,
            targetUnit,
            ing.inventoryItem?.name,
          );
        }
      }

      // 3. BYOS Custom Configuration Ingredients
      if (item.customConfiguration) {
        const config = item.customConfiguration as any;
        const selections = config.selections || [];
        if (selections.length > 0 && !ingredientLibLookup) {
          ingredientLibLookup = await this.loadIngredientLibraryLookup(client);
        }
        if (selections.length > 0 && ingredientLibLookup) {
          await this.accumulateByosSelections(
            client,
            selections,
            orderQty,
            ingredientLibLookup,
            requiredQuantities,
          );
        }
      }
    }

    return requiredQuantities;
  }
}
