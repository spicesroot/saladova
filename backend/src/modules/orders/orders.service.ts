import { Injectable, BadRequestException, NotFoundException, ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { DeliveryService } from '../delivery/delivery.service';
import { ByosService } from '../byos/byos.service';
import { validateAndPriceOrderConfiguration } from '../catalog/product-configuration.util';
import { CreateOrderDto } from './orders.dto';

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly deliveryService: DeliveryService,
    private readonly byosService: ByosService,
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
          fullName: name || 'Valued Saladova Customer',
          wellnessGoal: 'EVERYDAY_WELLNESS',
        },
      });
    } else if (name && (!customer.fullName || customer.fullName === 'Valued Saladova Customer')) {
      await this.prisma.customer.update({
        where: { id: customer.id },
        data: { fullName: name },
      });
    }
    return customer.id;
  }

  isCutoffPassedForSlot(
    deliveryDateStr: string,
    slot: { cutoffHour?: number | null; cutoffMinute?: number | null; cutoffSameDay?: boolean | null },
  ): { isPassed: boolean; cutoffTimeStr: string } {
    const dateOnly = deliveryDateStr.split('T')[0];
    const [yStr, mStr, dStr] = dateOnly.split('-');
    const year = parseInt(yStr, 10);
    const month = parseInt(mStr, 10);
    const day = parseInt(dStr, 10);

    const targetDate = new Date(Date.UTC(year, month - 1, day));
    const isSameDay = slot.cutoffSameDay === true;

    const cutoffDate = new Date(targetDate);
    if (!isSameDay) {
      cutoffDate.setUTCDate(cutoffDate.getUTCDate() - 1);
    }

    const cYear = cutoffDate.getUTCFullYear();
    const cMonth = String(cutoffDate.getUTCMonth() + 1).padStart(2, '0');
    const cDay = String(cutoffDate.getUTCDate()).padStart(2, '0');

    const cutoffH = String(slot.cutoffHour ?? 20).padStart(2, '0');
    const cutoffM = String(slot.cutoffMinute ?? 0).padStart(2, '0');

    const cutoffIsoIST = `${cYear}-${cMonth}-${cDay}T${cutoffH}:${cutoffM}:00+05:30`;
    const cutoffTimestamp = new Date(cutoffIsoIST).getTime();
    const currentTimestamp = Date.now();

    const isPassed = currentTimestamp > cutoffTimestamp;
    const cutoffDesc = isSameDay
      ? `${cutoffH}:${cutoffM} IST same day`
      : `${cutoffH}:${cutoffM} IST previous day`;

    return { isPassed, cutoffTimeStr: cutoffDesc };
  }

  async createOrder(customerId: string, dto: CreateOrderDto) {
    // 0. Verify customer status is ACTIVE (Reject blocked/suspended customers)
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
    });
    if (customer && (customer.status === 'BLOCKED' || customer.status === 'SUSPENDED')) {
      throw new ForbiddenException(
        `Customer account is ${customer.status}: ${customer.statusReason || 'Please contact SALADOVA support.'}`,
      );
    }

    // 1. Idempotency check: prevent duplicate submissions
    if (dto.idempotencyKey) {
      const existing = await this.prisma.order.findUnique({
        where: { idempotencyKey: dto.idempotencyKey },
        include: { items: true, deliveryAddress: true, deliverySlot: true, kitchen: true },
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

    // 2. Validate Address & 5km Kitchen Geofence
    let address = null;
    if (dto.deliveryAddressId) {
      address = await this.prisma.customerAddress.findUnique({
        where: { id: dto.deliveryAddressId },
      });
      if (!address || address.customerId !== customerId) {
        throw new BadRequestException('Invalid delivery address selected.');
      }
    } else if (dto.customerAddress) {
      // Find or create address for customer
      const lat = dto.latitude ? String(dto.latitude) : '13.0298';
      const lng = dto.longitude ? String(dto.longitude) : '77.6599';
      address = await this.prisma.customerAddress.create({
        data: {
          customerId,
          label: 'DELIVERY',
          flatHouse: dto.customerAddress,
          streetLandmark: 'Horamavu Service Corridor',
          postalCode: dto.pincode || '560043',
          latitude: lat,
          longitude: lng,
          contactPhone: dto.customerPhone || '9876543210',
          isDefault: true,
        },
      });
    }

    if (!address) {
      throw new BadRequestException('A valid delivery address is required.');
    }

    const eligibility = await this.deliveryService.validateEligibility({
      latitude: Number(address.latitude),
      longitude: Number(address.longitude),
    });
    if (!eligibility.isEligible || !eligibility.kitchen) {
      throw new BadRequestException(eligibility.message);
    }
    const kitchenId = eligibility.kitchen.id;

    // 3. Validate Delivery Preference (DELIVER_NOW vs SCHEDULED), Slot, Cutoff & Capacity
    const deliveryPreference = dto.deliveryPreference === 'DELIVER_NOW' ? 'DELIVER_NOW' : 'SCHEDULED';
    let slot = null;
    let targetDateStr = dto.deliveryDate ? dto.deliveryDate.split('T')[0] : '';

    if (deliveryPreference === 'DELIVER_NOW') {
      const options = await this.deliveryService.getOrderDeliveryOptions();
      if (!options.deliverNow.isAvailable || !options.deliverNow.earliestSlot) {
        throw new BadRequestException(
          options.deliverNow.reason || 'Immediate delivery is currently unavailable. Please schedule delivery.',
        );
      }
      targetDateStr = options.deliverNow.deliveryDate;
      slot = await this.prisma.deliverySlot.findUnique({
        where: { id: options.deliverNow.earliestSlot.id },
      });
    } else {
      if (!targetDateStr) {
        targetDateStr = new Date(Date.now() + 5.5 * 60 * 60 * 1000).toISOString().split('T')[0];
      }
      if (dto.deliverySlotId) {
        slot = await this.prisma.deliverySlot.findUnique({
          where: { id: dto.deliverySlotId },
        });
      } else {
        slot = await this.prisma.deliverySlot.findFirst({
          where: { kitchenId, isActive: true },
          orderBy: { startTime: 'asc' },
        });
      }
    }

    if (!slot || !slot.isActive || slot.kitchenId !== kitchenId) {
      throw new BadRequestException('Selected delivery slot is invalid for this kitchen.');
    }

    const cutoffCheck = this.isCutoffPassedForSlot(targetDateStr, slot);
    if (cutoffCheck.isPassed) {
      throw new BadRequestException(
        `Selected delivery slot cutoff has passed at ${cutoffCheck.cutoffTimeStr} (Asia/Kolkata). Please choose an upcoming slot.`,
      );
    }

    const targetDate = new Date(targetDateStr);
    const existingCount = await this.prisma.order.count({
      where: {
        deliverySlotId: slot.id,
        deliveryDate: targetDate,
        status: { not: 'CANCELLED' },
      },
    });
    if (existingCount >= slot.maxOrdersCapacity) {
      throw new BadRequestException('Selected delivery slot has reached full capacity. Please choose another slot.');
    }

    // 4. Fetch Products & Calculate Line Items with Immutable Snapshots
    let subtotal = 0;
    const orderItemsData = [];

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

      let unitPrice = 0;
      let unitSnapshot = 'portion';
      let itemNameSnapshot = item.name || 'Artisanal Bowl';
      let productId: string | null = null;
      let customConfigurationSnapshot: any = item.customConfiguration ?? null;

      const rawConfig = item.customConfiguration;
      const isByosItem =
        rawConfig &&
        typeof rawConfig === 'object' &&
        (rawConfig.type === 'BYOS' || Array.isArray(rawConfig.selections));

      if (isByosItem) {
        const rawSelections = Array.isArray(rawConfig.selections)
          ? rawConfig.selections
          : [];
        if (rawSelections.length === 0) {
          throw new BadRequestException(
            'Custom BYOS salad must include ingredient selections.',
          );
        }
        const normalizedSelections = rawSelections.map((s: any) => ({
          ingredientId: String(s.ingredientId ?? ''),
          portions: Number(s.portions ?? 1),
        }));
        const calc = await this.byosService.calculateCustomSalad({
          selections: normalizedSelections,
        });

        unitPrice = Number(calc.data.totalPrice);
        unitSnapshot = 'bowl';
        const customName =
          typeof rawConfig.saladName === 'string' &&
          rawConfig.saladName.trim().length > 0
            ? rawConfig.saladName.trim()
            : null;
        itemNameSnapshot = customName || item.name || 'Custom Build Your Own Salad';
        productId = null;

        customConfigurationSnapshot = {
          type: 'BYOS',
          saladName: itemNameSnapshot,
          baseSaladPrice: calc.data.baseSaladPrice,
          extraIngredientsPrice: calc.data.extraIngredientsPrice,
          unitPrice,
          totalWeightGrams: calc.data.totalWeightGrams,
          nutrition: calc.data.nutrition,
          selections: normalizedSelections,
          itemizedSummary: calc.data.itemizedSummary,
        };
      } else if (prod) {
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

    // 5. Configurable Delivery Fee from centralized DeliveryConfig (Admin-ready)
    const deliveryConfig = await this.deliveryService.getDeliveryConfig();
    const freeThreshold = deliveryConfig.freeDeliveryThreshold;
    const baseFee = deliveryConfig.deliveryChargeAmount;
    const deliveryFee = subtotal >= freeThreshold ? 0.0 : baseFee;

    // 5.1 Server-Side Coupon Validation & Discount Calculation
    let discountAmount = 0.0;
    if (dto.couponCode) {
      const couponCheck = await this.validateCoupon({
        code: dto.couponCode,
        subtotal,
      });
      if (couponCheck.isValid) {
        discountAmount = couponCheck.discountAmount;
      }
    }

    const totalAmount = parseFloat((subtotal - discountAmount + deliveryFee).toFixed(2));
    const orderNumber = `SLD-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    // 5.2 Payment Safety Enforced: Unpaid orders are PENDING, NEVER marked as PAID
    const paymentMethod = dto.paymentMethod ? dto.paymentMethod.toUpperCase() : 'UPI';
    const paymentStatus = 'PENDING';

    // 6. Create Order atomically with immutable snapshots
    const order = await this.prisma.order.create({
      data: {
        orderNumber,
        customerId,
        kitchenId,
        deliveryAddressId: address.id,
        deliverySlotId: slot.id,
        deliveryDate: targetDate,
        subtotalAmount: subtotal,
        deliveryFee,
        discountAmount,
        totalAmount,
        status: 'RECEIVED',
        paymentStatus,
        paymentMethod,
        idempotencyKey: dto.idempotencyKey ?? null,
        kitchenNotes: `[${deliveryPreference}]${dto.deliveryInstructions ? ` ${dto.deliveryInstructions.trim()}` : ''}`,
        items: {
          create: orderItemsData,
        },
      },
      include: {
        items: true,
        deliveryAddress: true,
        deliverySlot: true,
        kitchen: true,
      },
    });

    return {
      success: true,
      message: 'Order created successfully and queued for kitchen harvest dispatch.',
      order,
    };
  }

  async validateCoupon(dto: { code: string; subtotal: number }) {
    const normalizedCode = dto.code.trim().toUpperCase();

    // Standard promotion configuration (in production, sourced from DB promotion registry)
    const validPromotions: Record<string, { type: 'PERCENTAGE' | 'FLAT'; value: number; minOrder: number; maxDiscount: number; description: string }> = {
      'FRESHBOLD': {
        type: 'PERCENTAGE',
        value: 10,
        minOrder: 250.0,
        maxDiscount: 100.0,
        description: '10% Welcome Discount on Fresh Salads',
      },
      'ORGANIC50': {
        type: 'FLAT',
        value: 50.0,
        minOrder: 350.0,
        maxDiscount: 50.0,
        description: 'Flat ₹50 off on orders above ₹350',
      },
    };

    const promo = validPromotions[normalizedCode];
    if (!promo) {
      return {
        isValid: false,
        code: dto.code,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: 'Invalid or unrecognized coupon code.',
      };
    }

    if (dto.subtotal < promo.minOrder) {
      return {
        isValid: false,
        code: dto.code,
        discountAmount: 0.0,
        payableAmount: dto.subtotal,
        message: `Coupon '${dto.code}' requires a minimum order value of ₹${promo.minOrder.toFixed(0)}.`,
      };
    }

    let discount = 0.0;
    if (promo.type === 'PERCENTAGE') {
      discount = Math.min((dto.subtotal * promo.value) / 100, promo.maxDiscount);
    } else {
      discount = Math.min(promo.value, dto.subtotal);
    }

    discount = parseFloat(discount.toFixed(2));
    const payable = parseFloat((dto.subtotal - discount).toFixed(2));

    return {
      isValid: true,
      code: normalizedCode,
      discountType: promo.type,
      discountValue: promo.value,
      discountAmount: discount,
      payableAmount: payable,
      message: `${promo.description} applied! Saved ₹${discount.toFixed(2)}.`,
    };
  }

  async getCustomerOrders(customerId: string) {
    return this.prisma.order.findMany({
      where: { customerId },
      include: {
        items: true,
        deliveryAddress: true,
        deliverySlot: true,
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
        deliverySlot: true,
        kitchen: true,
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
