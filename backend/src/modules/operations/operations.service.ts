import { Injectable, NotFoundException, BadRequestException, Optional } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { InventoryService } from '../inventory/inventory.service';
import {
  assertUnitsCompatible,
  convertQuantity,
  normalizeUnit,
} from '../inventory/unit-conversion.util';
import { NotificationsService } from '../notifications/notifications.service';
import {
  UpdateKitchenConfigDto,
  GenerateBatchDto,
  UpdateBatchStatusDto,
  CreateSupplierDto,
  CreatePurchaseOrderDto,
  UpdatePurchaseOrderDto,
  ReceivePurchaseOrderDto,
  CreateDeliveryPersonnelDto,
  AssignDeliveryDto,
  UpdateDeliveryAssignmentStatusDto,
} from './operations.dto';

@Injectable()
export class OperationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly inventoryService: InventoryService,
    @Optional() private readonly notificationsService?: NotificationsService,
  ) {}

  // -------------------------------------------------------------
  // 1. KITCHEN OPERATIONS & DASHBOARD
  // -------------------------------------------------------------

  private parseDateOnly(dateStr?: string): Date {
    const clean = (dateStr || new Date().toISOString().split('T')[0]).split('T')[0];
    return new Date(`${clean}T00:00:00.000Z`);
  }

  async getKitchenDashboard(query?: { date?: string; slotId?: string }) {
    const targetDate = this.parseDateOnly(query?.date);
    const orderWhere: any = { deliveryDate: targetDate };
    const subWhere: any = {
      deliveryDate: targetDate,
      status: { in: ['SCHEDULED', 'PREPARING', 'DISPATCHED', 'DELIVERED'] },
    };
    const batchWhere: any = { batchDate: targetDate };
    if (query?.slotId && query.slotId !== 'ALL') {
      orderWhere.deliverySlotId = query.slotId;
      subWhere.deliverySlotId = query.slotId;
      batchWhere.deliverySlotId = query.slotId;
    }

    const [
      kitchen,
      orderStatusGroups,
      scheduledSubsCount,
      batches,
    ] = await Promise.all([
      this.prisma.kitchen.findFirst({ where: { isActive: true } }),
      this.prisma.order.groupBy({
        by: ['status'],
        where: orderWhere,
        _count: { _all: true },
      }),
      this.prisma.subscriptionDelivery.count({
        where: subWhere,
      }),
      this.prisma.kitchenPreparationBatch.findMany({
        where: batchWhere,
        include: { deliverySlot: true },
      }),
    ]);

    const statusCountMap = new Map<string, number>();
    let totalTodayOrders = 0;
    for (const row of orderStatusGroups) {
      statusCountMap.set(row.status, row._count._all);
      totalTodayOrders += row._count._all;
    }
    const receivedCount = statusCountMap.get('RECEIVED') ?? 0;
    const confirmedCount = statusCountMap.get('CONFIRMED') ?? 0;
    const preparingCount = statusCountMap.get('PREPARING') ?? 0;
    const readyDispatchCount = statusCountMap.get('READY_FOR_DISPATCH') ?? 0;
    const dispatchedCount = statusCountMap.get('DISPATCHED') ?? 0;
    const deliveredCount = statusCountMap.get('DELIVERED') ?? 0;

    // Aggregate live ingredient requirements and shortages across the selected batches
    const aggReqs = new Map<string, { name: string; requiredQty: number; unit: string }>();
    for (const b of batches) {
      const summary = (b.summaryJson as any) || {};
      const reqs = Array.isArray(summary.ingredientRequirements)
        ? summary.ingredientRequirements
        : [];
      for (const r of reqs) {
        const invId = (r.inventoryItemId ?? r.id ?? '').toString();
        if (!invId) continue;
        const cur = aggReqs.get(invId) || {
          name: (r.name ?? '').toString(),
          requiredQty: 0,
          unit: (r.unit ?? 'g').toString(),
        };
        cur.requiredQty = Math.round((cur.requiredQty + Number(r.requiredQty ?? 0)) * 10000) / 10000;
        aggReqs.set(invId, cur);
      }
    }

    const enrichedIngredients = await this.enrichIngredientRequirementsWithStock(aggReqs);
    const shortagesCount = enrichedIngredients.filter((i) => i.shortageQty > 0).length;

    return {
      success: true,
      data: {
        date: targetDate.toISOString().split('T')[0],
        kitchen: kitchen
          ? {
              id: kitchen.id,
              name: kitchen.name,
              code: kitchen.code,
              latitude: Number(kitchen.latitude),
              longitude: Number(kitchen.longitude),
              serviceRadiusKm: Number(kitchen.serviceRadiusKm),
              dailyCapacityOrders: kitchen.dailyCapacityOrders,
              openingTime: kitchen.openingTime,
              closingTime: kitchen.closingTime,
            }
          : null,
        metrics: {
          totalTodayOrders,
          receivedCount,
          confirmedCount,
          preparingCount,
          readyDispatchCount,
          dispatchedCount,
          deliveredCount,
          scheduledSubsCount,
          activeBatches: batches.length,
          totalMealsToPrepare: totalTodayOrders + scheduledSubsCount,
          shortagesCount,
        },
        ingredientSummary: enrichedIngredients,
      },
    };
  }

  private async enrichIngredientRequirementsWithStock(
    reqMap: Map<string, { name: string; requiredQty: number; unit: string }>,
  ) {
    const invIds = Array.from(reqMap.keys());
    if (invIds.length === 0) return [];
    const invItems = await this.prisma.inventoryItem.findMany({
      where: { id: { in: invIds } },
    });
    const invMap = new Map(invItems.map((it) => [it.id, it]));

    return invIds.map((invId) => {
      const req = reqMap.get(invId)!;
      const inv = invMap.get(invId);
      const availableStock = inv ? Number(inv.availableStock) : 0;
      const reservedStock = inv ? Number(inv.reservedStock) : 0;
      const currentStock = inv ? Number(inv.currentStock) : 0;
      const unit = inv ? inv.unitOfMeasure : req.unit;
      const requiredQty =
        inv && req.unit !== inv.unitOfMeasure
          ? convertQuantity(req.requiredQty, req.unit, inv.unitOfMeasure)
          : req.requiredQty;
      const shortageQty = Math.max(
        0,
        Math.round((requiredQty - availableStock) * 10000) / 10000,
      );
      return {
        inventoryItemId: invId,
        sku: inv?.sku ?? '',
        name: inv?.name ?? req.name,
        division: inv?.division ?? null,
        requiredQty,
        availableStock,
        reservedStock,
        currentStock,
        shortageQty,
        unit,
      };
    });
  }

  async getKitchenConfig() {
    const kitchen = await this.prisma.kitchen.findFirst({
      where: { isActive: true },
      include: {
        deliverySlots: { where: { isActive: true }, orderBy: { startTime: 'asc' } },
        deliveryZones: { where: { isActive: true } },
      },
    });
    if (!kitchen) throw new NotFoundException('Active launch kitchen not found.');
    return kitchen;
  }

  async updateKitchenConfig(dto: UpdateKitchenConfigDto, adminUserId: string) {
    const kitchen = await this.getKitchenConfig();

    const updated = await this.prisma.kitchen.update({
      where: { id: kitchen.id },
      data: {
        name: dto.name,
        serviceRadiusKm: dto.serviceRadiusKm,
        dailyCapacityOrders: dto.dailyCapacityOrders,
        openingTime: dto.openingTime,
        closingTime: dto.closingTime,
        operatingDays: dto.operatingDays ? (dto.operatingDays as any) : undefined,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_KITCHEN_CONFIGURATION',
        resourceType: 'KITCHEN',
        resourceId: kitchen.id,
        diffJson: { previous: kitchen, updated: dto } as any,
      },
    });

    return updated;
  }

  async getKitchenQueue(query?: { date?: string; slotId?: string; status?: string }) {
    const targetDate = query?.date ? new Date(query.date) : new Date();
    targetDate.setHours(0, 0, 0, 0);

    const orderWhere: any = { deliveryDate: targetDate };
    if (query?.slotId) orderWhere.deliverySlotId = query.slotId;
    if (query?.status) orderWhere.status = query.status;

    const subWhere: any = { deliveryDate: targetDate };
    if (query?.slotId) subWhere.deliverySlotId = query.slotId;
    if (query?.status) subWhere.status = query.status;

    const [orders, subscriptionDeliveries] = await Promise.all([
      this.prisma.order.findMany({
        where: orderWhere,
        include: {
          deliverySlot: true,
          deliveryAddress: true,
          items: { include: { product: true } },
        },
        orderBy: { createdAt: 'asc' },
      }),
      this.prisma.subscriptionDelivery.findMany({
        where: subWhere,
        include: {
          deliverySlot: true,
          subscription: {
            include: {
              customer: true,
              deliveryAddress: true,
              plan: true,
            },
          },
        },
        orderBy: { deliverySlot: { startTime: 'asc' } },
      }),
    ]);

    return {
      targetDate: targetDate.toISOString().split('T')[0],
      totalQueueItems: orders.length + subscriptionDeliveries.length,
      orders: orders.map((o) => ({
        type: 'STANDARD_ORDER',
        id: o.id,
        orderNumber: o.orderNumber,
        status: o.status,
        slot: o.deliverySlot.name,
        slotTime: `${o.deliverySlot.startTime} - ${o.deliverySlot.endTime}`,
        address: `${o.deliveryAddress.flatHouse}, ${o.deliveryAddress.streetLandmark}`,
        kitchenNotes: o.kitchenNotes,
        items: o.items.map((it) => ({
          name: it.itemNameSnapshot,
          quantity: Number(it.quantity),
          unit: it.unitSnapshot,
          byosSelections: (it.customConfiguration as any)?.selections || null,
        })),
      })),
      subscriptions: subscriptionDeliveries.map((sd) => ({
        type: 'SUBSCRIPTION_DELIVERY',
        id: sd.id,
        subscriptionNumber: sd.subscription.subscriptionNumber,
        status: sd.status,
        slot: sd.deliverySlot.name,
        slotTime: `${sd.deliverySlot.startTime} - ${sd.deliverySlot.endTime}`,
        customerName: sd.subscription.customer.fullName || 'Subscriber',
        address: sd.subscription.deliveryAddress
          ? `${sd.subscription.deliveryAddress.flatHouse}, ${sd.subscription.deliveryAddress.streetLandmark}`
          : 'Horamavu',
        mealSnapshot: sd.mealSnapshot,
      })),
    };
  }

  // -------------------------------------------------------------
  // 2. BATCH PREPARATION & PREPARATION SHEETS
  // -------------------------------------------------------------

  async generatePreparationBatch(dto: GenerateBatchDto, adminUserId: string) {
    const kitchen = await this.getKitchenConfig();
    const batchDate = this.parseDateOnly(dto.deliveryDate);

    const slot = await this.prisma.deliverySlot.findUnique({
      where: { id: dto.deliverySlotId },
    });
    if (!slot) throw new NotFoundException('Delivery slot not found.');

    const { batch, enrichedIngredients, totalPortions, ordersCount, subscriptionsCount } =
      await this.prisma.$transaction(async (tx) => {
        // Fetch all eligible standard orders and subscription meals for this date & slot
        const [orders, subscriptionDeliveries] = await Promise.all([
          tx.order.findMany({
            where: {
              deliveryDate: batchDate,
              deliverySlotId: slot.id,
              status: { in: ['RECEIVED', 'CONFIRMED', 'QUEUED', 'PREPARING'] },
            },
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
          }),
          tx.subscriptionDelivery.findMany({
            where: {
              deliveryDate: batchDate,
              deliverySlotId: slot.id,
              status: { in: ['SCHEDULED', 'PREPARING'] },
            },
          }),
        ]);

        const productPortions: Map<string, { name: string; portions: number }> = new Map();
        const rawIngredientReqs: Map<
          string,
          { name: string; requiredQty: number; unit: string }
        > = new Map();

        const mergeOrderReqs = (
          reqs: Map<string, { quantity: number; unit: string; ingredientNames: string[] }>,
        ) => {
          for (const [invId, req] of reqs.entries()) {
            const cur = rawIngredientReqs.get(invId) || {
              name: req.ingredientNames.join(', ') || invId,
              requiredQty: 0,
              unit: req.unit,
            };
            cur.requiredQty =
              Math.round((cur.requiredQty + req.quantity) * 10000) / 10000;
            rawIngredientReqs.set(invId, cur);
          }
        };

        // 1. Process standard orders (recipes + BYOS selections; skips SPICES_ROOTS_PRODUCT)
        for (const ord of orders) {
          for (const item of ord.items) {
            if (item.product?.productType === 'SPICES_ROOTS_PRODUCT') {
              continue;
            }
            const qty = Number(item.quantity);
            const prodName = item.itemNameSnapshot;
            const currentProd = productPortions.get(prodName) || {
              name: prodName,
              portions: 0,
            };
            currentProd.portions += qty;
            productPortions.set(prodName, currentProd);
          }

          const ordReqs = await this.inventoryService.calculateRequiredInventoryForOrder(
            ord,
            tx,
            { excludeSpicesRoots: true },
          );
          mergeOrderReqs(ordReqs);
        }

        // 2. Process subscription deliveries (recipes + BYOS selections in mealSnapshot)
        for (const sub of subscriptionDeliveries) {
          const meal = sub.mealSnapshot as any;
          const mealName = meal?.name || 'Subscription Salad Meal';
          const mealQty = Number(meal?.quantity ?? 1) || 1;
          const current = productPortions.get(mealName) || {
            name: mealName,
            portions: 0,
          };
          current.portions += mealQty;
          productPortions.set(mealName, current);

          const subReqs =
            await this.inventoryService.calculateRequiredInventoryForSubscriptionDelivery(
              sub,
              tx,
            );
          mergeOrderReqs(subReqs);
        }

        let totalPortionsCalc = 0;
        for (const prod of productPortions.values()) {
          totalPortionsCalc += prod.portions;
        }

        const invIds = Array.from(rawIngredientReqs.keys());
        const invItems =
          invIds.length > 0
            ? await tx.inventoryItem.findMany({ where: { id: { in: invIds } } })
            : [];
        const invMap = new Map(invItems.map((it) => [it.id, it]));

        const ingredientReqsList = invIds.map((invId) => {
          const req = rawIngredientReqs.get(invId)!;
          const inv = invMap.get(invId);
          const availableStock = inv ? Number(inv.availableStock) : 0;
          const reservedStock = inv ? Number(inv.reservedStock) : 0;
          const currentStock = inv ? Number(inv.currentStock) : 0;
          const unit = inv ? inv.unitOfMeasure : req.unit;
          const requiredQty =
            inv && req.unit !== inv.unitOfMeasure
              ? convertQuantity(req.requiredQty, req.unit, inv.unitOfMeasure)
              : req.requiredQty;
          const shortageQty = Math.max(
            0,
            Math.round((requiredQty - availableStock) * 10000) / 10000,
          );
          return {
            inventoryItemId: invId,
            sku: inv?.sku ?? '',
            name: inv?.name ?? req.name,
            division: inv?.division ?? null,
            requiredQty,
            availableStock,
            reservedStock,
            currentStock,
            shortageQty,
            unit,
          };
        });

        const shortagesCount = ingredientReqsList.filter((i) => i.shortageQty > 0).length;
        const existingBatch = await tx.kitchenPreparationBatch.findUnique({
          where: {
            kitchenId_deliverySlotId_batchDate: {
              kitchenId: kitchen.id,
              deliverySlotId: slot.id,
              batchDate,
            },
          },
        });

        const nextStatus =
          existingBatch && existingBatch.status !== 'CANCELLED'
            ? existingBatch.status
            : 'PLANNED';

        const summaryJson = {
          slotName: slot.name,
          slotTime: `${slot.startTime} - ${slot.endTime}`,
          ordersCount: orders.length,
          subscriptionsCount: subscriptionDeliveries.length,
          totalPortions: totalPortionsCalc,
          shortagesCount,
          productBreakdown: Array.from(productPortions.values()),
          ingredientRequirements: ingredientReqsList,
          generatedAt: new Date().toISOString(),
        };

        const upsertedBatch = await tx.kitchenPreparationBatch.upsert({
          where: {
            kitchenId_deliverySlotId_batchDate: {
              kitchenId: kitchen.id,
              deliverySlotId: slot.id,
              batchDate,
            },
          },
          update: {
            totalPortions: totalPortionsCalc,
            summaryJson,
            status: nextStatus,
          },
          create: {
            kitchenId: kitchen.id,
            deliverySlotId: slot.id,
            batchDate,
            totalPortions: totalPortionsCalc,
            summaryJson,
            status: 'PLANNED',
          },
          include: { deliverySlot: true },
        });

        // Idempotently link orders & subscription deliveries to this batch
        const orderIds = orders.map((o) => o.id);
        await tx.order.updateMany({
          where: { kitchenBatchId: upsertedBatch.id, id: { notIn: orderIds } },
          data: { kitchenBatchId: null },
        });
        if (orderIds.length > 0) {
          await tx.order.updateMany({
            where: { id: { in: orderIds } },
            data: { kitchenBatchId: upsertedBatch.id },
          });
        }

        const subIds = subscriptionDeliveries.map((s) => s.id);
        await tx.subscriptionDelivery.updateMany({
          where: { kitchenBatchId: upsertedBatch.id, id: { notIn: subIds } },
          data: { kitchenBatchId: null },
        });
        if (subIds.length > 0) {
          await tx.subscriptionDelivery.updateMany({
            where: { id: { in: subIds } },
            data: { kitchenBatchId: upsertedBatch.id },
          });
        }

        await tx.auditLog.create({
          data: {
            adminUserId,
            action: 'GENERATE_KITCHEN_PREP_BATCH',
            resourceType: 'KITCHEN_BATCH',
            resourceId: upsertedBatch.id,
            diffJson: {
              batchDate: dto.deliveryDate,
              slot: slot.name,
              totalPortions: totalPortionsCalc,
              ordersCount: orders.length,
              subscriptionsCount: subscriptionDeliveries.length,
            },
          },
        });

        return {
          batch: upsertedBatch,
          enrichedIngredients: ingredientReqsList,
          totalPortions: totalPortionsCalc,
          ordersCount: orders.length,
          subscriptionsCount: subscriptionDeliveries.length,
        };
      });

    return {
      success: true,
      message: `Kitchen preparation batch generated for ${slot.name} on ${dto.deliveryDate} (${totalPortions} portions; ${ordersCount} orders, ${subscriptionsCount} subscriptions).`,
      batch,
      ingredientRequirements: enrichedIngredients,
    };
  }

  async getPreparationBatches(query?: {
    date?: string;
    slotId?: string;
    status?: string;
  }) {
    const where: any = {};
    if (query?.date && query.date !== 'ALL') {
      where.batchDate = this.parseDateOnly(query.date);
    } else if (!query?.date) {
      where.batchDate = this.parseDateOnly();
    }
    if (query?.slotId && query.slotId !== 'ALL') {
      where.deliverySlotId = query.slotId;
    }
    if (query?.status && query.status !== 'ALL') {
      where.status = query.status;
    }

    return this.prisma.kitchenPreparationBatch.findMany({
      where,
      take: query?.date === 'ALL' ? 50 : undefined,
      include: {
        deliverySlot: true,
        kitchen: true,
        _count: { select: { orders: true, subscriptionDeliveries: true } },
      },
      orderBy: [{ batchDate: 'desc' }, { deliverySlot: { startTime: 'asc' } }],
    });
  }

  async getPreparationBatchById(id: string) {
    const batch = await this.prisma.kitchenPreparationBatch.findUnique({
      where: { id },
      include: {
        deliverySlot: true,
        kitchen: true,
        orders: {
          include: {
            deliverySlot: true,
            deliveryAddress: true,
            items: { include: { product: true } },
          },
          orderBy: { createdAt: 'asc' },
        },
        subscriptionDeliveries: {
          include: {
            deliverySlot: true,
            subscription: {
              include: {
                customer: { select: { fullName: true, phone: true } },
                plan: { select: { name: true } },
              },
            },
          },
          orderBy: { createdAt: 'asc' },
        },
      },
    });
    if (!batch) throw new NotFoundException('Preparation batch not found.');

    const summary = (batch.summaryJson as any) || {};
    const storedReqs = Array.isArray(summary.ingredientRequirements)
      ? summary.ingredientRequirements
      : [];
    const reqMap = new Map<string, { name: string; requiredQty: number; unit: string }>();
    for (const r of storedReqs) {
      const invId = (r.inventoryItemId ?? '').toString();
      if (!invId) continue;
      reqMap.set(invId, {
        name: (r.name ?? '').toString(),
        requiredQty: Number(r.requiredQty ?? 0),
        unit: (r.unit ?? 'g').toString(),
      });
    }
    const liveIngredients = await this.enrichIngredientRequirementsWithStock(reqMap);

    return {
      ...batch,
      liveIngredientRequirements: liveIngredients,
    };
  }

  async updateBatchStatus(id: string, dto: UpdateBatchStatusDto, adminUserId: string) {
    const batch = await this.prisma.kitchenPreparationBatch.findUnique({
      where: { id },
      include: {
        orders: true,
        subscriptionDeliveries: true,
      },
    });
    if (!batch) throw new NotFoundException('Preparation batch not found.');

    if (batch.status === 'COMPLETED' && dto.status !== 'COMPLETED') {
      throw new BadRequestException('Cannot change status of a COMPLETED batch.');
    }
    if (batch.status === 'CANCELLED' && dto.status !== 'CANCELLED') {
      throw new BadRequestException('Cannot change status of a CANCELLED batch.');
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      if (dto.status === 'IN_PREPARATION') {
        for (const ord of batch.orders) {
          if (ord.status === 'CANCELLED' || ord.status === 'DELIVERED') continue;
          await this.inventoryService.reserveOrderInventory(ord.id, adminUserId, tx);
          if (['RECEIVED', 'CONFIRMED', 'QUEUED'].includes(ord.status)) {
            await tx.order.update({
              where: { id: ord.id },
              data: { status: 'PREPARING' },
            });
          }
        }
        for (const sd of batch.subscriptionDeliveries) {
          if (['CANCELLED', 'SKIPPED', 'DELIVERED'].includes(sd.status)) continue;
          await this.inventoryService.reserveSubscriptionDeliveryInventory(
            sd.id,
            adminUserId,
            tx,
          );
          if (sd.status === 'SCHEDULED') {
            await tx.subscriptionDelivery.update({
              where: { id: sd.id },
              data: { status: 'PREPARING' },
            });
          }
        }
      } else if (dto.status === 'COMPLETED') {
        for (const ord of batch.orders) {
          if (ord.status === 'CANCELLED') continue;
          await this.inventoryService.consumeOrderInventory(ord.id, adminUserId, tx);
        }
        for (const sd of batch.subscriptionDeliveries) {
          if (['CANCELLED', 'SKIPPED'].includes(sd.status)) continue;
          await this.inventoryService.consumeSubscriptionDeliveryInventory(
            sd.id,
            adminUserId,
            tx,
          );
        }
      } else if (dto.status === 'CANCELLED') {
        for (const ord of batch.orders) {
          await this.inventoryService.releaseOrderInventory(
            ord.id,
            adminUserId,
            `Released due to cancelled Kitchen Batch ${batch.id}`,
            tx,
          );
        }
        for (const sd of batch.subscriptionDeliveries) {
          await this.inventoryService.releaseSubscriptionDeliveryInventory(
            sd.id,
            adminUserId,
            `Released due to cancelled Kitchen Batch ${batch.id}`,
            tx,
          );
        }
      }

      const saved = await tx.kitchenPreparationBatch.update({
        where: { id },
        data: {
          status: dto.status as any,
          notes: dto.notes ? dto.notes : batch.notes,
        },
        include: { deliverySlot: true },
      });

      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_BATCH_STATUS',
          resourceType: 'KITCHEN_BATCH',
          resourceId: id,
          diffJson: { previousStatus: batch.status, newStatus: dto.status, notes: dto.notes },
        },
      });

      return saved;
    });

    return updated;
  }

  async getDailyPrepSheet(dateStr?: string, slotId?: string) {
    const targetDate = this.parseDateOnly(dateStr);
    const cleanDate = targetDate.toISOString().split('T')[0];

    const where: any = { batchDate: targetDate };
    if (slotId && slotId !== 'ALL') where.deliverySlotId = slotId;

    const batches = await this.prisma.kitchenPreparationBatch.findMany({
      where,
      include: {
        deliverySlot: true,
        _count: { select: { orders: true, subscriptionDeliveries: true } },
      },
      orderBy: { deliverySlot: { startTime: 'asc' } },
    });

    const prepSheets = [];
    for (const b of batches) {
      const summary = (b.summaryJson as any) || {};
      const storedReqs = Array.isArray(summary.ingredientRequirements)
        ? summary.ingredientRequirements
        : [];
      const reqMap = new Map<string, { name: string; requiredQty: number; unit: string }>();
      for (const r of storedReqs) {
        const invId = (r.inventoryItemId ?? '').toString();
        if (!invId) continue;
        reqMap.set(invId, {
          name: (r.name ?? '').toString(),
          requiredQty: Number(r.requiredQty ?? 0),
          unit: (r.unit ?? 'g').toString(),
        });
      }
      const liveIngredients = await this.enrichIngredientRequirementsWithStock(reqMap);
      prepSheets.push({
        batchId: b.id,
        slotId: b.deliverySlotId,
        slotName: b.deliverySlot.name,
        slotTime: `${b.deliverySlot.startTime} - ${b.deliverySlot.endTime}`,
        status: b.status,
        totalPortions: b.totalPortions,
        ordersCount: b._count.orders || summary.ordersCount || 0,
        subscriptionsCount: b._count.subscriptionDeliveries || summary.subscriptionsCount || 0,
        preparationNotes: b.notes ?? '',
        productBreakdown: summary.productBreakdown ?? [],
        ingredientRequirements: liveIngredients,
        summary,
      });
    }

    return {
      date: cleanDate,
      batchesCount: batches.length,
      prepSheets,
    };
  }

  // -------------------------------------------------------------
  // 3. SUPPLIER AND PURCHASE ORDER MANAGEMENT
  // -------------------------------------------------------------

  async getSuppliers(query?: {
    search?: string;
    division?: string;
    isActive?: string;
  }) {
    const where: any = {};
    if (query?.isActive === 'true') where.isActive = true;
    else if (query?.isActive === 'false') where.isActive = false;

    if (query?.division && query.division !== 'ALL') {
      where.divisions = { has: query.division };
    }

    if (query?.search && query.search.trim()) {
      const s = query.search.trim();
      where.OR = [
        { name: { contains: s, mode: 'insensitive' } },
        { code: { contains: s, mode: 'insensitive' } },
        { contactPerson: { contains: s, mode: 'insensitive' } },
        { phone: { contains: s, mode: 'insensitive' } },
        { email: { contains: s, mode: 'insensitive' } },
      ];
    }

    return this.prisma.supplier.findMany({
      where,
      include: {
        _count: { select: { inventoryItems: true, purchaseOrders: true } },
      },
      orderBy: [{ isActive: 'desc' }, { name: 'asc' }],
    });
  }

  async getSupplierById(id: string) {
    const supplier = await this.prisma.supplier.findUnique({
      where: { id },
      include: {
        _count: { select: { inventoryItems: true, purchaseOrders: true } },
        purchaseOrders: {
          take: 50,
          orderBy: { createdAt: 'desc' },
          include: {
            items: { include: { inventoryItem: true } },
          },
        },
      },
    });
    if (!supplier) throw new NotFoundException('Supplier not found.');
    return supplier;
  }

  async createSupplier(dto: CreateSupplierDto, adminUserId: string) {
    const existing = await this.prisma.supplier.findUnique({ where: { code: dto.code } });
    if (existing) throw new BadRequestException(`Supplier with code ${dto.code} already exists.`);

    const sup = await this.prisma.supplier.create({
      data: {
        code: dto.code.trim(),
        name: dto.name.trim(),
        contactPerson: dto.contactPerson?.trim(),
        phone: dto.phone?.trim(),
        email: dto.email?.trim(),
        address: dto.address?.trim(),
        postalCode: dto.postalCode?.trim(),
        paymentTerms: dto.paymentTerms?.trim(),
        notes: dto.notes?.trim(),
        divisions: (dto.divisions as any) ?? [],
        isActive: dto.isActive ?? true,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_SUPPLIER',
        resourceType: 'SUPPLIER',
        resourceId: sup.id,
        diffJson: { ...dto } as any,
      },
    });

    return sup;
  }

  async updateSupplier(id: string, dto: Partial<CreateSupplierDto>, adminUserId: string) {
    const sup = await this.prisma.supplier.findUnique({ where: { id } });
    if (!sup) throw new NotFoundException('Supplier not found.');

    if (dto.code && dto.code.trim() !== sup.code) {
      const dup = await this.prisma.supplier.findUnique({ where: { code: dto.code.trim() } });
      if (dup) throw new BadRequestException(`Supplier with code ${dto.code} already exists.`);
    }

    const updated = await this.prisma.supplier.update({
      where: { id },
      data: {
        ...(dto.code !== undefined ? { code: dto.code.trim() } : {}),
        ...(dto.name !== undefined ? { name: dto.name.trim() } : {}),
        ...(dto.contactPerson !== undefined ? { contactPerson: dto.contactPerson?.trim() } : {}),
        ...(dto.phone !== undefined ? { phone: dto.phone?.trim() } : {}),
        ...(dto.email !== undefined ? { email: dto.email?.trim() } : {}),
        ...(dto.address !== undefined ? { address: dto.address?.trim() } : {}),
        ...(dto.postalCode !== undefined ? { postalCode: dto.postalCode?.trim() } : {}),
        ...(dto.paymentTerms !== undefined ? { paymentTerms: dto.paymentTerms?.trim() } : {}),
        ...(dto.notes !== undefined ? { notes: dto.notes?.trim() } : {}),
        ...(dto.divisions !== undefined ? { divisions: dto.divisions as any } : {}),
        ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_SUPPLIER',
        resourceType: 'SUPPLIER',
        resourceId: id,
        diffJson: { previous: sup, updated: dto } as any,
      },
    });

    return updated;
  }

  async getPurchaseOrders(query?: {
    status?: string;
    supplierId?: string;
    division?: string;
    search?: string;
    fromDate?: string;
    toDate?: string;
  }) {
    const where: any = {};
    if (query?.status && query.status !== 'ALL') where.status = query.status;
    if (query?.supplierId && query.supplierId !== 'ALL') where.supplierId = query.supplierId;
    if (query?.division && query.division !== 'ALL') {
      where.division = query.division === 'UNCLASSIFIED' ? null : query.division;
    }
    if (query?.search && query.search.trim()) {
      const s = query.search.trim();
      where.OR = [
        { poNumber: { contains: s, mode: 'insensitive' } },
        { supplier: { name: { contains: s, mode: 'insensitive' } } },
      ];
    }
    if (query?.fromDate || query?.toDate) {
      where.createdAt = {};
      if (query.fromDate) where.createdAt.gte = new Date(`${query.fromDate}T00:00:00.000Z`);
      if (query.toDate) where.createdAt.lte = new Date(`${query.toDate}T23:59:59.999Z`);
    }

    return this.prisma.purchaseOrder.findMany({
      where,
      include: {
        supplier: true,
        approvedBy: { select: { fullName: true, email: true } },
        items: { include: { inventoryItem: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getPurchaseOrderById(id: string) {
    const po = await this.prisma.purchaseOrder.findUnique({
      where: { id },
      include: {
        supplier: true,
        approvedBy: { select: { fullName: true, email: true } },
        items: { include: { inventoryItem: true } },
      },
    });
    if (!po) throw new NotFoundException('Purchase order not found.');
    return po;
  }

  private async preparePurchaseOrderLines(
    supplier: any,
    requestedDivision: string | undefined,
    items: Array<{
      inventoryItemId: string;
      orderedQuantity: number;
      unitOfMeasure: string;
      unitCost: number;
    }>,
  ) {
    if (!supplier.isActive) {
      throw new BadRequestException(`Supplier "${supplier.name}" is inactive.`);
    }
    if (!items || items.length === 0) {
      throw new BadRequestException('Purchase order must contain at least one item.');
    }

    const invIds = Array.from(new Set(items.map((i) => i.inventoryItemId)));
    const invItems = await this.prisma.inventoryItem.findMany({
      where: { id: { in: invIds } },
    });
    const invMap = new Map(invItems.map((it) => [it.id, it]));

    let resolvedDivision = requestedDivision;
    if (!resolvedDivision) {
      const divs = new Set(
        invItems.map((i) => i.division).filter((d): d is any => d != null),
      );
      if (divs.size === 1) {
        resolvedDivision = Array.from(divs)[0];
      }
    }
    if (!resolvedDivision) {
      throw new BadRequestException(
        'Purchase order business division (SALADOVA_FRESH or SPICES_ROOTS_PANTRY) is required.',
      );
    }

    if (
      Array.isArray(supplier.divisions) &&
      supplier.divisions.length > 0 &&
      !supplier.divisions.includes(resolvedDivision)
    ) {
      throw new BadRequestException(
        `Supplier "${supplier.name}" does not serve business division ${resolvedDivision}.`,
      );
    }

    let subtotal = 0;
    const itemsData = items.map((it) => {
      const invItem = invMap.get(it.inventoryItemId);
      if (!invItem) {
        throw new NotFoundException(
          `Inventory item with ID ${it.inventoryItemId} not found.`,
        );
      }
      if (!invItem.isActive) {
        throw new BadRequestException(`Inventory item "${invItem.name}" is inactive.`);
      }
      if (invItem.division && invItem.division !== resolvedDivision) {
        throw new BadRequestException(
          `Inventory item "${invItem.name}" (${invItem.division}) cannot be added to a ${resolvedDivision} Purchase Order.`,
        );
      }
      assertUnitsCompatible(
        it.unitOfMeasure,
        invItem.unitOfMeasure,
        `Purchase Order item "${invItem.name}"`,
      );
      const canonicalUnit = normalizeUnit(it.unitOfMeasure);
      const lineCost = Math.round(Number(it.orderedQuantity) * Number(it.unitCost) * 100) / 100;
      subtotal += lineCost;
      return {
        inventoryItemId: it.inventoryItemId,
        orderedQuantity: Number(it.orderedQuantity),
        receivedQuantity: 0,
        unitOfMeasure: canonicalUnit,
        unitCost: Number(it.unitCost),
        totalCost: lineCost,
      };
    });

    subtotal = Math.round(subtotal * 100) / 100;
    return { resolvedDivision, itemsData, subtotal };
  }

  async createPurchaseOrder(dto: CreatePurchaseOrderDto, adminUserId: string) {
    const supplier = await this.prisma.supplier.findUnique({ where: { id: dto.supplierId } });
    if (!supplier) throw new NotFoundException('Supplier not found.');

    const { resolvedDivision, itemsData, subtotal } =
      await this.preparePurchaseOrderLines(supplier, dto.division, dto.items);

    const taxAmount = Math.round(Number(dto.taxAmount ?? 0) * 100) / 100;
    const totalAmount = Math.round((subtotal + taxAmount) * 100) / 100;
    const poNumber = `PO-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    const po = await this.prisma.purchaseOrder.create({
      data: {
        poNumber,
        supplierId: supplier.id,
        division: resolvedDivision as any,
        status: 'PENDING_APPROVAL',
        subtotal,
        taxAmount,
        totalAmount,
        expectedDeliveryDate: dto.expectedDeliveryDate ? new Date(dto.expectedDeliveryDate) : null,
        notes: dto.notes,
        items: { create: itemsData },
      },
      include: {
        supplier: true,
        items: { include: { inventoryItem: true } },
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: po.id,
        diffJson: {
          poNumber,
          supplier: supplier.name,
          division: resolvedDivision,
          totalAmount,
          itemsCount: itemsData.length,
        },
      },
    });

    return po;
  }

  async updatePurchaseOrder(
    id: string,
    dto: UpdatePurchaseOrderDto,
    adminUserId: string,
  ) {
    const existing = await this.getPurchaseOrderById(id);
    if (existing.status !== 'DRAFT' && existing.status !== 'PENDING_APPROVAL') {
      throw new BadRequestException(
        `Cannot edit PO in status ${existing.status}. Only DRAFT or PENDING_APPROVAL POs can be edited.`,
      );
    }

    const nextSupplierId = dto.supplierId ?? existing.supplierId;
    const supplier = await this.prisma.supplier.findUnique({
      where: { id: nextSupplierId },
    });
    if (!supplier) throw new NotFoundException('Supplier not found.');

    const nextDivision = (dto.division ?? existing.division ?? undefined) as
      | string
      | undefined;
    const sourceItems =
      dto.items ??
      existing.items.map((it) => ({
        inventoryItemId: it.inventoryItemId,
        orderedQuantity: Number(it.orderedQuantity),
        unitOfMeasure: it.unitOfMeasure,
        unitCost: Number(it.unitCost),
      }));

    const { resolvedDivision, itemsData, subtotal } =
      await this.preparePurchaseOrderLines(supplier, nextDivision, sourceItems);

    const taxAmount = Math.round(Number(dto.taxAmount ?? existing.taxAmount) * 100) / 100;
    const totalAmount = Math.round((subtotal + taxAmount) * 100) / 100;

    const updated = await this.prisma.$transaction(async (tx) => {
      await tx.purchaseOrderItem.deleteMany({ where: { purchaseOrderId: id } });
      return tx.purchaseOrder.update({
        where: { id },
        data: {
          supplierId: supplier.id,
          division: resolvedDivision as any,
          subtotal,
          taxAmount,
          totalAmount,
          ...(dto.expectedDeliveryDate !== undefined
            ? {
                expectedDeliveryDate: dto.expectedDeliveryDate
                  ? new Date(dto.expectedDeliveryDate)
                  : null,
              }
            : {}),
          ...(dto.notes !== undefined ? { notes: dto.notes } : {}),
          items: { create: itemsData },
        },
        include: {
          supplier: true,
          approvedBy: { select: { fullName: true, email: true } },
          items: { include: { inventoryItem: true } },
        },
      });
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: existing.poNumber, totalAmount, itemsCount: itemsData.length },
      },
    });

    return updated;
  }

  async cancelPurchaseOrder(id: string, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (!['DRAFT', 'PENDING_APPROVAL', 'APPROVED', 'ORDERED'].includes(po.status)) {
      throw new BadRequestException(`Cannot cancel PO in status ${po.status}.`);
    }

    const updated = await this.prisma.purchaseOrder.update({
      where: { id },
      data: { status: 'CANCELLED' },
      include: { supplier: true, items: { include: { inventoryItem: true } } },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CANCEL_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: po.poNumber, previousStatus: po.status, status: 'CANCELLED' },
      },
    });

    return updated;
  }

  async approvePurchaseOrder(id: string, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (po.status !== 'PENDING_APPROVAL' && po.status !== 'DRAFT') {
      throw new BadRequestException(`Cannot approve PO in status ${po.status}.`);
    }

    const updated = await this.prisma.purchaseOrder.update({
      where: { id },
      data: {
        status: 'APPROVED',
        approvedById: adminUserId,
        approvedAt: new Date(),
      },
      include: { supplier: true, items: true },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'APPROVE_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: po.poNumber, status: 'APPROVED' },
      },
    });

    return updated;
  }

  async markPoOrdered(id: string, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (po.status !== 'APPROVED') {
      throw new BadRequestException(`PO must be in APPROVED state to mark as ORDERED.`);
    }

    const updated = await this.prisma.purchaseOrder.update({
      where: { id },
      data: { status: 'ORDERED' },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'ORDER_PURCHASE_ORDER',
        resourceType: 'PURCHASE_ORDER',
        resourceId: id,
        diffJson: { poNumber: po.poNumber, status: 'ORDERED' },
      },
    });

    return updated;
  }

  async receivePurchaseOrderStock(id: string, dto: ReceivePurchaseOrderDto, adminUserId: string) {
    const po = await this.getPurchaseOrderById(id);
    if (!['ORDERED', 'APPROVED', 'PARTIALLY_RECEIVED'].includes(po.status)) {
      throw new BadRequestException(`Cannot receive stock for PO in status ${po.status}.`);
    }
    if (!dto.receivedItems || dto.receivedItems.length === 0) {
      throw new BadRequestException('At least one received item is required.');
    }
    const seenIds = new Set<string>();
    for (const rec of dto.receivedItems) {
      if (seenIds.has(rec.purchaseOrderItemId)) {
        throw new BadRequestException('Duplicate purchaseOrderItemId in receiving payload.');
      }
      seenIds.add(rec.purchaseOrderItemId);
    }

    const receivedDateNote = dto.receivedDate ? ` on ${dto.receivedDate}` : '';

    // Process receiving for each received item in transaction
    await this.prisma.$transaction(async (tx) => {
      for (const rec of dto.receivedItems) {
        const poItem = await tx.purchaseOrderItem.findUnique({
          where: { id: rec.purchaseOrderItemId },
          include: { inventoryItem: true },
        });
        if (!poItem || poItem.purchaseOrderId !== po.id) {
          throw new NotFoundException(
            `Purchase order item ${rec.purchaseOrderItemId} not found on PO ${po.poNumber}.`,
          );
        }

        const ordered = Number(poItem.orderedQuantity);
        const alreadyReceived = Number(poItem.receivedQuantity);
        const remaining = Math.round((ordered - alreadyReceived) * 10000) / 10000;
        const incomingQty = Number(rec.receivedQuantity);

        if (remaining <= 0) {
          throw new BadRequestException(
            `Item "${poItem.inventoryItem.name}" is already fully received (${alreadyReceived}/${ordered} ${poItem.unitOfMeasure}).`,
          );
        }
        if (incomingQty > remaining + 0.0001) {
          throw new BadRequestException(
            `Cannot receive ${incomingQty} ${poItem.unitOfMeasure} for "${poItem.inventoryItem.name}". Only ${remaining} ${poItem.unitOfMeasure} remaining.`,
          );
        }

        const newReceivedQty = Math.round((alreadyReceived + incomingQty) * 10000) / 10000;
        await tx.purchaseOrderItem.update({
          where: { id: poItem.id },
          data: { receivedQuantity: newReceivedQty },
        });

        // Update Inventory Item Stock with unit conversion
        const receivedInItemUnit = convertQuantity(
          incomingQty,
          poItem.unitOfMeasure,
          poItem.inventoryItem.unitOfMeasure,
        );
        const currentStock = Number(poItem.inventoryItem.currentStock);
        const currentAvailable = Number(poItem.inventoryItem.availableStock);
        const currentCost = Number(poItem.inventoryItem.unitCost);
        const newStock = Math.round((currentStock + receivedInItemUnit) * 10000) / 10000;
        const newAvailable = Math.round((currentAvailable + receivedInItemUnit) * 10000) / 10000;

        // Weighted average unit cost in the inventory item's canonical unit
        const unitFactor = convertQuantity(
          1,
          poItem.unitOfMeasure,
          poItem.inventoryItem.unitOfMeasure,
        );
        const incomingUnitCostInItemUnit =
          unitFactor > 0 ? Number(poItem.unitCost) / unitFactor : Number(poItem.unitCost);
        const nextUnitCost =
          newStock > 0 && incomingUnitCostInItemUnit > 0
            ? Math.round(
                ((currentStock * currentCost + receivedInItemUnit * incomingUnitCostInItemUnit) /
                  newStock) *
                  100,
              ) / 100
            : currentCost;

        await tx.inventoryItem.update({
          where: { id: poItem.inventoryItemId },
          data: {
            currentStock: newStock,
            availableStock: newAvailable,
            unitCost: nextUnitCost,
          },
        });

        // Record STOCK_RECEIVED Movement
        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: poItem.inventoryItemId,
            movementType: 'STOCK_RECEIVED',
            quantity: receivedInItemUnit,
            unitOfMeasure: poItem.inventoryItem.unitOfMeasure,
            previousStock: currentStock,
            newStock,
            referenceType: 'PURCHASE_ORDER',
            referenceId: po.poNumber,
            reason: `Stock receipt against PO #${po.poNumber} (Supplier: ${po.supplier.name})${receivedDateNote}`,
            adminUserId,
            batchNumber: rec.batchNumber,
            expiryDate: rec.expiryDate ? new Date(rec.expiryDate) : null,
          },
        });
      }

      // Check if all items fully received
      const updatedPoItems = await tx.purchaseOrderItem.findMany({
        where: { purchaseOrderId: po.id },
      });
      const allFullyReceived = updatedPoItems.every(
        (it) => Number(it.receivedQuantity) >= Number(it.orderedQuantity),
      );
      const newPoStatus = allFullyReceived ? 'RECEIVED' : 'PARTIALLY_RECEIVED';

      await tx.purchaseOrder.update({
        where: { id: po.id },
        data: { status: newPoStatus },
      });

      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'RECEIVE_PURCHASE_ORDER_STOCK',
          resourceType: 'PURCHASE_ORDER',
          resourceId: po.id,
          diffJson: {
            poNumber: po.poNumber,
            receivedItemsCount: dto.receivedItems.length,
            newStatus: newPoStatus,
          },
        },
      });
    });

    return this.getPurchaseOrderById(id);
  }

  // -------------------------------------------------------------
  // 4. DELIVERY OPERATIONS & ASSIGNMENT
  // -------------------------------------------------------------

  async getDeliveryDashboard() {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const [
      readyOrders,
      assignedDeliveries,
      outForDelivery,
      deliveredToday,
      failedDeliveries,
      activePersonnel,
      activeAssignments,
    ] = await Promise.all([
      this.prisma.order.count({ where: { deliveryDate: today, status: 'READY_FOR_DISPATCH' } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'ASSIGNED' } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'OUT_FOR_DELIVERY' } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'DELIVERED', assignedAt: { gte: today } } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'FAILED', assignedAt: { gte: today } } }),
      this.prisma.deliveryPersonnel.count({ where: { isActive: true } }),
      this.prisma.deliveryAssignment.findMany({
        where: { status: { in: ['ASSIGNED', 'PICKED_UP', 'OUT_FOR_DELIVERY'] } },
        include: {
          deliveryPersonnel: true,
          order: { include: { customer: true, deliveryAddress: true, deliverySlot: true } },
          subscriptionDelivery: {
            include: {
              subscription: { include: { customer: true, deliveryAddress: true } },
              deliverySlot: true,
            },
          },
        },
        orderBy: { assignedAt: 'desc' },
        take: 20,
      }),
    ]);

    return {
      metrics: {
        readyOrders,
        assignedDeliveries,
        outForDelivery,
        deliveredToday,
        failedDeliveries,
        activePersonnel,
      },
      activeAssignments,
    };
  }

  async getPersonnel() {
    return this.prisma.deliveryPersonnel.findMany({
      where: { isActive: true },
      include: {
        assignments: {
          where: { status: { in: ['ASSIGNED', 'PICKED_UP', 'OUT_FOR_DELIVERY'] } },
        },
      },
      orderBy: { name: 'asc' },
    });
  }

  async createPersonnel(dto: CreateDeliveryPersonnelDto, adminUserId: string) {
    const existing = await this.prisma.deliveryPersonnel.findUnique({
      where: { agentId: dto.agentId },
    });
    if (existing) throw new BadRequestException(`Delivery agent ID ${dto.agentId} already exists.`);

    const agent = await this.prisma.deliveryPersonnel.create({ data: dto });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_DELIVERY_PERSONNEL',
        resourceType: 'DELIVERY_PERSONNEL',
        resourceId: agent.id,
        diffJson: { ...dto } as any,
      },
    });

    return agent;
  }

  async updatePersonnel(id: string, dto: Partial<CreateDeliveryPersonnelDto>, adminUserId: string) {
    const agent = await this.prisma.deliveryPersonnel.findUnique({ where: { id } });
    if (!agent) throw new NotFoundException('Delivery agent not found.');

    const updated = await this.prisma.deliveryPersonnel.update({
      where: { id },
      data: dto,
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_DELIVERY_PERSONNEL',
        resourceType: 'DELIVERY_PERSONNEL',
        resourceId: id,
        diffJson: { previous: agent, updated: dto } as any,
      },
    });

    return updated;
  }

  async assignDelivery(dto: AssignDeliveryDto, adminUserId: string) {
    if (!dto.orderId && !dto.subscriptionDeliveryId) {
      throw new BadRequestException('Either orderId or subscriptionDeliveryId is required.');
    }

    const agent = await this.prisma.deliveryPersonnel.findUnique({
      where: { id: dto.deliveryPersonnelId },
    });
    if (!agent || !agent.isActive) throw new NotFoundException('Delivery agent not found or inactive.');

    const [assignment] = await this.prisma.$transaction([
      this.prisma.deliveryAssignment.create({
        data: {
          orderId: dto.orderId,
          subscriptionDeliveryId: dto.subscriptionDeliveryId,
          deliveryPersonnelId: agent.id,
          assignedById: adminUserId,
          status: 'ASSIGNED',
          deliveryNotes: dto.deliveryNotes,
        },
        include: { deliveryPersonnel: true, order: true },
      }),
      this.prisma.deliveryPersonnel.update({
        where: { id: agent.id },
        data: { currentDeliveriesCount: { increment: 1 } },
      }),
    ]);

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'ASSIGN_DELIVERY',
        resourceType: 'DELIVERY_ASSIGNMENT',
        resourceId: assignment.id,
        diffJson: { agent: agent.name, orderId: dto.orderId, subDeliveryId: dto.subscriptionDeliveryId },
      },
    });

    return {
      success: true,
      message: `Delivery successfully assigned to ${agent.name} (${agent.agentId}).`,
      assignment,
    };
  }

  async updateDeliveryAssignmentStatus(
    id: string,
    dto: UpdateDeliveryAssignmentStatusDto,
    adminUserId: string,
  ) {
    const now = new Date();

    const transitionResult = await this.prisma.$transaction(async (tx) => {
      // 1. Fetch initial assignment details within tx
      const assignmentRow = await tx.deliveryAssignment.findUnique({
        where: { id },
        include: { deliveryPersonnel: true },
      });
      if (!assignmentRow) {
        throw new NotFoundException('Delivery assignment not found.');
      }

      // 2. Lock Order row FIRST (if order-backed) to enforce global lock hierarchy:
      // Orders -> DeliveryAssignments -> InventoryItems
      let lockedOrder: any = null;
      if (assignmentRow.orderId) {
        const lockedOrders = await tx.$queryRaw<Array<{
          id: string;
          order_number: string;
          status: string;
          customer_id: string;
          delivery_slot_id: string;
          total_amount: any;
          delivery_date: Date;
          consumed_inventory_at: Date | null;
        }>>`
          SELECT id, order_number, status, customer_id, delivery_slot_id, total_amount, delivery_date, consumed_inventory_at
          FROM orders
          WHERE id = ${assignmentRow.orderId}::uuid
          FOR UPDATE
        `;

        if (!lockedOrders || lockedOrders.length === 0) {
          throw new NotFoundException(`Associated order with ID ${assignmentRow.orderId} not found.`);
        }
        lockedOrder = lockedOrders[0];

        // Validate Order state transitions:
        // A. Prevent delivering or dispatching an already CANCELLED order
        if (lockedOrder.status === 'CANCELLED') {
          throw new BadRequestException(
            `Cannot update delivery status for cancelled Order #${lockedOrder.order_number}.`,
          );
        }
      }

      // 3. Lock DeliveryAssignment row
      const lockedAssignments = await tx.$queryRaw<Array<{
        id: string;
        status: string;
        delivery_personnel_id: string;
      }>>`
        SELECT id, status, delivery_personnel_id
        FROM delivery_assignments
        WHERE id = ${id}::uuid
        FOR UPDATE
      `;

      const previousAssignmentStatus = lockedAssignments && lockedAssignments.length > 0
        ? lockedAssignments[0].status
        : assignmentRow.status;

      // 4. Validate DeliveryAssignment state transitions
      if (previousAssignmentStatus === 'DELIVERED' && dto.status !== 'DELIVERED') {
        throw new BadRequestException(
          `Cannot change status of already DELIVERED assignment ${id}.`,
        );
      }
      if (previousAssignmentStatus === 'FAILED' && dto.status !== 'FAILED') {
        throw new BadRequestException(
          `Cannot change status of FAILED delivery assignment ${id}.`,
        );
      }

      // 5. Build DeliveryAssignment update payload
      const updateData: any = { status: dto.status as any };
      if (dto.failureReason) updateData.failureReason = dto.failureReason;
      if (dto.deliveryNotes) updateData.deliveryNotes = dto.deliveryNotes;

      if (dto.status === 'PICKED_UP') updateData.pickedUpAt = now;
      else if (dto.status === 'DELIVERED') updateData.deliveredAt = now;
      else if (dto.status === 'FAILED') updateData.failedAt = now;

      const updatedAssignment = await tx.deliveryAssignment.update({
        where: { id },
        data: updateData,
        include: {
          deliveryPersonnel: true,
          order: { include: { customer: true, deliverySlot: true } },
          subscriptionDelivery: { include: { subscription: { include: { customer: true } }, deliverySlot: true } },
        },
      });

      // 6. Atomically consume inventory within `tx` if DELIVERED and order-backed
      if (assignmentRow.orderId && dto.status === 'DELIVERED') {
        await this.inventoryService.consumeOrderInventory(assignmentRow.orderId, adminUserId, tx);
      }

      // 7. Synchronize Order Status atomically within `tx`
      if (assignmentRow.orderId) {
        if (dto.status === 'OUT_FOR_DELIVERY') {
          await tx.order.update({
            where: { id: assignmentRow.orderId },
            data: { status: 'DISPATCHED' },
          });
        } else if (dto.status === 'DELIVERED') {
          await tx.order.update({
            where: { id: assignmentRow.orderId },
            data: { status: 'DELIVERED' },
          });
        }
      }

      // 8. Synchronize Subscription Delivery Status if applicable
      if (assignmentRow.subscriptionDeliveryId) {
        if (dto.status === 'OUT_FOR_DELIVERY') {
          await tx.subscriptionDelivery.update({
            where: { id: assignmentRow.subscriptionDeliveryId },
            data: { status: 'DISPATCHED' },
          });
        } else if (dto.status === 'DELIVERED') {
          await tx.subscriptionDelivery.update({
            where: { id: assignmentRow.subscriptionDeliveryId },
            data: { status: 'DELIVERED' },
          });
        }
      }

      // 9. If finished (DELIVERED, FAILED, RETURNED), decrement personnel currentDeliveriesCount
      const isTerminal = ['DELIVERED', 'FAILED', 'RETURNED'].includes(dto.status);
      const wasTerminal = ['DELIVERED', 'FAILED', 'RETURNED'].includes(previousAssignmentStatus);
      if (isTerminal && !wasTerminal) {
        await tx.deliveryPersonnel.update({
          where: { id: assignmentRow.deliveryPersonnelId },
          data: {
            currentDeliveriesCount: Math.max(0, assignmentRow.deliveryPersonnel.currentDeliveriesCount - 1),
          },
        });
      }

      // 10. Audit log within the atomic transaction
      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_DELIVERY_STATUS',
          resourceType: 'DELIVERY_ASSIGNMENT',
          resourceId: id,
          diffJson: {
            previousStatus: previousAssignmentStatus,
            newStatus: dto.status,
            agent: assignmentRow.deliveryPersonnel.name,
            reason: dto.failureReason,
            orderId: assignmentRow.orderId,
            subDeliveryId: assignmentRow.subscriptionDeliveryId,
          },
        },
      });

      return {
        previousAssignmentStatus,
        updatedAssignment,
        lockedOrder,
        agentName: assignmentRow.deliveryPersonnel.name,
        agentPhone: assignmentRow.deliveryPersonnel.phone,
      };
    });

    // 11. Post-Commit Operations: Notifications strictly outside the transaction
    if (this.notificationsService && transitionResult.lockedOrder && transitionResult.updatedAssignment.order) {
      const order = transitionResult.updatedAssignment.order;
      if (dto.status === 'OUT_FOR_DELIVERY') {
        await this.notificationsService.dispatchNotification(
          'ORDER_DISPATCHED',
          {
            orderNumber: order.orderNumber,
            customerName: order.customer.fullName || 'Valued Customer',
            customerPhone: order.customer.phone,
            totalAmount: Number(order.totalAmount),
            deliveryDate: order.deliveryDate.toISOString().split('T')[0],
            slotName: order.deliverySlot.name,
            agentName: transitionResult.agentName,
            agentPhone: transitionResult.agentPhone,
            status: 'DISPATCHED',
          },
          order.customerId,
          order.customer.phone,
        );
      } else if (dto.status === 'DELIVERED') {
        await this.notificationsService.dispatchNotification(
          'ORDER_DELIVERED',
          {
            orderNumber: order.orderNumber,
            customerName: order.customer.fullName || 'Valued Customer',
            customerPhone: order.customer.phone,
            totalAmount: Number(order.totalAmount),
            deliveryDate: order.deliveryDate.toISOString().split('T')[0],
            slotName: order.deliverySlot.name,
            agentName: transitionResult.agentName,
            agentPhone: transitionResult.agentPhone,
            status: 'DELIVERED',
          },
          order.customerId,
          order.customer.phone,
        );
      }
    }

    return {
      success: true,
      message: `Delivery assignment status updated to ${dto.status}.`,
      assignment: transitionResult.updatedAssignment,
    };
  }
}
