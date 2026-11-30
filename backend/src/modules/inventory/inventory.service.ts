import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Prisma } from '@prisma/client';
import {
  CreateInventoryItemDto,
  UpdateInventoryItemDto,
  ManualStockAdjustmentDto,
  CreateRecipeDto,
} from './inventory.dto';

@Injectable()
export class InventoryService {
  constructor(private readonly prisma: PrismaService) {}

  async getItems(query?: { category?: string; search?: string; lowStockOnly?: boolean }) {
    const where: any = { isActive: true };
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

    const initialStock = dto.currentStock ?? 0;
    const item = await this.prisma.inventoryItem.create({
      data: {
        sku: dto.sku,
        name: dto.name,
        category: dto.category,
        unitOfMeasure: dto.unitOfMeasure,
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
    const delta = Number(dto.quantityDelta);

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
          reason: dto.reason,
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

  async getLowStockAlerts() {
    const items = await this.prisma.inventoryItem.findMany({
      where: { isActive: true },
      include: { supplier: true },
    });
    return items.filter((i) => Number(i.availableStock) <= Number(i.reorderLevel));
  }

  async getValuationSummary() {
    const items = await this.prisma.inventoryItem.findMany({ where: { isActive: true } });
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
          create: dto.ingredients.map((ing) => ({
            inventoryItemId: ing.inventoryItemId,
            quantityPerPortion: ing.quantityPerPortion,
            unitOfMeasure: ing.unitOfMeasure,
          })),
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

        if (currentAvailable < req.quantity) {
          throw new BadRequestException(
            `Insufficient inventory for "${rawItem.name}" (SKU: ${rawItem.sku}). Requested: ${req.quantity} ${req.unit}, Available: ${currentAvailable} ${rawItem.unit_of_measure}.`,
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
          reqQuantity: req.quantity,
          reqUnit: req.unit,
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
            reason: `Reserved for Order #${order.orderNumber}`,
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
        }>>`
          SELECT id, current_stock, reserved_stock
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;

        if (!rows || rows.length === 0) continue;
        const item = rows[0];

        const currentStock = Number(item.current_stock);
        const currentReserved = Number(item.reserved_stock);
        const newStock = Math.max(0, currentStock - req.quantity);
        const newReserved = Math.max(0, currentReserved - req.quantity);
        const newAvailable = newStock - newReserved;

        await tx.inventoryItem.update({
          where: { id: invId },
          data: {
            currentStock: newStock,
            reservedStock: newReserved,
            availableStock: newAvailable,
          },
        });

        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: invId,
            movementType: 'STOCK_CONSUMED',
            quantity: req.quantity,
            unitOfMeasure: req.unit,
            previousStock: currentStock,
            newStock,
            referenceType: 'ORDER',
            referenceId: order.id,
            reason: `Consumed in fulfilment for Order #${order.orderNumber}`,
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
        }>>`
          SELECT id, current_stock, reserved_stock
          FROM inventory_items
          WHERE id = ${invId}::uuid
          FOR UPDATE
        `;

        if (!rows || rows.length === 0) continue;
        const item = rows[0];

        const currentStock = Number(item.current_stock);
        const currentReserved = Number(item.reserved_stock);
        const newReserved = Math.max(0, currentReserved - req.quantity);
        const newAvailable = currentStock - newReserved;

        await tx.inventoryItem.update({
          where: { id: invId },
          data: {
            reservedStock: newReserved,
            availableStock: newAvailable,
          },
        });

        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: invId,
            movementType: 'STOCK_RELEASED',
            quantity: req.quantity,
            unitOfMeasure: req.unit,
            previousStock: currentStock,
            newStock: currentStock,
            referenceType: 'ORDER',
            referenceId: order.id,
            reason: reason || `Released from cancelled Order #${order.orderNumber}`,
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

  // Helper: Calculate exact required inventory for an order, cleanly distinguishing finished goods vs recipes vs BYOS
  private async calculateRequiredInventoryForOrder(order: any, txClient?: Prisma.TransactionClient): Promise<Map<string, { quantity: number; unit: string }>> {
    const client = txClient || this.prisma;
    const requiredQuantities: Map<string, { quantity: number; unit: string }> = new Map();

    for (const item of order.items) {
      const orderQty = Number(item.quantity);

      // 1. Natural Products (Finished Goods)
      if (item.product?.productType === 'SPICES_ROOTS_PRODUCT') {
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
                { sku: item.product.sku.replace('SPICES-', 'INV-SPICES-') },
                { name: item.product.name },
                { name: { contains: item.product.name, mode: 'insensitive' } },
              ],
              isActive: true,
            },
          });
        }

        if (invItem) {
          const current = requiredQuantities.get(invItem.id) || { quantity: 0, unit: invItem.unitOfMeasure };
          current.quantity += orderQty;
          requiredQuantities.set(invItem.id, current);
        }
        continue; // Crucial: Finished goods must NEVER fall through to fresh salad recipes!
      }

      // 2. Standard Fresh Food Products (Salads, Bowls, Meals)
      if (item.product?.recipes && item.product.recipes.length > 0) {
        const recipe = item.product.recipes[0];
        for (const ing of recipe.ingredients) {
          const totalQty = Number(ing.quantityPerPortion) * orderQty;
          const current = requiredQuantities.get(ing.inventoryItemId) || { quantity: 0, unit: ing.unitOfMeasure };
          current.quantity += totalQty;
          requiredQuantities.set(ing.inventoryItemId, current);
        }
      }

      // 3. BYOS Custom Configuration Ingredients
      if (item.customConfiguration) {
        const config = item.customConfiguration as any;
        const selections = config.selections || [];
        for (const sel of selections) {
          if (sel.ingredientId) {
            const byosIng = await client.byosIngredient.findUnique({
              where: { id: sel.ingredientId },
            });
            if (byosIng && byosIng.inventoryItemId) {
              const portionQty = Number(byosIng.standardPortionQty) * orderQty;
              const current = requiredQuantities.get(byosIng.inventoryItemId) || {
                quantity: 0,
                unit: byosIng.unitOfMeasure,
              };
              current.quantity += portionQty;
              requiredQuantities.set(byosIng.inventoryItemId, current);
            }
          }
        }
      }
    }

    return requiredQuantities;
  }
}
