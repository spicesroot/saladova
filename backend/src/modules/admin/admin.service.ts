import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { InventoryService } from '../inventory/inventory.service';
import { NotificationsService } from '../notifications/notifications.service';
import { OperationsService } from '../operations/operations.service';
import { DeliveryService } from '../delivery/delivery.service';
import { ReportsService } from '../reports/reports.service';
import {
  UpdateOrderStatusDto,
  CreateAdminUserDto,
  UpdateRolePermissionsDto,
  QueryAdminOrdersDto,
} from './admin.dto';
import { normalizeIndianMobile } from '../auth/sms.provider';
import { canonicalizeAdminRole } from '../../common/guards/admin-rbac.guard';

@Injectable()
export class AdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly inventoryService: InventoryService,
    private readonly notificationsService: NotificationsService,
    private readonly operationsService: OperationsService,
    private readonly deliveryService: DeliveryService,
    private readonly reportsService: ReportsService,
  ) {}

  async getDashboardSummary(isOwnerAdmin: boolean) {
    const errors: Array<{ panel: string; message: string }> = [];

    const safePanel = async <T>(
      panel: string,
      fn: () => Promise<T>,
    ): Promise<T | null> => {
      try {
        return await fn();
      } catch (err: any) {
        errors.push({
          panel,
          message: err?.message ? String(err.message) : 'Panel unavailable',
        });
        return null;
      }
    };

    const today = new Date();
    today.setHours(0, 0, 0, 0);

    // Fetch shared datasets once (exact same filters) instead of repeating across panels
    const [
      sharedInventoryItems,
      sharedOrderMetrics,
      kitchenPanel,
      salesReport,
    ] = await Promise.all([
      safePanel('Inventory', () =>
        this.prisma.inventoryItem.findMany({
          where: { isActive: true },
          include: { supplier: true },
          orderBy: { name: 'asc' },
        }),
      ),
      safePanel('Operations Metrics', async () => {
        const [
          totalOrdersToday,
          totalCustomers,
          totalProducts,
          revenueResult,
        ] = await Promise.all([
          this.prisma.order.count({ where: { createdAt: { gte: today } } }),
          this.prisma.customer.count({ where: { isActive: true } }),
          this.prisma.product.count({ where: { isActive: true } }),
          this.prisma.order.aggregate({
            _sum: { totalAmount: true },
            where: { paymentStatus: 'PAID', createdAt: { gte: today } },
          }),
        ]);
        const dailyRevenue = Number(revenueResult._sum.totalAmount ?? 0);
        return {
          totalOrdersToday,
          dailyRevenue: parseFloat(dailyRevenue.toFixed(2)),
          activeSubscriptions: 0,
          totalCustomers,
          totalProducts,
        };
      }),
      safePanel('Order Status Summary', async () => {
        const orderStatusGroups = await this.prisma.order.groupBy({
          by: ['status'],
          where: { createdAt: { gte: today } },
          _count: { _all: true },
        });
        const statusCountMap = new Map<string, number>();
        let totalTodayOrders = 0;
        for (const row of orderStatusGroups) {
          statusCountMap.set(row.status, row._count._all);
          totalTodayOrders += row._count._all;
        }
        return {
          kitchen: null,
          totalTodayOrders,
          receivedCount: statusCountMap.get('RECEIVED') ?? 0,
          confirmedCount: statusCountMap.get('CONFIRMED') ?? 0,
          preparingCount: statusCountMap.get('PREPARING') ?? 0,
          readyDispatchCount: statusCountMap.get('READY_FOR_DISPATCH') ?? 0,
          dispatchedCount: statusCountMap.get('DISPATCHED') ?? 0,
          deliveredCount: statusCountMap.get('DELIVERED') ?? 0,
          activeBatches: 0,
        };
      }),
      isOwnerAdmin
        ? safePanel('Today Sales Report', () =>
            this.reportsService.getSalesReports({ range: 'today' }),
          )
        : Promise.resolve(null),
    ]);

    // Derive Inventory Valuation + Low Stock Alerts from the single shared inventory fetch
    let inventoryValuation: Record<string, any> | null = null;
    let lowStockAlerts: any[] | null = null;
    let totalAlertCount = 0;
    if (sharedInventoryItems) {
      let totalValuation = 0;
      let lowStockCount = 0;
      let outOfStockCount = 0;
      const lowItems: any[] = [];
      for (const item of sharedInventoryItems) {
        const currentStock = Number(item.currentStock);
        const unitCost = Number(item.unitCost);
        const available = Number(item.availableStock);
        const reorder = Number(item.reorderLevel);
        totalValuation += currentStock * unitCost;
        if (available <= 0) {
          outOfStockCount++;
          lowItems.push(item);
        } else if (available <= reorder) {
          lowStockCount++;
          lowItems.push(item);
        }
      }
      totalAlertCount = lowItems.length;
      inventoryValuation = {
        totalItems: sharedInventoryItems.length,
        totalValuation: parseFloat(totalValuation.toFixed(2)),
        lowStockCount,
        outOfStockCount,
      };
      lowStockAlerts = lowItems;
    }

    const adminMetrics = sharedOrderMetrics
      ? {
          ...sharedOrderMetrics,
          lowStockCount: totalAlertCount,
          scheduledDeliveriesToday: 0,
          timestamp: new Date().toISOString(),
        }
      : null;

    const kitchenDashboard = kitchenPanel
      ? {
          kitchen: null,
          metrics: {
            totalTodayOrders: kitchenPanel.totalTodayOrders,
            receivedCount: kitchenPanel.receivedCount,
            confirmedCount: kitchenPanel.confirmedCount,
            preparingCount: kitchenPanel.preparingCount,
            readyDispatchCount: kitchenPanel.readyDispatchCount,
            dispatchedCount: kitchenPanel.dispatchedCount,
            deliveredCount: kitchenPanel.deliveredCount,
            scheduledSubsCount: 0,
            activeBatches: 0,
            totalMealsToPrepare: kitchenPanel.totalTodayOrders,
          },
        }
      : null;

    return {
      success: true,
      data: {
        kitchenDashboard,
        adminMetrics,
        inventoryValuation,
        lowStockAlerts,
        deliveryDashboard: null,
        subscriptionDashboard: null,
        salesReport: (salesReport as any)?.data ?? salesReport ?? null,
        errors,
        timestamp: new Date().toISOString(),
      },
    };
  }

  async getDashboardMetrics() {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const [
      totalOrdersToday,
      totalCustomers,
      totalProducts,
      lowStockCount,
      revenueResult,
    ] = await Promise.all([
      this.prisma.order.count({
        where: { createdAt: { gte: today } },
      }),
      this.prisma.customer.count({
        where: { isActive: true },
      }),
      this.prisma.product.count({
        where: { isActive: true },
      }),
      this.prisma.inventoryItem.count({
        where: {
          isActive: true,
          availableStock: { lte: this.prisma.inventoryItem.fields.reorderLevel },
        },
      }),
      this.prisma.order.aggregate({
        _sum: { totalAmount: true },
        where: {
          paymentStatus: 'PAID',
          createdAt: { gte: today },
        },
      }),
    ]);

    const dailyRevenue = Number(revenueResult._sum.totalAmount ?? 0);

    return {
      success: true,
      data: {
        totalOrdersToday,
        dailyRevenue: parseFloat(dailyRevenue.toFixed(2)),
        activeSubscriptions: 0,
        totalCustomers,
        totalProducts,
        lowStockCount,
        scheduledDeliveriesToday: 0,
        timestamp: new Date().toISOString(),
      },
    };
  }

  // -------------------------------------------------------------
  // ORDERS MANAGEMENT
  // -------------------------------------------------------------

  async getAllOrders(query?: QueryAdminOrdersDto) {
    const page = Math.max(1, Number(query?.page || 1));
    const limit = Math.min(100, Math.max(1, Number(query?.limit || 20)));
    const skip = (page - 1) * limit;

    const where: any = {};
    if (query?.status) where.status = query.status;
    if (query?.paymentStatus) where.paymentStatus = query.paymentStatus;
    if (query?.date) {
      const d = new Date(query.date);
      d.setHours(0, 0, 0, 0);
      where.deliveryDate = d;
    }
    if (query?.search) {
      const s = query.search.trim();
      where.OR = [
        { orderNumber: { contains: s, mode: 'insensitive' } },
        { customer: { phone: { contains: s } } },
        { customer: { fullName: { contains: s, mode: 'insensitive' } } },
      ];
    }

    const [total, orders] = await Promise.all([
      this.prisma.order.count({ where }),
      this.prisma.order.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        select: {
          id: true,
          orderNumber: true,
          status: true,
          shipmentStatus: true,
          courierName: true,
          trackingNumber: true,
          trackingUrl: true,
          returnStatus: true,
          paymentStatus: true,
          paymentMethod: true,
          totalAmount: true,
          deliveryDate: true,
          createdAt: true,
          customer: { select: { fullName: true, phone: true } },
          _count: { select: { items: true } },
        },
      }),
    ]);

    return {
      success: true,
      data: {
        total,
        page,
        limit,
        totalPages: Math.ceil(total / limit),
        orders: orders.map((o) => ({
          id: o.id,
          orderNumber: o.orderNumber,
          customerName: o.customer.fullName || 'Valued Customer',
          customerPhone: o.customer.phone,
          status: o.status,
          shipmentStatus: o.shipmentStatus,
          courierName: o.courierName,
          trackingNumber: o.trackingNumber,
          trackingUrl: o.trackingUrl,
          returnStatus: o.returnStatus,
          paymentStatus: o.paymentStatus,
          paymentMethod: o.paymentMethod,
          totalAmount: Number(o.totalAmount),
          deliveryDate: o.deliveryDate ? o.deliveryDate.toISOString().split('T')[0] : null,
          deliverySlot: 'Standard Shipping',
          itemsCount: o._count.items,
          assignedAgent: null,
          createdAt: o.createdAt,
        })),
      },
    };
  }

  async getOrderById(orderId: string) {
    const order = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: {
        customer: true,
        shippingZone: true,
        deliveryAddress: true,
        items: { include: { product: true } },
      },
    });

    if (!order) throw new NotFoundException(`Order with ID ${orderId} not found.`);
    return { success: true, data: order };
  }

  async updateOrderStatus(orderId: string, dto: UpdateOrderStatusDto, adminUserId: string) {
    // Execute status transition, inventory operations, and movements in ONE atomic transaction
    const transitionResult = await this.prisma.$transaction(async (tx) => {
      // 1. Concurrency Protection: Lock Order row exclusively in PostgreSQL
      const lockedOrders = await tx.$queryRaw<Array<{
        id: string;
        order_number: string;
        status: string;
        customer_id: string;
        total_amount: any;
        delivery_date: Date;
        allocated_inventory_at: Date | null;
        consumed_inventory_at: Date | null;
      }>>`
        SELECT id, order_number, status, customer_id, total_amount, delivery_date, allocated_inventory_at, consumed_inventory_at
        FROM orders
        WHERE id = ${orderId}::uuid
        FOR UPDATE
      `;

      if (!lockedOrders || lockedOrders.length === 0) {
        throw new NotFoundException(`Order with ID ${orderId} not found.`);
      }

      const orderRow = lockedOrders[0];
      const previousStatus = orderRow.status;

      // 2. Validate state transition against latest locked state
      if (previousStatus === 'CANCELLED' && dto.status !== 'CANCELLED') {
        throw new BadRequestException(
          `Cannot transition cancelled Order #${orderRow.order_number} to ${dto.status}.`,
        );
      }
      if (previousStatus === 'DELIVERED' && dto.status === 'CANCELLED') {
        throw new BadRequestException(
          `Cannot cancel already delivered Order #${orderRow.order_number}.`,
        );
      }

      // 3. Inventory Operations participating in the SAME atomic transaction (using tx)
      if (['CONFIRMED', 'QUEUED', 'PREPARING'].includes(dto.status)) {
        await this.inventoryService.reserveOrderInventory(orderRow.id, adminUserId, tx);
      } else if (['READY_FOR_DISPATCH', 'DELIVERED'].includes(dto.status)) {
        await this.inventoryService.consumeOrderInventory(orderRow.id, adminUserId, tx);
      } else if (dto.status === 'CANCELLED') {
        await this.inventoryService.releaseOrderInventory(orderRow.id, adminUserId, dto.notes, tx);
      }

      // 4. Update Order status in the SAME atomic transaction
      const updated = await tx.order.update({
        where: { id: orderId },
        data: {
          status: dto.status as any,
        },
        include: { customer: true },
      });

      return {
        previousStatus,
        updated,
        orderNumber: orderRow.order_number,
        customerId: orderRow.customer_id,
        customerName: updated.customer.fullName || 'Valued Customer',
        customerPhone: updated.customer.phone,
        totalAmount: Number(orderRow.total_amount),
        deliveryDate: orderRow.delivery_date ? orderRow.delivery_date.toISOString().split('T')[0] : '',
        slotName: 'Standard Shipping',
      };
    });

    // 5. Post-Commit Operations: Run strictly AFTER the transaction commits successfully
    // Notifications:
    const eventMap: Record<string, string> = {
      CONFIRMED: 'ORDER_CONFIRMED',
      PREPARING: 'ORDER_PREPARING',
      READY_FOR_DISPATCH: 'ORDER_READY_FOR_DISPATCH',
      DISPATCHED: 'ORDER_DISPATCHED',
      DELIVERED: 'ORDER_DELIVERED',
      CANCELLED: 'ORDER_CANCELLED',
    };

    if (eventMap[dto.status]) {
      await this.notificationsService.dispatchNotification(
        eventMap[dto.status],
        {
          orderNumber: transitionResult.orderNumber,
          customerName: transitionResult.customerName,
          customerPhone: transitionResult.customerPhone,
          totalAmount: transitionResult.totalAmount,
          deliveryDate: transitionResult.deliveryDate,
          slotName: transitionResult.slotName,
          status: dto.status,
        },
        transitionResult.customerId,
        transitionResult.customerPhone,
      );
    }

    // Immutable Audit Trail:
    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_ORDER_STATUS',
        resourceType: 'ORDER',
        resourceId: orderId,
        diffJson: {
          orderNumber: transitionResult.orderNumber,
          previousStatus: transitionResult.previousStatus,
          newStatus: dto.status,
          notes: dto.notes,
        },
      },
    });

    return {
      success: true,
      message: `Order #${transitionResult.orderNumber} status transitioned from ${transitionResult.previousStatus} to ${dto.status}.`,
      order: transitionResult.updated,
    };
  }

  async updateOrderShipment(
    orderId: string,
    body: {
      courierName?: string;
      trackingNumber?: string;
      trackingUrl?: string;
      shipmentStatus?: string;
      estimatedDeliveryDate?: string;
    },
    adminUserId: string,
  ) {
    const existing = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: { customer: true },
    });
    if (!existing) throw new NotFoundException('Order not found.');

    const nextShipmentStatus = (body.shipmentStatus ?? existing.shipmentStatus) as any;
    let nextOrderStatus = existing.status;
    let shippedAt = existing.shippedAt;
    let deliveredAt = existing.deliveredAt;

    if (['SHIPPED', 'IN_TRANSIT', 'OUT_FOR_DELIVERY'].includes(nextShipmentStatus)) {
      nextOrderStatus = 'DISPATCHED';
      shippedAt = shippedAt ?? new Date();
    } else if (nextShipmentStatus === 'DELIVERED') {
      nextOrderStatus = 'DELIVERED';
      deliveredAt = deliveredAt ?? new Date();
    } else if (nextShipmentStatus === 'CANCELLED') {
      nextOrderStatus = 'CANCELLED';
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      if (['DISPATCHED', 'DELIVERED'].includes(nextOrderStatus)) {
        await this.inventoryService.consumeOrderInventory(orderId, adminUserId, tx);
      }
      return tx.order.update({
        where: { id: orderId },
        data: {
          ...(body.courierName !== undefined ? { courierName: body.courierName.trim() } : {}),
          ...(body.trackingNumber !== undefined ? { trackingNumber: body.trackingNumber.trim() } : {}),
          ...(body.trackingUrl !== undefined ? { trackingUrl: body.trackingUrl.trim() } : {}),
          ...(body.estimatedDeliveryDate !== undefined
            ? {
                estimatedDeliveryDate: body.estimatedDeliveryDate
                  ? new Date(body.estimatedDeliveryDate)
                  : null,
              }
            : {}),
          shipmentStatus: nextShipmentStatus,
          status: nextOrderStatus,
          shippedAt,
          deliveredAt,
        },
        include: { items: true, deliveryAddress: true, shippingZone: true },
      });
    });

    if (nextShipmentStatus === 'SHIPPED' || nextShipmentStatus === 'DELIVERED') {
      try {
        await this.notificationsService.dispatchNotification(
          nextShipmentStatus === 'DELIVERED' ? 'ORDER_DELIVERED' : 'ORDER_DISPATCHED',
          {
            orderNumber: updated.orderNumber,
            courierName: updated.courierName,
            trackingNumber: updated.trackingNumber,
            status: updated.status,
            customerPhone: existing.customer?.phone,
          },
          existing.customerId,
          existing.customer?.phone,
        );
      } catch {}
    }

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_ORDER_SHIPMENT',
        resourceType: 'ORDER',
        resourceId: orderId,
        diffJson: body as any,
      },
    });

    return { success: true, message: 'Shipment details updated.', data: updated };
  }

  async resolveOrderReturn(
    orderId: string,
    body: { returnStatus: string; restockItems?: boolean; notes?: string },
    adminUserId: string,
  ) {
    const existing = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: { items: true, customer: true },
    });
    if (!existing) throw new NotFoundException('Order not found.');

    const updated = await this.prisma.$transaction(async (tx) => {
      if (
        body.returnStatus === 'RECEIVED_RESTOCKED' &&
        body.restockItems !== false &&
        existing.returnStatus !== 'RECEIVED_RESTOCKED'
      ) {
        for (const item of existing.items) {
          if (!item.productId) continue;
          const prod = await tx.product.findUnique({
            where: { id: item.productId },
            include: {
              recipes: {
                where: { isActive: true },
                include: { ingredients: { include: { inventoryItem: true } } },
                take: 1,
              },
            },
          });
          if (!prod) continue;

          const recipeIngredients = prod.recipes?.[0]?.ingredients ?? [];
          if (recipeIngredients.length > 0) {
            for (const ing of recipeIngredients) {
              const invItem = ing.inventoryItem;
              if (!invItem || !invItem.isActive) continue;
              const qty = Number(ing.quantityPerPortion) * Number(item.quantity);
              const prev = Number(invItem.currentStock);
              const next = prev + qty;
              const avail = Number(invItem.availableStock) + qty;
              await tx.inventoryItem.update({
                where: { id: invItem.id },
                data: { currentStock: next, availableStock: avail },
              });
              await tx.inventoryMovement.create({
                data: {
                  inventoryItemId: invItem.id,
                  movementType: 'STOCK_ADJUSTMENT',
                  quantity: qty,
                  unitOfMeasure: invItem.unitOfMeasure,
                  previousStock: prev,
                  newStock: next,
                  referenceType: 'ORDER_RETURN',
                  referenceId: existing.orderNumber,
                  reason: `Restocked from returned Order #${existing.orderNumber}`,
                  adminUserId,
                },
              });
            }
          } else {
            const invItem = await tx.inventoryItem.findFirst({
              where: {
                OR: [
                  { sku: prod.sku },
                  { sku: `INV-${prod.sku}` },
                  { sku: (prod.sku ?? '').replace('SPICES-', 'INV-SPICES-') },
                ],
                isActive: true,
              },
            });
            if (invItem) {
              const qty = Number(item.quantity);
              const prev = Number(invItem.currentStock);
              const next = prev + qty;
              const avail = Number(invItem.availableStock) + qty;
              await tx.inventoryItem.update({
                where: { id: invItem.id },
                data: { currentStock: next, availableStock: avail },
              });
              await tx.inventoryMovement.create({
                data: {
                  inventoryItemId: invItem.id,
                  movementType: 'STOCK_ADJUSTMENT',
                  quantity: qty,
                  unitOfMeasure: invItem.unitOfMeasure,
                  previousStock: prev,
                  newStock: next,
                  referenceType: 'ORDER_RETURN',
                  referenceId: existing.orderNumber,
                  reason: `Restocked from returned Order #${existing.orderNumber}`,
                  adminUserId,
                },
              });
            }
          }
        }
      }

      return tx.order.update({
        where: { id: orderId },
        data: {
          returnStatus: body.returnStatus as any,
          ...(body.returnStatus === 'RECEIVED_RESTOCKED'
            ? { shipmentStatus: 'RETURNED' }
            : {}),
          ...(body.returnStatus === 'REFUNDED'
            ? { paymentStatus: 'REFUNDED', returnResolvedAt: new Date() }
            : {}),
          ...(['APPROVED', 'REJECTED', 'RECEIVED_RESTOCKED'].includes(body.returnStatus)
            ? { returnResolvedAt: new Date() }
            : {}),
        },
        include: { items: true, deliveryAddress: true, shippingZone: true },
      });
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'RESOLVE_ORDER_RETURN',
        resourceType: 'ORDER',
        resourceId: orderId,
        diffJson: body as any,
      },
    });

    return { success: true, message: 'Order return status updated.', data: updated };
  }

  async getCoupons() {
    return this.prisma.coupon.findMany({ orderBy: { createdAt: 'desc' } });
  }

  async createCoupon(dto: any, adminUserId: string) {
    const code = String(dto.code ?? '').trim().toUpperCase();
    if (!code) throw new BadRequestException('Coupon code is required.');
    const existing = await this.prisma.coupon.findUnique({ where: { code } });
    if (existing) throw new BadRequestException(`Coupon "${code}" already exists.`);

    const created = await this.prisma.coupon.create({
      data: {
        code,
        description: dto.description?.toString().trim() || null,
        discountType: dto.discountType === 'FIXED' ? 'FIXED' : 'PERCENTAGE',
        discountValue: Number(dto.discountValue ?? 0),
        minOrderAmount: Number(dto.minOrderAmount ?? 0),
        maxDiscountAmount:
          dto.maxDiscountAmount !== undefined && dto.maxDiscountAmount !== null && dto.maxDiscountAmount !== ''
            ? Number(dto.maxDiscountAmount)
            : null,
        usageLimit:
          dto.usageLimit !== undefined && dto.usageLimit !== null && dto.usageLimit !== ''
            ? Number(dto.usageLimit)
            : null,
        startsAt: dto.startsAt ? new Date(dto.startsAt) : null,
        expiresAt: dto.expiresAt ? new Date(dto.expiresAt) : null,
        isActive: dto.isActive !== false,
      },
    });
    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_COUPON',
        resourceType: 'COUPON',
        resourceId: created.id,
        diffJson: { code },
      },
    });
    return created;
  }

  async updateCoupon(id: string, dto: any, adminUserId: string) {
    const existing = await this.prisma.coupon.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Coupon not found.');
    const updated = await this.prisma.coupon.update({
      where: { id },
      data: {
        ...(dto.description !== undefined ? { description: dto.description } : {}),
        ...(dto.discountType !== undefined ? { discountType: dto.discountType } : {}),
        ...(dto.discountValue !== undefined ? { discountValue: Number(dto.discountValue) } : {}),
        ...(dto.minOrderAmount !== undefined ? { minOrderAmount: Number(dto.minOrderAmount) } : {}),
        ...(dto.maxDiscountAmount !== undefined
          ? { maxDiscountAmount: dto.maxDiscountAmount === null || dto.maxDiscountAmount === '' ? null : Number(dto.maxDiscountAmount) }
          : {}),
        ...(dto.usageLimit !== undefined
          ? { usageLimit: dto.usageLimit === null || dto.usageLimit === '' ? null : Number(dto.usageLimit) }
          : {}),
        ...(dto.startsAt !== undefined ? { startsAt: dto.startsAt ? new Date(dto.startsAt) : null } : {}),
        ...(dto.expiresAt !== undefined ? { expiresAt: dto.expiresAt ? new Date(dto.expiresAt) : null } : {}),
        ...(dto.isActive !== undefined ? { isActive: Boolean(dto.isActive) } : {}),
      },
    });
    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_COUPON',
        resourceType: 'COUPON',
        resourceId: id,
        diffJson: dto as any,
      },
    });
    return updated;
  }

  async deleteCoupon(id: string, adminUserId: string) {
    const existing = await this.prisma.coupon.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Coupon not found.');
    await this.prisma.coupon.delete({ where: { id } });
    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'DELETE_COUPON',
        resourceType: 'COUPON',
        resourceId: id,
        diffJson: { code: existing.code },
      },
    });
  }

  async getShippingZones() {
    return this.deliveryService.getShippingZones(true);
  }

  async createShippingZone(dto: any) {
    return this.deliveryService.createShippingZone(dto);
  }

  async updateShippingZone(id: string, dto: any) {
    return this.deliveryService.updateShippingZone(id, dto);
  }

  // -------------------------------------------------------------
  // RBAC & ADMIN USERS
  // -------------------------------------------------------------

  async getRoles() {
    const roles = await this.prisma.adminRole.findMany({
      where: { name: { in: ['Owner/Admin', 'Staff'] } },
      include: {
        _count: { select: { adminUsers: true } },
      },
      orderBy: { name: 'asc' },
    });
    if (roles.length > 0) return roles;
    return this.prisma.adminRole.findMany({
      include: {
        _count: { select: { adminUsers: true } },
      },
      orderBy: { name: 'asc' },
    });
  }

  async updateRolePermissions(roleId: string, dto: UpdateRolePermissionsDto, adminUserId: string) {
    const role = await this.prisma.adminRole.findUnique({ where: { id: roleId } });
    if (!role) throw new NotFoundException('Role not found.');

    const updated = await this.prisma.adminRole.update({
      where: { id: roleId },
      data: { permissions: dto.permissions },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_ROLE_PERMISSIONS',
        resourceType: 'ADMIN_ROLE',
        resourceId: roleId,
        diffJson: { roleName: role.name, permissions: dto.permissions },
      },
    });

    return updated;
  }

  async getAdminUsers() {
    const users = await this.prisma.adminUser.findMany({
      select: {
        id: true,
        phone: true,
        email: true,
        fullName: true,
        isActive: true,
        createdAt: true,
        role: { select: { id: true, name: true, description: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
    return users.map((u) => ({
      ...u,
      canonicalRole: canonicalizeAdminRole(u.role.name),
    }));
  }

  async createAdminUser(dto: CreateAdminUserDto, adminUserId: string) {
    const normalizedPhone = normalizeIndianMobile(dto.phone);
    const existingPhone = await this.prisma.adminUser.findUnique({
      where: { phone: normalizedPhone },
    });
    if (existingPhone) {
      throw new BadRequestException(
        `Admin user with phone ${normalizedPhone} already exists.`,
      );
    }

    const cleanEmail = dto.email ? dto.email.trim().toLowerCase() : null;
    if (cleanEmail) {
      const existingEmail = await this.prisma.adminUser.findUnique({
        where: { email: cleanEmail },
      });
      if (existingEmail) {
        throw new BadRequestException(`Admin user with email ${cleanEmail} already exists.`);
      }
    }

    const role = await this.prisma.adminRole.findUnique({ where: { id: dto.roleId } });
    if (!role) throw new NotFoundException('Role not found.');

    const canonicalRole = canonicalizeAdminRole(role.name);
    if (canonicalRole !== 'Owner/Admin' && canonicalRole !== 'Staff') {
      throw new BadRequestException(
        'Only Owner/Admin and Staff roles may be assigned in Phase 1.',
      );
    }

    const user = await this.prisma.adminUser.create({
      data: {
        phone: normalizedPhone,
        email: cleanEmail,
        passwordHash: null,
        fullName: dto.fullName.trim(),
        roleId: role.id,
        isActive: true,
        mfaEnabled: false,
        mfaSecret: null,
      },
      select: {
        id: true,
        phone: true,
        email: true,
        fullName: true,
        isActive: true,
        createdAt: true,
        role: { select: { id: true, name: true, description: true } },
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'CREATE_ADMIN_USER',
        resourceType: 'ADMIN_USER',
        resourceId: user.id,
        diffJson: {
          phone: user.phone,
          role: canonicalRole,
          fullName: user.fullName,
        },
      },
    });

    return {
      ...user,
      canonicalRole,
    };
  }

  async updateAdminUserStatus(
    targetUserId: string,
    isActive: boolean,
    actorAdminId: string,
  ) {
    if (targetUserId === actorAdminId && !isActive) {
      throw new BadRequestException('You cannot deactivate your own active Admin account.');
    }

    const existing = await this.prisma.adminUser.findUnique({
      where: { id: targetUserId },
      include: { role: true },
    });
    if (!existing) {
      throw new NotFoundException('Admin user not found.');
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      const nextUser = await tx.adminUser.update({
        where: { id: targetUserId },
        data: { isActive },
        select: {
          id: true,
          phone: true,
          email: true,
          fullName: true,
          isActive: true,
          createdAt: true,
          role: { select: { id: true, name: true, description: true } },
        },
      });

      if (!isActive) {
        const now = new Date();
        await tx.adminSession.updateMany({
          where: { adminUserId: targetUserId, revokedAt: null },
          data: { revokedAt: now },
        });
        await tx.adminOtpChallenge.updateMany({
          where: { adminUserId: targetUserId, consumedAt: null },
          data: { consumedAt: now },
        });
      }

      await tx.auditLog.create({
        data: {
          adminUserId: actorAdminId,
          action: isActive ? 'ACTIVATE_ADMIN_USER' : 'DEACTIVATE_ADMIN_USER',
          resourceType: 'ADMIN_USER',
          resourceId: targetUserId,
          diffJson: {
            phone: existing.phone,
            fullName: existing.fullName,
            previousActive: existing.isActive,
            isActive,
          },
        },
      });

      return nextUser;
    });

    return {
      ...updated,
      canonicalRole: canonicalizeAdminRole(updated.role.name),
    };
  }

  async getAuditLogs(limit = 50, offset = 0) {
    const [total, logs] = await Promise.all([
      this.prisma.auditLog.count(),
      this.prisma.auditLog.findMany({
        take: limit,
        skip: offset,
        orderBy: { createdAt: 'desc' },
        include: {
          adminUser: {
            select: {
              id: true,
              phone: true,
              email: true,
              fullName: true,
              role: { select: { name: true } },
            },
          },
        },
      }),
    ]);

    return {
      success: true,
      data: {
        total,
        limit,
        offset,
        logs,
      },
    };
  }
}
