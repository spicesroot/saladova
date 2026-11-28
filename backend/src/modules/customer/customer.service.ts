import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { QueryCustomersDto, UpdateCustomerStatusDto, CustomerStatusDto } from './customer.dto';

@Injectable()
export class CustomerService {
  constructor(private readonly prisma: PrismaService) {}

  async getAllCustomers(query: QueryCustomersDto) {
    const page = Math.max(1, Number(query.page || 1));
    const limit = Math.min(100, Math.max(1, Number(query.limit || 20)));
    const skip = (page - 1) * limit;

    const where: any = {};
    if (query.status) {
      where.status = query.status;
    }
    if (query.search) {
      const s = query.search.trim();
      where.OR = [
        { fullName: { contains: s, mode: 'insensitive' } },
        { phone: { contains: s } },
        { email: { contains: s, mode: 'insensitive' } },
      ];
    }

    const [total, customers] = await Promise.all([
      this.prisma.customer.count({ where }),
      this.prisma.customer.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          addresses: {
            where: { isDefault: true },
            take: 1,
          },
          _count: {
            select: {
              orders: true,
              subscriptions: true,
            },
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
        customers: customers.map((c) => ({
          id: c.id,
          phone: c.phone,
          fullName: c.fullName || 'Valued Saladova Customer',
          email: c.email,
          status: c.status,
          statusReason: c.statusReason,
          defaultAddress: c.addresses[0] || null,
          totalOrders: c._count.orders,
          totalSubscriptions: c._count.subscriptions,
          createdAt: c.createdAt,
        })),
      },
    };
  }

  async getCustomerById(id: string) {
    const customer = await this.prisma.customer.findUnique({
      where: { id },
      include: {
        addresses: {
          orderBy: { createdAt: 'desc' },
        },
        orders: {
          take: 10,
          orderBy: { createdAt: 'desc' },
          include: {
            deliverySlot: true,
            items: true,
          },
        },
        subscriptions: {
          take: 5,
          orderBy: { createdAt: 'desc' },
          include: {
            plan: true,
            _count: { select: { deliveries: true } },
          },
        },
        notificationLogs: {
          take: 10,
          orderBy: { createdAt: 'desc' },
        },
        statusUpdatedBy: {
          select: { id: true, email: true, fullName: true },
        },
      },
    });

    if (!customer) {
      throw new NotFoundException(`Customer with ID ${id} not found.`);
    }

    return {
      success: true,
      data: customer,
    };
  }

  async updateCustomerStatus(id: string, dto: UpdateCustomerStatusDto, adminUserId: string) {
    const customer = await this.prisma.customer.findUnique({
      where: { id },
    });
    if (!customer) {
      throw new NotFoundException(`Customer with ID ${id} not found.`);
    }

    if (customer.status === dto.status) {
      throw new BadRequestException(`Customer account is already ${dto.status}.`);
    }

    const previousStatus = customer.status;
    const [updated] = await this.prisma.$transaction([
      this.prisma.customer.update({
        where: { id },
        data: {
          status: dto.status as any,
          statusReason: dto.reason,
          statusUpdatedById: adminUserId,
          statusUpdatedAt: new Date(),
          isActive: dto.status === CustomerStatusDto.ACTIVE,
        },
      }),
      this.prisma.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_CUSTOMER_STATUS',
          resourceType: 'CUSTOMER',
          resourceId: customer.id,
          diffJson: {
            customerPhone: customer.phone,
            customerName: customer.fullName,
            previousStatus,
            newStatus: dto.status,
            reason: dto.reason,
            updatedAt: new Date().toISOString(),
          },
        },
      }),
    ]);

    return {
      success: true,
      message: `Customer status updated from ${previousStatus} to ${dto.status}.`,
      data: updated,
    };
  }

  async isCustomerBlocked(customerId: string): Promise<{ isBlocked: boolean; reason?: string }> {
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
      select: { status: true, statusReason: true },
    });
    if (!customer) return { isBlocked: false };

    if (customer.status === 'BLOCKED' || customer.status === 'SUSPENDED') {
      return {
        isBlocked: true,
        reason: customer.statusReason || `Account is currently ${customer.status}. Please contact support.`,
      };
    }
    return { isBlocked: false };
  }

  private async resolveActiveProductId(productIdentifier: string): Promise<string | null> {
    const clean = productIdentifier.trim();
    if (!clean) return null;

    const uuidRegex = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    if (uuidRegex.test(clean)) {
      const byId = await this.prisma.product.findUnique({
        where: { id: clean, isActive: true },
        select: { id: true },
      });
      if (byId) return byId.id;
    }

    const bySkuOrName = await this.prisma.product.findFirst({
      where: {
        OR: [{ sku: clean }, { name: clean }],
        isActive: true,
      },
      select: { id: true },
    });
    return bySkuOrName?.id ?? null;
  }

  async getSavedProducts(customerId: string) {
    const rows = await this.prisma.savedProduct.findMany({
      where: { customerId },
      include: {
        product: {
          include: {
            category: true,
            pricingTiers: true,
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    return rows
      .filter((row) => row.product && row.product.isActive)
      .map((row) => ({
        id: row.id,
        productId: row.productId,
        createdAt: row.createdAt,
        product: row.product,
      }));
  }

  async saveProduct(customerId: string, productIdentifier: string) {
    const resolvedProductId = await this.resolveActiveProductId(productIdentifier);
    if (!resolvedProductId) {
      throw new NotFoundException('Product not found or unavailable.');
    }

    const saved = await this.prisma.savedProduct.upsert({
      where: {
        customerId_productId: {
          customerId,
          productId: resolvedProductId,
        },
      },
      update: {},
      create: {
        customerId,
        productId: resolvedProductId,
      },
      include: {
        product: {
          include: {
            category: true,
            pricingTiers: true,
          },
        },
      },
    });

    return {
      success: true,
      data: saved,
    };
  }

  async removeSavedProduct(customerId: string, productIdentifier: string) {
    const clean = productIdentifier.trim();
    const resolvedId = await this.resolveActiveProductId(clean);

    const existing = await this.prisma.savedProduct.findFirst({
      where: {
        customerId,
        OR: [
          { productId: resolvedId || clean },
          { id: clean },
        ],
      },
    });

    if (!existing) {
      throw new NotFoundException('Saved product not found.');
    }

    await this.prisma.savedProduct.delete({
      where: { id: existing.id },
    });

    return {
      success: true,
      message: 'Product removed from saved items.',
    };
  }
}
