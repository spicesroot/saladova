import { Injectable, BadRequestException, NotFoundException, ForbiddenException, Optional } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { DeliveryService } from '../delivery/delivery.service';
import { InventoryService } from '../inventory/inventory.service';
import { NotificationsService } from '../notifications/notifications.service';
import { validateAndPriceOrderConfiguration } from '../catalog/product-configuration.util';
import { CreateOrderDto } from './orders.dto';

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly deliveryService: DeliveryService,
    private readonly inventoryService: InventoryService,
    @Optional() private readonly notificationsService?: NotificationsService,
  ) {}

  async getOrCreateCustomerByPhone(phone: string, name?: string): Promise<string> {
    const cleanPhone = phone.trim();
    let customer = await this.prisma.customer.findUnique({
      where: { phone: cleanPhone },
    });
    if (!customer) {
      customer = await this.prisma.customer.create({
        data: {
          phone: cleanPhone,
          fullName: name || 'Valued Customer',
        },
      });
    } else if (name && (!customer.fullName || customer.fullName === 'Valued Customer' || customer.fullName === 'Valued Saladova Customer')) {
      await this.prisma.customer.update({
        where: { id: customer.id },
        data: { fullName: name },
      });
    }
    return customer.id;
  }

  async createOrder(customerId: string, dto: CreateOrderDto) {
    // 0. Verify customer status is ACTIVE (Reject blocked/suspended customers)
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
    });
    if (customer && (customer.status === 'BLOCKED' || customer.status === 'SUSPENDED')) {
      throw new ForbiddenException(
        `Customer account is ${customer.status}: ${customer.statusReason || 'Please contact customer support.'}`,
      );
    }

    // 1. Idempotency check: prevent duplicate submissions
    if (dto.idempotencyKey) {
      const existing = await this.prisma.order.findUnique({
        where: { idempotencyKey: dto.idempotencyKey },
        include: { items: true, deliveryAddress: true, shippingZone: true },
      });
      if (existing) {
        return {
          success: true,
          isDuplicate: true,
          message: 'Order already processed for this idempotency key.',
          order: existing,
        };
      }
    }

    // 2. Validate Shipping Address
    let address = null;
    if (dto.deliveryAddressId) {
      address = await this.prisma.customerAddress.findUnique({
        where: { id: dto.deliveryAddressId },
      });
      if (!address || address.customerId !== customerId) {
        throw new BadRequestException('Invalid shipping address selected.');
      }
    } else if (dto.customerAddress) {
      const cleanPin = (dto.pincode ?? '').trim();
      if (!cleanPin) {
        throw new BadRequestException('Pincode is required for shipping.');
      }
      address = await this.prisma.customerAddress.create({
        data: {
          customerId,
          label: 'SHIPPING',
          flatHouse: dto.customerAddress.trim(),
          streetLandmark: dto.deliveryInstructions?.trim() || 'Standard Shipping',
          postalCode: cleanPin,
          latitude: dto.latitude ? String(dto.latitude) : '0',
          longitude: dto.longitude ? String(dto.longitude) : '0',
          contactPhone: dto.customerPhone || customer?.phone || '',
          isDefault: true,
        },
      });
    }

    if (!address) {
      throw new BadRequestException('A valid shipping address is required.');
    }

    // 3. Fetch Products & Calculate Line Items with Immutable Snapshots
    if (!dto.items || dto.items.length === 0) {
      throw new BadRequestException('Order must contain at least one item.');
    }
    let subtotal = 0;
    const orderItemsData: Array<Record<string, any>> = [];

    for (const item of dto.items) {
      let prod = null;
      const uuidPrefixMatch = item.productId
        ? item.productId.match(
            /^([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(?:-|$)/i,
          )
        : null;
      const resolvedProductId = uuidPrefixMatch ? uuidPrefixMatch[1] : item.productId;
      if (resolvedProductId && UUID_REGEX.test(resolvedProductId)) {
        prod = await this.prisma.product.findUnique({
          where: { id: resolvedProductId, isActive: true },
          include: { pricingTiers: true },
        });
      } else if (item.productId) {
        prod = await this.prisma.product.findFirst({
          where: {
            OR: [
              { sku: item.productId },
              { name: item.productId },
            ],
            isActive: true,
          },
          include: { pricingTiers: true },
        });
      } else if (item.sku) {
        prod = await this.prisma.product.findFirst({
          where: { sku: item.sku, isActive: true },
          include: { pricingTiers: true },
        });
      } else if (item.name) {
        prod = await this.prisma.product.findFirst({
          where: { name: item.name, isActive: true },
          include: { pricingTiers: true },
        });
      }

      const rawConfig = item.customConfiguration;
      let unitPrice = 0;
      let unitSnapshot = 'bottle';
      let itemNameSnapshot = item.name || 'Natural Product';
      let productId: string | null = null;
      let customConfigurationSnapshot: any = rawConfig ?? null;

      if (prod) {
        productId = prod.id;
        itemNameSnapshot = prod.name;
        unitSnapshot = prod.unitOfMeasure;
        unitPrice = Number(prod.basePrice);

        if (prod.pricingTiers && prod.pricingTiers.length > 0) {
          for (const tier of prod.pricingTiers) {
            const min = Number(tier.minQty);
            const max = tier.maxQty ? Number(tier.maxQty) : Infinity;
            if (item.quantity >= min && item.quantity <= max) {
              unitPrice = Number(tier.unitPrice);
              break;
            }
          }
        }

        const configured = validateAndPriceOrderConfiguration(
          unitPrice,
          prod.metadataJson,
          item.customConfiguration,
        );
        unitPrice = configured.unitPrice;
        customConfigurationSnapshot = configured.snapshot;

        // Authoritative Pantry pack-size pricing from prod.metadataJson.packSizes
        const metaObj =
          prod.metadataJson && typeof prod.metadataJson === 'object'
            ? (prod.metadataJson as Record<string, unknown>)
            : null;
        const packList = Array.isArray(metaObj?.packSizes)
          ? (metaObj!.packSizes as Array<Record<string, unknown>>)
          : [];
        if (packList.length > 0) {
          const requestedLabel = String(
            (rawConfig && typeof rawConfig === 'object'
              ? (rawConfig as Record<string, unknown>).packSizeLabel
              : '') ?? '',
          )
            .trim()
            .toLowerCase();
          const availablePacks = packList.filter(
            (pk) => pk && pk.isAvailable !== false && Number(pk.price) > 0,
          );
          const matchedPack =
            (requestedLabel
              ? availablePacks.find(
                  (pk) =>
                    String(pk.label ?? '')
                      .trim()
                      .toLowerCase() === requestedLabel,
                )
              : undefined) ??
            availablePacks.find((pk) => pk.isDefault === true) ??
            (availablePacks.length === 1 ? availablePacks[0] : undefined);
          if (matchedPack) {
            unitPrice = Number(matchedPack.price);
            unitSnapshot =
              String(matchedPack.label ?? '').trim() || prod.unitOfMeasure;
            customConfigurationSnapshot = {
              type: 'PACK_SIZE',
              packSizeLabel: unitSnapshot,
              normalizedAmount: Number(matchedPack.normalizedAmount ?? 0),
              unit: String(matchedPack.unit ?? prod.unitOfMeasure),
              price: unitPrice,
            };
          }
        }
      } else {
        throw new BadRequestException(
          `Product '${item.name || item.productId || 'unknown'}' was not found in the active catalogue.`,
        );
      }

      const itemTotal = parseFloat((unitPrice * item.quantity).toFixed(2));
      subtotal += itemTotal;

      orderItemsData.push({
        productId,
        itemNameSnapshot,
        quantity: item.quantity,
        unitSnapshot,
        unitPriceSnapshot: unitPrice,
        totalPriceSnapshot: itemTotal,
        customConfiguration: customConfigurationSnapshot,
      });
    }

    // 4. Standard Courier Shipping Quote from ShippingZone / DeliveryConfig
    const shippingQuote = await this.deliveryService.calculateShippingQuote({
      pincode: address.postalCode,
      subtotal,
    });
    const deliveryFee = shippingQuote.shippingFee;

    // 5. Server-Side DB Coupon Validation & Discount Calculation
    let discountAmount = 0.0;
    let appliedCouponId: string | null = null;
    let appliedCouponCode: string | null = null;
    let appliedCouponUsageLimit: number | null = null;
    if (dto.couponCode && dto.couponCode.trim()) {
      const couponCheck = await this.validateCoupon({
        code: dto.couponCode,
        subtotal,
      });
      if (!couponCheck.isValid) {
        throw new BadRequestException(couponCheck.message);
      }
      discountAmount = couponCheck.discountAmount;
      appliedCouponId = (couponCheck as any).couponId ?? null;
      appliedCouponCode = couponCheck.code;
      appliedCouponUsageLimit = (couponCheck as any).usageLimit ?? null;
    }

    const taxAmount = 0.0;
    const totalAmount = parseFloat(
      Math.max(0, subtotal - discountAmount + deliveryFee + taxAmount).toFixed(2),
    );
    const orderNumber = `ORD-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    // 6. Modular Gateway-Independent Payment Flow (Gateway deferred -> COD or PAYMENT_PENDING)
    const paymentMethod = dto.paymentMethod ? dto.paymentMethod.toUpperCase() : 'COD';
    const paymentStatus = 'PENDING';

    const estimatedDeliveryDate = new Date();
    estimatedDeliveryDate.setDate(
      estimatedDeliveryDate.getDate() + (shippingQuote.estimatedDaysMax || 5),
    );

    // 7. Create Order + Reserve Inventory atomically (Overselling Protection)
    const order = await this.prisma.$transaction(async (tx) => {
      const created = await tx.order.create({
        data: {
          orderNumber,
          customerId,
          deliveryAddressId: address.id,
          shippingZoneId: shippingQuote.shippingZoneId,
          estimatedDeliveryDate,
          subtotalAmount: subtotal,
          deliveryFee,
          taxAmount,
          discountAmount,
          couponCode: appliedCouponCode,
          totalAmount,
          status: 'RECEIVED',
          shipmentStatus: 'PENDING_DISPATCH',
          paymentStatus,
          paymentMethod,
          idempotencyKey: dto.idempotencyKey ?? null,
          items: {
            create: orderItemsData as any,
          },
        },
        include: {
          items: true,
          deliveryAddress: true,
          shippingZone: true,
        },
      });

      if (appliedCouponId) {
        const couponUpdate = await tx.coupon.updateMany({
          where: {
            id: appliedCouponId,
            isActive: true,
            ...(appliedCouponUsageLimit !== null
              ? { usedCount: { lt: appliedCouponUsageLimit } }
              : {}),
          },
          data: { usedCount: { increment: 1 } },
        });
        if (couponUpdate.count === 0) {
          throw new BadRequestException(
            `Coupon '${appliedCouponCode}' has reached its maximum usage limit.`,
          );
        }
      }

      // Immediately reserve inventory at checkout to prevent overselling
      await this.inventoryService.reserveOrderInventory(created.id, undefined, tx);

      return created;
    });

    if (this.notificationsService) {
      try {
        await this.notificationsService.dispatchNotification(
          'ORDER_RECEIVED',
          {
            orderNumber: order.orderNumber,
            totalAmount: Number(order.totalAmount),
            status: order.status,
            customerPhone: customer?.phone,
            customerEmail: customer?.email,
          },
          customerId,
          customer?.phone,
          customer?.email ?? undefined,
        );
      } catch {
        // Non-blocking notification failure
      }
    }

    return {
      success: true,
      message: 'Order placed successfully.',
      order,
    };
  }

  async validateCoupon(dto: { code: string; subtotal: number }) {
    const normalizedCode = dto.code.trim().toUpperCase();
    const coupon = await this.prisma.coupon.findUnique({
      where: { code: normalizedCode },
    });

    if (!coupon || !coupon.isActive) {
      return {
        isValid: false,
        code: normalizedCode,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: 'Invalid or inactive coupon code.',
      };
    }

    const now = new Date();
    if (coupon.startsAt && now < coupon.startsAt) {
      return {
        isValid: false,
        code: normalizedCode,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: `Coupon '${normalizedCode}' is not active yet.`,
      };
    }
    if (coupon.expiresAt && now > coupon.expiresAt) {
      return {
        isValid: false,
        code: normalizedCode,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: `Coupon '${normalizedCode}' has expired.`,
      };
    }
    if (coupon.usageLimit !== null && coupon.usedCount >= coupon.usageLimit) {
      return {
        isValid: false,
        code: normalizedCode,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: `Coupon '${normalizedCode}' has reached its maximum usage limit.`,
      };
    }

    const minOrder = Number(coupon.minOrderAmount);
    if (dto.subtotal < minOrder) {
      return {
        isValid: false,
        code: normalizedCode,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: `Coupon '${normalizedCode}' requires a minimum order value of ₹${minOrder.toFixed(0)}.`,
      };
    }

    const value = Number(coupon.discountValue);
    let discount = 0.0;
    if (coupon.discountType === 'PERCENTAGE') {
      const cap =
        coupon.maxDiscountAmount !== null
          ? Number(coupon.maxDiscountAmount)
          : Infinity;
      discount = Math.min((dto.subtotal * value) / 100, cap);
    } else {
      discount = Math.min(value, dto.subtotal);
    }

    discount = parseFloat(discount.toFixed(2));
    const payable = parseFloat(Math.max(0, dto.subtotal - discount).toFixed(2));

    return {
      isValid: true,
      couponId: coupon.id,
      usageLimit: coupon.usageLimit,
      code: normalizedCode,
      discountType: coupon.discountType,
      discountValue: value,
      discountAmount: discount,
      payableAmount: payable,
      message: `${coupon.description || `Coupon ${normalizedCode}`} applied! Saved ₹${discount.toFixed(2)}.`,
    };
  }

  async cancelCustomerOrder(orderId: string, customerId: string, reason?: string) {
    const order = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: { customer: true },
    });
    if (!order || order.customerId !== customerId) {
      throw new NotFoundException('Order not found.');
    }
    if (order.status === 'CANCELLED') {
      throw new BadRequestException('Order is already cancelled.');
    }
    if (
      !['RECEIVED', 'CONFIRMED', 'QUEUED', 'PREPARING'].includes(order.status) ||
      !['PENDING_DISPATCH', 'PACKED'].includes(order.shipmentStatus)
    ) {
      throw new BadRequestException(
        'Order has already been shipped or delivered and cannot be cancelled directly.',
      );
    }

    const cancelReason = reason?.trim() || 'Cancelled by customer before dispatch';
    const updated = await this.prisma.$transaction(async (tx) => {
      await this.inventoryService.releaseOrderInventory(
        orderId,
        undefined,
        cancelReason,
        tx,
      );
      return tx.order.update({
        where: { id: orderId },
        data: {
          status: 'CANCELLED',
          shipmentStatus: 'CANCELLED',
          cancellationReason: cancelReason,
          cancelledAt: new Date(),
        },
        include: { items: true, deliveryAddress: true, shippingZone: true },
      });
    });

    if (this.notificationsService) {
      try {
        await this.notificationsService.dispatchNotification(
          'ORDER_CANCELLED',
          {
            orderNumber: updated.orderNumber,
            reason: cancelReason,
            status: updated.status,
            customerPhone: order.customer?.phone,
          },
          customerId,
          order.customer?.phone,
          order.customer?.email ?? undefined,
        );
      } catch {}
    }

    return updated;
  }

  async requestCustomerReturn(orderId: string, customerId: string, reason: string) {
    const order = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: { customer: true },
    });
    if (!order || order.customerId !== customerId) {
      throw new NotFoundException('Order not found.');
    }
    if (order.status !== 'DELIVERED') {
      throw new BadRequestException('Returns can only be requested for delivered orders.');
    }
    if (order.returnStatus !== 'NONE') {
      throw new BadRequestException(
        `A return is already in status ${order.returnStatus}.`,
      );
    }

    const updated = await this.prisma.order.update({
      where: { id: orderId },
      data: {
        returnStatus: 'REQUESTED',
        returnReason: reason.trim(),
        returnRequestedAt: new Date(),
      },
      include: { items: true, deliveryAddress: true, shippingZone: true },
    });

    if (this.notificationsService) {
      try {
        await this.notificationsService.dispatchNotification(
          'RETURN_REQUESTED',
          {
            orderNumber: updated.orderNumber,
            reason: reason.trim(),
            status: 'RETURN_REQUESTED',
            customerPhone: order.customer?.phone,
          },
          customerId,
          order.customer?.phone,
          order.customer?.email ?? undefined,
        );
      } catch {}
    }

    return updated;
  }

  async getCustomerOrders(customerId: string) {
    return this.prisma.order.findMany({
      where: { customerId },
      include: {
        items: true,
        deliveryAddress: true,
        shippingZone: true,
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getOrderById(orderId: string, customerId?: string) {
    const order = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: {
        items: true,
        deliveryAddress: true,
        shippingZone: true,
      },
    });

    if (!order) {
      throw new NotFoundException(`Order '${orderId}' not found.`);
    }

    if (customerId && order.customerId !== customerId) {
      throw new ForbiddenException('Access denied. You do not have permission to view this order.');
    }

    return order;
  }
}
