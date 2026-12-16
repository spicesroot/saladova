import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { InventoryService } from '../inventory/inventory.service';
import { NotificationsService } from '../notifications/notifications.service';
import { OperationsService } from '../operations/operations.service';
import { SubscriptionsService } from '../subscriptions/subscriptions.service';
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
    private readonly subscriptionsService: SubscriptionsService,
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
      sharedScheduledSubsToday,
      sharedOrderMetrics,
      kitchenPanel,
      deliveryDashboard,
      subscriptionGroups,
      salesReport,
    ] = await Promise.all([
      safePanel('Inventory', () =>
        this.prisma.inventoryItem.findMany({
          where: { isActive: true },
          include: { supplier: true },
          orderBy: { name: 'asc' },
        }),
      ),
      safePanel('Scheduled Subscriptions Today', () =>
        this.prisma.subscriptionDelivery.count({
          where: {
            deliveryDate: today,
            status: { in: ['SCHEDULED', 'PREPARING'] },
          },
        }),
      ),
      safePanel('Operations Metrics', async () => {
        const [
          totalOrdersToday,
          activeSubscriptions,
          totalCustomers,
          totalProducts,
          revenueResult,
          subRevenueResult,
        ] = await Promise.all([
          this.prisma.order.count({ where: { createdAt: { gte: today } } }),
          this.prisma.subscription.count({ where: { status: 'ACTIVE' } }),
          this.prisma.customer.count({ where: { isActive: true } }),
          this.prisma.product.count({ where: { isActive: true } }),
          this.prisma.order.aggregate({
            _sum: { totalAmount: true },
            where: { paymentStatus: 'PAID', createdAt: { gte: today } },
          }),
          this.prisma.subscription.aggregate({
            _sum: { prepaidAmount: true },
            where: { paymentStatus: 'PAID', createdAt: { gte: today } },
          }),
        ]);
        const dailyRevenue =
          Number(revenueResult._sum.totalAmount ?? 0) +
          Number(subRevenueResult._sum.prepaidAmount ?? 0);
        return {
          totalOrdersToday,
          dailyRevenue: parseFloat(dailyRevenue.toFixed(2)),
          activeSubscriptions,
          totalCustomers,
          totalProducts,
        };
      }),
      safePanel('Kitchen Dashboard', async () => {
        const [kitchen, orderStatusGroups, batchesCount] = await Promise.all([
          this.prisma.kitchen.findFirst({ where: { isActive: true } }),
          this.prisma.order.groupBy({
            by: ['status'],
            where: { deliveryDate: today },
            _count: { _all: true },
          }),
          this.prisma.kitchenPreparationBatch.count({
            where: { batchDate: today },
          }),
        ]);
        const statusCountMap = new Map<string, number>();
        let totalTodayOrders = 0;
        for (const row of orderStatusGroups) {
          statusCountMap.set(row.status, row._count._all);
          totalTodayOrders += row._count._all;
        }
        return {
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
          totalTodayOrders,
          receivedCount: statusCountMap.get('RECEIVED') ?? 0,
          confirmedCount: statusCountMap.get('CONFIRMED') ?? 0,
          preparingCount: statusCountMap.get('PREPARING') ?? 0,
          readyDispatchCount: statusCountMap.get('READY_FOR_DISPATCH') ?? 0,
          dispatchedCount: statusCountMap.get('DISPATCHED') ?? 0,
          deliveredCount: statusCountMap.get('DELIVERED') ?? 0,
          activeBatches: batchesCount,
        };
      }),
      safePanel('Delivery Dashboard', () =>
        this.operationsService.getDeliveryDashboard(),
      ),
      isOwnerAdmin
        ? safePanel('Subscription Dashboard', () =>
            this.prisma.subscription.groupBy({
              by: ['status'],
              _count: { _all: true },
            }),
          )
        : Promise.resolve(null),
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

    const scheduledDeliveriesToday = sharedScheduledSubsToday ?? 0;

    const adminMetrics = sharedOrderMetrics
      ? {
          ...sharedOrderMetrics,
          lowStockCount: totalAlertCount,
          scheduledDeliveriesToday,
          timestamp: new Date().toISOString(),
        }
      : null;

    const kitchenDashboard = kitchenPanel
      ? {
          kitchen: kitchenPanel.kitchen,
          metrics: {
            totalTodayOrders: kitchenPanel.totalTodayOrders,
            receivedCount: kitchenPanel.receivedCount,
            confirmedCount: kitchenPanel.confirmedCount,
            preparingCount: kitchenPanel.preparingCount,
            readyDispatchCount: kitchenPanel.readyDispatchCount,
            dispatchedCount: kitchenPanel.dispatchedCount,
            deliveredCount: kitchenPanel.deliveredCount,
            scheduledSubsCount: scheduledDeliveriesToday,
            activeBatches: kitchenPanel.activeBatches,
            totalMealsToPrepare:
              kitchenPanel.totalTodayOrders + scheduledDeliveriesToday,
          },
        }
      : null;

    let subscriptionDashboard: Record<string, any> | null = null;
    if (isOwnerAdmin && subscriptionGroups) {
      const counts = new Map<string, number>();
      let total = 0;
      for (const row of subscriptionGroups) {
        counts.set(row.status, row._count._all);
        total += row._count._all;
      }
      subscriptionDashboard = {
        total,
        active: counts.get('ACTIVE') ?? 0,
        pendingPayment: counts.get('PENDING_PAYMENT') ?? 0,
        paused: counts.get('PAUSED') ?? 0,
        expired: counts.get('EXPIRED') ?? 0,
        scheduledToday: scheduledDeliveriesToday,
      };
    }

    return {
      success: true,
      data: {
        kitchenDashboard,
        adminMetrics,
        inventoryValuation,
        lowStockAlerts,
        deliveryDashboard:
          (deliveryDashboard as any)?.data ?? deliveryDashboard ?? null,
        subscriptionDashboard,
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
      activeSubscriptions,
      totalCustomers,
      totalProducts,
      lowStockCount,
      scheduledDeliveriesToday,
      revenueResult,
      subRevenueResult,
    ] = await Promise.all([
      this.prisma.order.count({
        where: { createdAt: { gte: today } },
      }),
      this.prisma.subscription.count({
        where: { status: 'ACTIVE' },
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
      this.prisma.subscriptionDelivery.count({
        where: {
          deliveryDate: today,
          status: { in: ['SCHEDULED', 'PREPARING'] },
        },
      }),
      this.prisma.order.aggregate({
        _sum: { totalAmount: true },
        where: {
          paymentStatus: 'PAID',
          createdAt: { gte: today },
        },
      }),
      this.prisma.subscription.aggregate({
        _sum: { prepaidAmount: true },
        where: {
          paymentStatus: 'PAID',
          createdAt: { gte: today },
        },
      }),
    ]);

    const dailyRevenue =
      Number(revenueResult._sum.totalAmount ?? 0) + Number(subRevenueResult._sum.prepaidAmount ?? 0);

    return {
      success: true,
      data: {
        totalOrdersToday,
        dailyRevenue: parseFloat(dailyRevenue.toFixed(2)),
        activeSubscriptions,
        totalCustomers,
        totalProducts,
        lowStockCount,
        scheduledDeliveriesToday,
        timestamp: new Date().toISOString(),
      },
    };
  }

  async getKitchenManifest(deliveryDateStr: string, slotId?: string) {
    const targetDate = new Date(deliveryDateStr);
    targetDate.setHours(0, 0, 0, 0);

    const whereSubscription: any = {
      deliveryDate: targetDate,
      status: { in: ['SCHEDULED', 'PREPARING'] },
    };
    if (slotId) whereSubscription.deliverySlotId = slotId;

    const subscriptionDeliveries = await this.prisma.subscriptionDelivery.findMany({
      where: whereSubscription,
      include: {
        subscription: {
          include: { customer: true, deliveryAddress: true },
        },
        deliverySlot: true,
      },
    });

    const whereOrders: any = {
      deliveryDate: targetDate,
      status: { in: ['RECEIVED', 'CONFIRMED', 'QUEUED', 'PREPARING'] },
    };
    if (slotId) whereOrders.deliverySlotId = slotId;

    const singleOrders = await this.prisma.order.findMany({
      where: whereOrders,
      include: {
        items: true,
        customer: true,
        deliverySlot: true,
        deliveryAddress: true,
      },
    });

    return {
      success: true,
      data: {
        targetDate: deliveryDateStr,
        totalSubscriptionMeals: subscriptionDeliveries.length,
        totalSingleOrders: singleOrders.length,
        subscriptionDeliveries,
        singleOrders,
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
    if (query?.slotId) where.deliverySlotId = query.slotId;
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
          paymentStatus: true,
          paymentMethod: true,
          totalAmount: true,
          deliveryDate: true,
          createdAt: true,
          customer: { select: { fullName: true, phone: true } },
          deliverySlot: { select: { name: true } },
          _count: { select: { items: true } },
          deliveryAssignments: {
            select: { deliveryPersonnel: { select: { name: true } } },
            take: 1,
            orderBy: { assignedAt: 'desc' },
          },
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
          paymentStatus: o.paymentStatus,
          paymentMethod: o.paymentMethod,
          totalAmount: Number(o.totalAmount),
          deliveryDate: o.deliveryDate.toISOString().split('T')[0],
          deliverySlot: o.deliverySlot.name,
          itemsCount: o._count.items,
          assignedAgent: o.deliveryAssignments[0]?.deliveryPersonnel.name || null,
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
        kitchen: true,
        deliverySlot: true,
        deliveryAddress: true,
        items: { include: { product: true } },
        deliveryAssignments: {
          include: { deliveryPersonnel: true, assignedBy: { select: { fullName: true } } },
          orderBy: { assignedAt: 'desc' },
        },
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
        delivery_slot_id: string;
        total_amount: any;
        delivery_date: Date;
        kitchen_notes: string | null;
        allocated_inventory_at: Date | null;
        consumed_inventory_at: Date | null;
      }>>`
        SELECT id, order_number, status, customer_id, delivery_slot_id, total_amount, delivery_date, kitchen_notes, allocated_inventory_at, consumed_inventory_at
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
          kitchenNotes: dto.notes ? dto.notes : orderRow.kitchen_notes,
        },
        include: { customer: true, deliverySlot: true },
      });

      return {
        previousStatus,
        updated,
        orderNumber: orderRow.order_number,
        customerId: orderRow.customer_id,
        customerName: updated.customer.fullName || 'Valued Customer',
        customerPhone: updated.customer.phone,
        totalAmount: Number(orderRow.total_amount),
        deliveryDate: orderRow.delivery_date.toISOString().split('T')[0],
        slotName: updated.deliverySlot.name,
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
