import { Injectable, NotFoundException, BadRequestException, Optional } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { InventoryService } from '../inventory/inventory.service';
import { NotificationsService } from '../notifications/notifications.service';
import {
  UpdateKitchenConfigDto,
  GenerateBatchDto,
  UpdateBatchStatusDto,
  CreateSupplierDto,
  CreatePurchaseOrderDto,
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

  async getKitchenDashboard() {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const [
      kitchen,
      totalTodayOrders,
      receivedCount,
      confirmedCount,
      preparingCount,
      readyDispatchCount,
      dispatchedCount,
      deliveredCount,
      scheduledSubsCount,
      batchesCount,
    ] = await Promise.all([
      this.prisma.kitchen.findFirst({ where: { isActive: true } }),
      this.prisma.order.count({ where: { deliveryDate: today } }),
      this.prisma.order.count({ where: { deliveryDate: today, status: 'RECEIVED' } }),
      this.prisma.order.count({ where: { deliveryDate: today, status: 'CONFIRMED' } }),
      this.prisma.order.count({ where: { deliveryDate: today, status: 'PREPARING' } }),
      this.prisma.order.count({ where: { deliveryDate: today, status: 'READY_FOR_DISPATCH' } }),
      this.prisma.order.count({ where: { deliveryDate: today, status: 'DISPATCHED' } }),
      this.prisma.order.count({ where: { deliveryDate: today, status: 'DELIVERED' } }),
      this.prisma.subscriptionDelivery.count({
        where: { deliveryDate: today, status: { in: ['SCHEDULED', 'PREPARING'] } },
      }),
      this.prisma.kitchenPreparationBatch.count({ where: { batchDate: today } }),
    ]);

    return {
      success: true,
      data: {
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
          activeBatches: batchesCount,
          totalMealsToPrepare: totalTodayOrders + scheduledSubsCount,
        },
      },
    };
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
    const batchDate = new Date(`${dto.deliveryDate.split('T')[0]}T00:00:00.000Z`);

    const slot = await this.prisma.deliverySlot.findUnique({
      where: { id: dto.deliverySlotId },
    });
    if (!slot) throw new NotFoundException('Delivery slot not found.');

    // Fetch all standard orders and subscription meals for this slot
    const [orders, subscriptionDeliveries] = await Promise.all([
      this.prisma.order.findMany({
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
      this.prisma.subscriptionDelivery.findMany({
        where: {
          deliveryDate: batchDate,
          deliverySlotId: slot.id,
          status: { in: ['SCHEDULED', 'PREPARING'] },
        },
      }),
    ]);

    const productPortions: Map<string, { name: string; portions: number }> = new Map();
    const ingredientRequirements: Map<string, { name: string; requiredQty: number; unit: string }> = new Map();

    // 1. Process standard orders
    for (const ord of orders) {
      for (const item of ord.items) {
        // Exclude Natural Products (finished goods) from kitchen cooking & preparation calculations
        if (item.product?.productType === 'SPICES_ROOTS_PRODUCT') {
          continue;
        }

        const qty = Number(item.quantity);
        const prodName = item.itemNameSnapshot;
        const currentProd = productPortions.get(prodName) || { name: prodName, portions: 0 };
        currentProd.portions += qty;
        productPortions.set(prodName, currentProd);

        if (item.product?.recipes && item.product.recipes.length > 0) {
          const recipe = item.product.recipes[0];
          for (const ing of recipe.ingredients) {
            const ingTotal = Number(ing.quantityPerPortion) * qty;
            const currentIng = ingredientRequirements.get(ing.inventoryItemId) || {
              name: ing.inventoryItem.name,
              requiredQty: 0,
              unit: ing.unitOfMeasure,
            };
            currentIng.requiredQty += ingTotal;
            ingredientRequirements.set(ing.inventoryItemId, currentIng);
          }
        }
      }
    }

    // 2. Process subscription deliveries
    for (const sub of subscriptionDeliveries) {
      const meal = sub.mealSnapshot as any;
      const mealName = meal?.name || 'Subscription Salad Meal';
      const current = productPortions.get(mealName) || { name: mealName, portions: 0 };
      current.portions += 1;
      productPortions.set(mealName, current);
    }

    let totalPortions = 0;
    for (const prod of productPortions.values()) {
      totalPortions += prod.portions;
    }
    const summaryJson = {
      slotName: slot.name,
      slotTime: `${slot.startTime} - ${slot.endTime}`,
      totalPortions,
      productBreakdown: Array.from(productPortions.values()),
      ingredientRequirements: Array.from(ingredientRequirements.values()),
      generatedAt: new Date().toISOString(),
    };

    const batch = await this.prisma.kitchenPreparationBatch.upsert({
      where: {
        kitchenId_deliverySlotId_batchDate: {
          kitchenId: kitchen.id,
          deliverySlotId: slot.id,
          batchDate,
        },
      },
      update: {
        totalPortions,
        summaryJson,
        status: 'PLANNED',
      },
      create: {
        kitchenId: kitchen.id,
        deliverySlotId: slot.id,
        batchDate,
        totalPortions,
        summaryJson,
        status: 'PLANNED',
      },
      include: { deliverySlot: true },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'GENERATE_KITCHEN_PREP_BATCH',
        resourceType: 'KITCHEN_BATCH',
        resourceId: batch.id,
        diffJson: { batchDate: dto.deliveryDate, slot: slot.name, totalPortions },
      },
    });

    return {
      success: true,
      message: `Kitchen preparation batch generated for ${slot.name} on ${dto.deliveryDate} (${totalPortions} portions).`,
      batch,
    };
  }

  async getPreparationBatches(dateStr?: string) {
    const cleanDate = (dateStr || new Date().toISOString().split('T')[0]).split('T')[0];
    const targetDate = new Date(`${cleanDate}T00:00:00.000Z`);

    return this.prisma.kitchenPreparationBatch.findMany({
      where: { batchDate: targetDate },
      include: { deliverySlot: true, kitchen: true },
      orderBy: { deliverySlot: { startTime: 'asc' } },
    });
  }

  async updateBatchStatus(id: string, dto: UpdateBatchStatusDto, adminUserId: string) {
    const batch = await this.prisma.kitchenPreparationBatch.findUnique({
      where: { id },
    });
    if (!batch) throw new NotFoundException('Preparation batch not found.');

    const updated = await this.prisma.kitchenPreparationBatch.update({
      where: { id },
      data: {
        status: dto.status as any,
        notes: dto.notes ? dto.notes : batch.notes,
      },
      include: { deliverySlot: true },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_BATCH_STATUS',
        resourceType: 'KITCHEN_BATCH',
        resourceId: id,
        diffJson: { previousStatus: batch.status, newStatus: dto.status, notes: dto.notes },
      },
    });

    return updated;
  }

  async getDailyPrepSheet(dateStr: string, slotId?: string) {
    const cleanDate = dateStr.split('T')[0];
    const targetDate = new Date(`${cleanDate}T00:00:00.000Z`);

    const where: any = { batchDate: targetDate };
    if (slotId) where.deliverySlotId = slotId;

    const batches = await this.prisma.kitchenPreparationBatch.findMany({
      where,
      include: { deliverySlot: true },
    });

    return {
      date: dateStr,
      batchesCount: batches.length,
      prepSheets: batches.map((b) => ({
        batchId: b.id,
        slotName: b.deliverySlot.name,
        slotTime: `${b.deliverySlot.startTime} - ${b.deliverySlot.endTime}`,
        status: b.status,
        totalPortions: b.totalPortions,
        summary: b.summaryJson,
      })),
    };
  }

  // -------------------------------------------------------------
  // 3. SUPPLIER AND PURCHASE ORDER MANAGEMENT
  // -------------------------------------------------------------

  async getSuppliers() {
    return this.prisma.supplier.findMany({
      where: { isActive: true },
      include: {
        _count: { select: { inventoryItems: true, purchaseOrders: true } },
      },
      orderBy: { name: 'asc' },
    });
  }

  async createSupplier(dto: CreateSupplierDto, adminUserId: string) {
    const existing = await this.prisma.supplier.findUnique({ where: { code: dto.code } });
    if (existing) throw new BadRequestException(`Supplier with code ${dto.code} already exists.`);

    const sup = await this.prisma.supplier.create({ data: dto });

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

    const updated = await this.prisma.supplier.update({
      where: { id },
      data: dto,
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

  async getPurchaseOrders(status?: string) {
    const where: any = {};
    if (status) where.status = status;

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

  async createPurchaseOrder(dto: CreatePurchaseOrderDto, adminUserId: string) {
    const supplier = await this.prisma.supplier.findUnique({ where: { id: dto.supplierId } });
    if (!supplier) throw new NotFoundException('Supplier not found.');

    let subtotal = 0;
    const itemsData = dto.items.map((it) => {
      const lineCost = Number(it.orderedQuantity) * Number(it.unitCost);
      subtotal += lineCost;
      return {
        inventoryItemId: it.inventoryItemId,
        orderedQuantity: it.orderedQuantity,
        receivedQuantity: 0,
        unitOfMeasure: it.unitOfMeasure,
        unitCost: it.unitCost,
        totalCost: lineCost,
      };
    });

    const taxAmount = dto.taxAmount ?? 0;
    const totalAmount = subtotal + taxAmount;
    const poNumber = `PO-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    const po = await this.prisma.purchaseOrder.create({
      data: {
        poNumber,
        supplierId: supplier.id,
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
        diffJson: { poNumber, supplier: supplier.name, totalAmount, itemsCount: itemsData.length },
      },
    });

    return po;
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

    // Process receiving for each received item in transaction
    await this.prisma.$transaction(async (tx) => {
      for (const rec of dto.receivedItems) {
        const poItem = await tx.purchaseOrderItem.findUnique({
          where: { id: rec.purchaseOrderItemId },
          include: { inventoryItem: true },
        });
        if (!poItem) continue;

        const newReceivedQty = Number(poItem.receivedQuantity) + Number(rec.receivedQuantity);
        await tx.purchaseOrderItem.update({
          where: { id: poItem.id },
          data: { receivedQuantity: newReceivedQty },
        });

        // Update Inventory Item Stock
        const currentStock = Number(poItem.inventoryItem.currentStock);
        const currentAvailable = Number(poItem.inventoryItem.availableStock);
        const newStock = currentStock + Number(rec.receivedQuantity);
        const newAvailable = currentAvailable + Number(rec.receivedQuantity);

        await tx.inventoryItem.update({
          where: { id: poItem.inventoryItemId },
          data: {
            currentStock: newStock,
            availableStock: newAvailable,
          },
        });

        // Record STOCK_RECEIVED Movement
        await tx.inventoryMovement.create({
          data: {
            inventoryItemId: poItem.inventoryItemId,
            movementType: 'STOCK_RECEIVED',
            quantity: rec.receivedQuantity,
            unitOfMeasure: poItem.unitOfMeasure,
            previousStock: currentStock,
            newStock,
            referenceType: 'PURCHASE_ORDER',
            referenceId: po.poNumber,
            reason: `Stock receipt against PO #${po.poNumber}`,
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
    ] = await Promise.all([
      this.prisma.order.count({ where: { deliveryDate: today, status: 'READY_FOR_DISPATCH' } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'ASSIGNED' } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'OUT_FOR_DELIVERY' } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'DELIVERED', assignedAt: { gte: today } } }),
      this.prisma.deliveryAssignment.count({ where: { status: 'FAILED', assignedAt: { gte: today } } }),
      this.prisma.deliveryPersonnel.count({ where: { isActive: true } }),
    ]);

    const activeAssignments = await this.prisma.deliveryAssignment.findMany({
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
    });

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
