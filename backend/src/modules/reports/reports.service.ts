import { Injectable, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { ReportQueryDto } from './reports.dto';

@Injectable()
export class ReportsService {
  constructor(private readonly prisma: PrismaService) {}

  getDateRange(query?: ReportQueryDto): { start: Date; end: Date; label: string } {
    const range = query?.range || 'last7d';
    const now = new Date();

    // Asia/Kolkata offset is UTC + 5h30m = 330 mins
    const istOffsetMs = 330 * 60 * 1000;
    const istNow = new Date(now.getTime() + istOffsetMs);

    let start = new Date(now);
    let end = new Date(now);
    let label: string = range;

    if (range === 'today') {
      const todayStr = istNow.toISOString().split('T')[0];
      start = new Date(`${todayStr}T00:00:00+05:30`);
      end = new Date(`${todayStr}T23:59:59+05:30`);
      label = `Today (${todayStr})`;
    } else if (range === 'yesterday') {
      const yDate = new Date(istNow);
      yDate.setDate(yDate.getDate() - 1);
      const yStr = yDate.toISOString().split('T')[0];
      start = new Date(`${yStr}T00:00:00+05:30`);
      end = new Date(`${yStr}T23:59:59+05:30`);
      label = `Yesterday (${yStr})`;
    } else if (range === 'last7d') {
      start = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
      label = 'Last 7 Days';
    } else if (range === 'last30d') {
      start = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);
      label = 'Last 30 Days';
    } else if (range === 'current_month') {
      const y = istNow.getUTCFullYear();
      const m = String(istNow.getUTCMonth() + 1).padStart(2, '0');
      start = new Date(`${y}-${m}-01T00:00:00+05:30`);
      label = `Current Month (${y}-${m})`;
    } else if (range === 'custom') {
      if (!query?.startDate || !query?.endDate) {
        throw new BadRequestException('startDate and endDate are required for custom range.');
      }
      start = new Date(`${query.startDate}T00:00:00+05:30`);
      end = new Date(`${query.endDate}T23:59:59+05:30`);
      label = `${query.startDate} to ${query.endDate}`;
    }

    return { start, end, label };
  }

  async getSalesReports(query?: ReportQueryDto) {
    const { start, end, label } = this.getDateRange(query);

    const [orders, subscriptions] = await Promise.all([
      this.prisma.order.findMany({
        where: { createdAt: { gte: start, lte: end } },
        include: { items: true },
      }),
      this.prisma.subscription.findMany({
        where: { createdAt: { gte: start, lte: end } },
      }),
    ]);

    let collectedOrderGross = 0;
    let collectedOrderDiscount = 0;
    let collectedOrderDeliveryFees = 0;
    let collectedOrderNet = 0;
    let paidOrdersCount = 0;

    let bookedRevenue = 0;
    let pendingRevenue = 0;
    let cancelledRevenue = 0;

    const paymentStatusMap: Record<string, number> = {
      PAID: 0,
      PENDING: 0,
      FAILED: 0,
      REFUNDED: 0,
    };

    for (const ord of orders) {
      const pStat = ord.paymentStatus || 'PENDING';
      paymentStatusMap[pStat] = (paymentStatusMap[pStat] || 0) + 1;

      if (ord.status === 'CANCELLED') {
        cancelledRevenue += Number(ord.totalAmount);
        continue;
      }

      bookedRevenue += Number(ord.totalAmount);

      if (ord.paymentStatus === 'PAID') {
        collectedOrderGross += Number(ord.subtotalAmount);
        collectedOrderDiscount += Number(ord.discountAmount);
        collectedOrderDeliveryFees += Number(ord.deliveryFee);
        collectedOrderNet += Number(ord.totalAmount);
        paidOrdersCount++;
      } else {
        pendingRevenue += Number(ord.totalAmount);
      }
    }

    let subscriptionRevenue = 0;
    let pendingSubscriptionRevenue = 0;
    for (const sub of subscriptions) {
      if (sub.paymentStatus === 'PAID') {
        subscriptionRevenue += Number(sub.prepaidAmount);
        bookedRevenue += Number(sub.prepaidAmount);
      } else {
        pendingSubscriptionRevenue += Number(sub.prepaidAmount);
        bookedRevenue += Number(sub.prepaidAmount);
      }
    }

    const totalCollectedRevenue = parseFloat((collectedOrderNet + subscriptionRevenue).toFixed(2));
    const totalOrdersCount = orders.length;
    const aov = paidOrdersCount > 0
      ? parseFloat((collectedOrderNet / paidOrdersCount).toFixed(2))
      : (totalOrdersCount > 0 ? parseFloat((bookedRevenue / totalOrdersCount).toFixed(2)) : 0);
    const estimatedGst = parseFloat(((collectedOrderNet * 5.0) / 105.0).toFixed(2));

    return {
      range: label,
      startDate: start.toISOString(),
      endDate: end.toISOString(),
      summary: {
        totalRevenue: totalCollectedRevenue, // Strictly collected (PAID) revenue
        collectedRevenue: totalCollectedRevenue,
        bookedRevenue: parseFloat(bookedRevenue.toFixed(2)),
        pendingRevenue: parseFloat((pendingRevenue + pendingSubscriptionRevenue).toFixed(2)),
        cancelledRevenue: parseFloat(cancelledRevenue.toFixed(2)),
        standardOrdersRevenue: parseFloat(collectedOrderNet.toFixed(2)),
        subscriptionRevenue: parseFloat(subscriptionRevenue.toFixed(2)),
        grossProductSales: parseFloat(collectedOrderGross.toFixed(2)),
        totalDiscounts: parseFloat(collectedOrderDiscount.toFixed(2)),
        totalDeliveryFees: parseFloat(collectedOrderDeliveryFees.toFixed(2)),
        estimatedGst,
        totalOrdersCount,
        paidOrdersCount,
        averageOrderValue: aov,
      },
      paymentStatusDistribution: paymentStatusMap,
    };
  }

  async getSubscriptionReports(query?: ReportQueryDto) {
    const { start, end, label } = this.getDateRange(query);

    const [total, active, pendingPayment, paused, expired, newInRange, totalDeliveries] = await Promise.all([
      this.prisma.subscription.count(),
      this.prisma.subscription.count({ where: { status: 'ACTIVE' } }),
      this.prisma.subscription.count({ where: { status: 'PENDING_PAYMENT' } }),
      this.prisma.subscription.count({ where: { status: 'PAUSED' } }),
      this.prisma.subscription.count({ where: { status: 'EXPIRED' } }),
      this.prisma.subscription.count({ where: { createdAt: { gte: start, lte: end } } }),
      this.prisma.subscriptionDelivery.count({
        where: { deliveryDate: { gte: start, lte: end }, status: 'DELIVERED' },
      }),
    ]);

    const activeSubs = await this.prisma.subscription.findMany({
      where: { status: 'ACTIVE' },
      select: { prepaidAmount: true },
    });
    const activeSubRevenue = activeSubs.reduce((acc, s) => acc + Number(s.prepaidAmount), 0);

    return {
      range: label,
      metrics: {
        totalSubscriptions: total,
        activeSubscriptions: active,
        pendingPaymentSubscriptions: pendingPayment,
        pausedSubscriptions: paused,
        expiredSubscriptions: expired,
        newSubscriptionsInRange: newInRange,
        mealsDeliveredInRange: totalDeliveries,
        activeBookedRevenue: parseFloat(activeSubRevenue.toFixed(2)),
      },
    };
  }

  async getProductReports(query?: ReportQueryDto) {
    const { start, end, label } = this.getDateRange(query);

    const orderItems = await this.prisma.orderItem.findMany({
      where: { order: { createdAt: { gte: start, lte: end } } },
    });

    const productStats: Map<string, { name: string; quantity: number; revenue: number }> = new Map();
    for (const item of orderItems) {
      const name = item.itemNameSnapshot;
      const qty = Number(item.quantity);
      const rev = Number(item.totalPriceSnapshot);

      const existing = productStats.get(name) || { name, quantity: 0, revenue: 0 };
      existing.quantity += qty;
      existing.revenue += rev;
      productStats.set(name, existing);
    }

    const sortedProducts = Array.from(productStats.values()).sort((a, b) => b.quantity - a.quantity);

    return {
      range: label,
      totalItemsSold: sortedProducts.reduce((acc, p) => acc + p.quantity, 0),
      topSellingProducts: sortedProducts.slice(0, 10).map((p) => ({
        ...p,
        revenue: parseFloat(p.revenue.toFixed(2)),
      })),
    };
  }

  async getInventoryReports() {
    const items = await this.prisma.inventoryItem.findMany({
      where: { isActive: true },
      include: { supplier: true },
    });

    let totalValuation = 0;
    const categoryValuation: Record<string, number> = {};
    const lowStockItems: any[] = [];

    for (const i of items) {
      const val = Number(i.currentStock) * Number(i.unitCost);
      totalValuation += val;
      categoryValuation[i.category] = (categoryValuation[i.category] || 0) + val;

      if (Number(i.availableStock) <= Number(i.reorderLevel)) {
        lowStockItems.push({
          sku: i.sku,
          name: i.name,
          category: i.category,
          availableStock: Number(i.availableStock),
          reorderLevel: Number(i.reorderLevel),
          unitOfMeasure: i.unitOfMeasure,
          supplier: i.supplier?.name || 'Direct',
        });
      }
    }

    return {
      totalItemsCount: items.length,
      totalStockValuation: parseFloat(totalValuation.toFixed(2)),
      categoryBreakdown: categoryValuation,
      lowStockCount: lowStockItems.length,
      lowStockItems,
    };
  }

  async getKitchenReports(query?: ReportQueryDto) {
    const { start, end, label } = this.getDateRange(query);

    const [totalBatches, batches] = await Promise.all([
      this.prisma.kitchenPreparationBatch.count({ where: { batchDate: { gte: start, lte: end } } }),
      this.prisma.kitchenPreparationBatch.findMany({
        where: { batchDate: { gte: start, lte: end } },
        include: { deliverySlot: true },
      }),
    ]);

    const slotPortions: Record<string, number> = {};
    let totalPortionsPrepared = 0;

    for (const b of batches) {
      const sName = b.deliverySlot.name;
      slotPortions[sName] = (slotPortions[sName] || 0) + b.totalPortions;
      totalPortionsPrepared += b.totalPortions;
    }

    return {
      range: label,
      totalBatches,
      totalPortionsPrepared,
      portionsBySlot: slotPortions,
    };
  }

  async getCustomerReports(query?: ReportQueryDto) {
    const { start, end, label } = this.getDateRange(query);

    const [totalCustomers, newCustomers, activeCustomers, blockedCustomers] = await Promise.all([
      this.prisma.customer.count(),
      this.prisma.customer.count({ where: { createdAt: { gte: start, lte: end } } }),
      this.prisma.customer.count({ where: { status: 'ACTIVE' } }),
      this.prisma.customer.count({ where: { status: 'BLOCKED' } }),
    ]);

    return {
      range: label,
      totalCustomers,
      newCustomersInRange: newCustomers,
      activeCustomers,
      blockedCustomers,
    };
  }

  async exportReportCsv(reportType: string, query?: ReportQueryDto): Promise<string> {
    if (reportType === 'sales') {
      const report = await this.getSalesReports(query);
      return [
        'Metric,Value',
        `Reporting Period,"${report.range}"`,
        `Total Gross Product Sales,${report.summary.grossProductSales}`,
        `Total Discounts,${report.summary.totalDiscounts}`,
        `Total Delivery Fees,${report.summary.totalDeliveryFees}`,
        `Estimated GST,${report.summary.estimatedGst}`,
        `Standard Orders Revenue,${report.summary.standardOrdersRevenue}`,
        `Subscription Revenue,${report.summary.subscriptionRevenue}`,
        `Total Combined Revenue,${report.summary.totalRevenue}`,
        `Total Orders Count,${report.summary.totalOrdersCount}`,
        `Average Order Value,${report.summary.averageOrderValue}`,
      ].join('\n');
    } else if (reportType === 'inventory') {
      const report = await this.getInventoryReports();
      const lines = [
        'SKU,Item Name,Category,Available Stock,Reorder Level,Unit,Supplier',
      ];
      for (const item of report.lowStockItems) {
        lines.push(`"${item.sku}","${item.name}","${item.category}",${item.availableStock},${item.reorderLevel},"${item.unitOfMeasure}","${item.supplier}"`);
      }
      return lines.join('\n');
    }

    return 'Metric,Value\nReport,Not Supported';
  }
}
