import { Injectable, BadRequestException, NotFoundException, ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { DeliveryService } from '../delivery/delivery.service';
import {
  CreateSubscriptionDto,
  CalculatePriceDto,
  PreviewScheduleDto,
  MutateDeliveryDto,
  PauseSubscriptionDto,
  SkipDeliveryDto,
  RenewSubscriptionDto,
  AdminCreatePlanDto,
  AdminUpdatePlanDto,
  AdminActivateSubscriptionDto,
  AdminUpdateGstDto,
} from './subscriptions.dto';

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const DEFAULT_MEAL_OPTIONS = [
  {
    sku: 'SALAD-AVOCADO-CRUNCH',
    name: 'Avocado Zest & Quinoa Crunch',
    category: 'READY_SALADS',
    calories: 395,
    protein: 26.0,
    dressing: 'Spices Roots Prebiotic Vinaigrette',
    image: 'assets/images/products/salad_avocado_crunch.png',
  },
  {
    sku: 'SALAD-PANEER-PROTEIN',
    name: 'Herb Grilled Paneer Protein Feast',
    category: 'READY_SALADS',
    calories: 440,
    protein: 29.5,
    dressing: 'Cold-Pressed Herb Lime Dressing',
    image: 'assets/images/products/salad_paneer_protein_feast.png',
  },
  {
    sku: 'BOWL-SMOKED-TOFU-TERIYAKI',
    name: 'Smoked Tofu Teriyaki Warm Bowl',
    category: 'HEALTHY_BOWLS',
    calories: 465,
    protein: 28.0,
    dressing: 'Spices Roots Low-GI Teriyaki Glaze',
    image: 'assets/images/products/bowl_smoked_tofu_teriyaki.png',
  },
  {
    sku: 'MEAL-MEDITERRANEAN-HARVEST',
    name: 'Chef Mediterranean Harvest Plate',
    category: 'FRESH_MEALS',
    calories: 480,
    protein: 34.0,
    dressing: 'Cold-Pressed Herb Emulsion',
    image: 'assets/images/categories/cat_fresh_meals.png',
  },
];

@Injectable()
export class SubscriptionsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly deliveryService: DeliveryService,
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

  // 1. Subscription Plans
  async getPlans() {
    return this.prisma.subscriptionPlan.findMany({
      where: { isActive: true },
      orderBy: [{ displayOrder: 'asc' }, { basePrice: 'asc' }],
    });
  }

  async getPlanById(idOrCode: string) {
    const isUuid = UUID_REGEX.test(idOrCode);
    const plan = isUuid
      ? await this.prisma.subscriptionPlan.findUnique({
          where: { id: idOrCode },
        })
      : await this.prisma.subscriptionPlan.findUnique({
          where: { code: idOrCode },
        });
    if (!plan || !plan.isActive) {
      throw new NotFoundException('Subscription plan not found or inactive.');
    }
    return plan;
  }

  // 2. Wellness Goals
  async getWellnessGoals() {
    return this.prisma.wellnessGoalConfig.findMany({
      where: { isActive: true },
      orderBy: { displayOrder: 'asc' },
    });
  }

  // Configurable GST Rate & Timezone Calculation
  async getGstRatePercent(): Promise<number> {
    const setting = await this.prisma.platformSetting.findUnique({
      where: { key: 'TAX_GST_RATE_PERCENT' },
    });
    if (setting && !isNaN(Number(setting.value))) {
      return Number(setting.value);
    }
    return 5.0; // Default configurable GST rate
  }

  async updateGstRatePercent(ratePercent: number): Promise<{ success: boolean; gstRate: number }> {
    await this.prisma.platformSetting.upsert({
      where: { key: 'TAX_GST_RATE_PERCENT' },
      update: { value: ratePercent.toString(), description: 'Active Goods and Services Tax percentage for meals' },
      create: { key: 'TAX_GST_RATE_PERCENT', value: ratePercent.toString(), description: 'Active Goods and Services Tax percentage for meals' },
    });
    return { success: true, gstRate: ratePercent };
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

    // Strict Asia/Kolkata (+05:30) ISO timestamp construction
    const cutoffIsoIST = `${cYear}-${cMonth}-${cDay}T${cutoffH}:${cutoffM}:00+05:30`;
    const cutoffTimestamp = new Date(cutoffIsoIST).getTime();
    const currentTimestamp = Date.now();

    const isPassed = currentTimestamp > cutoffTimestamp;
    const cutoffDesc = isSameDay
      ? `${cutoffH}:${cutoffM} IST same day`
      : `${cutoffH}:${cutoffM} IST previous day`;

    return { isPassed, cutoffTimeStr: cutoffDesc };
  }

  // 3. Server-Side Price & Discount Calculation
  async calculatePrice(dto: CalculatePriceDto) {
    const plan = await this.getPlanById(dto.planId);
    const basePrice = Number(plan.basePrice);
    const discountPct = Number(plan.discountPercentage || 0);

    let planDiscount = parseFloat(((basePrice * discountPct) / 100).toFixed(2));
    let couponDiscount = 0.0;

    if (dto.couponCode) {
      const code = dto.couponCode.trim().toUpperCase();
      if (code === 'FRESHBOLD') {
        couponDiscount = parseFloat((basePrice * 0.10).toFixed(2));
      }
    }

    const totalDiscount = Math.min(planDiscount + couponDiscount, basePrice * 0.50);
    const deliveryFee = Number(plan.deliveryFee || 0);
    const subtotal = basePrice - totalDiscount;

    const gstRate = await this.getGstRatePercent();
    const gst = parseFloat(((subtotal * gstRate) / 100).toFixed(2));
    const totalPayable = parseFloat((subtotal + deliveryFee + gst).toFixed(2));

    return {
      planId: plan.id,
      planName: plan.name,
      durationModel: plan.durationModel,
      totalEntitlement: plan.totalEntitlement,
      validityDays: plan.validityDays,
      basePrice,
      discountPercentage: discountPct,
      planDiscount,
      couponDiscount,
      totalDiscount,
      deliveryFee,
      gstRate,
      gst,
      totalPayable,
    };
  }

  // 4. Preview Delivery Schedule
  async previewSchedule(dto: PreviewScheduleDto) {
    const plan = await this.getPlanById(dto.planId);
    const startDate = new Date(dto.startDate);
    const schedule: Array<{
      date: string;
      dayOfWeek: number;
      dayName: string;
      mealSnapshot: any;
      status: string;
    }> = [];

    const dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

    if (plan.durationModel === 'CALENDAR_DAYS') {
      const expiryDate = new Date(startDate);
      expiryDate.setDate(expiryDate.getDate() + plan.validityDays);

      const current = new Date(startDate);
      let index = 0;
      while (current <= expiryDate && schedule.length < plan.totalEntitlement) {
        const day = current.getDay();
        if (day !== 0) { // Skip Sundays
          const dateStr = current.toISOString().split('T')[0];
          let meal = DEFAULT_MEAL_OPTIONS[index % DEFAULT_MEAL_OPTIONS.length];

          if (dto.mealSelectionModel === 'REPEAT_PATTERN' && dto.repeatPatternConfig?.meals) {
            meal = dto.repeatPatternConfig.meals[day.toString()] || meal;
          } else if (dto.mealSelectionModel === 'INDIVIDUAL_DAILY' && dto.dailyMeals) {
            const match = dto.dailyMeals.find((m) => m.date === dateStr);
            if (match) meal = match.mealSnapshot;
          }

          schedule.push({
            date: dateStr,
            dayOfWeek: day,
            dayName: dayNames[day],
            mealSnapshot: meal,
            status: 'SCHEDULED',
          });
          index++;
        }
        current.setDate(current.getDate() + 1);
      }
    } else {
      // DELIVERY_COUNT model: generate exactly totalEntitlement scheduled deliveries
      const current = new Date(startDate);
      let count = 0;
      while (count < plan.totalEntitlement) {
        const day = current.getDay();
        if (day !== 0) { // Skip Sundays
          const dateStr = current.toISOString().split('T')[0];
          let meal = DEFAULT_MEAL_OPTIONS[count % DEFAULT_MEAL_OPTIONS.length];

          if (dto.mealSelectionModel === 'REPEAT_PATTERN' && dto.repeatPatternConfig?.meals) {
            meal = dto.repeatPatternConfig.meals[day.toString()] || meal;
          } else if (dto.mealSelectionModel === 'INDIVIDUAL_DAILY' && dto.dailyMeals) {
            const match = dto.dailyMeals.find((m) => m.date === dateStr);
            if (match) meal = match.mealSnapshot;
          }

          schedule.push({
            date: dateStr,
            dayOfWeek: day,
            dayName: dayNames[day],
            mealSnapshot: meal,
            status: 'SCHEDULED',
          });
          count++;
        }
        current.setDate(current.getDate() + 1);
      }
    }

    return {
      planId: plan.id,
      durationModel: plan.durationModel,
      totalEntitlement: plan.totalEntitlement,
      scheduledCount: schedule.length,
      schedule,
    };
  }

  // 5. Subscription Checkout & Creation (Payment Safety Enforced: strictly PENDING_PAYMENT)
  async createSubscription(customerId: string, dto: CreateSubscriptionDto) {
    // 0. Verify customer status is ACTIVE (Reject blocked/suspended customers)
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
    });
    if (customer && (customer.status === 'BLOCKED' || customer.status === 'SUSPENDED')) {
      throw new ForbiddenException(
        `Customer account is ${customer.status}: ${customer.statusReason || 'Please contact SALADOVA support.'}`,
      );
    }

    const plan = await this.getPlanById(dto.planId);

    // Address & 5km Horamavu Kitchen Geofence Validation
    let address = null;
    if (dto.deliveryAddressId) {
      address = await this.prisma.customerAddress.findUnique({
        where: { id: dto.deliveryAddressId },
      });
    } else if (dto.customerAddress) {
      const lat = dto.latitude ? String(dto.latitude) : '13.0298';
      const lng = dto.longitude ? String(dto.longitude) : '77.6599';
      address = await this.prisma.customerAddress.create({
        data: {
          customerId,
          label: 'HOME',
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

    // Delivery Slot & Capacity check
    const slot = await this.prisma.deliverySlot.findUnique({
      where: { id: dto.deliverySlotId },
    });
    if (!slot || !slot.isActive || slot.kitchenId !== kitchenId) {
      throw new BadRequestException('Selected delivery slot is invalid for the Horamavu launch kitchen.');
    }

    const startDate = new Date(dto.startDate);
    const expiryDate = new Date(startDate);
    expiryDate.setDate(expiryDate.getDate() + plan.validityDays);

    const subscriptionNumber = `SUB-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    // Generate scheduled deliveries with immutable snapshots
    const preview = await this.previewSchedule({
      planId: plan.id,
      startDate: dto.startDate,
      deliverySlotId: slot.id,
      mealSelectionModel: dto.mealSelectionModel,
      repeatPatternConfig: dto.repeatPatternConfig,
      dailyMeals: dto.dailyMeals,
    });

    const deliveriesData = preview.schedule.map((item) => ({
      deliverySlotId: slot.id,
      deliveryDate: new Date(item.date),
      status: 'SCHEDULED' as const,
      mealSnapshot: item.mealSnapshot,
    }));

    // Server-Side Price Calculation
    const pricing = await this.calculatePrice({ planId: plan.id });

    // Payment Safety Enforced: Subscription created as PENDING_PAYMENT, NEVER marked ACTIVE without payment confirmation
    const paymentStatus = 'PENDING';
    const subscriptionStatus = 'PENDING_PAYMENT';
    const paymentMethod = dto.paymentMethod ? dto.paymentMethod.toUpperCase() : 'UPI';

    const subscription = await this.prisma.subscription.create({
      data: {
        subscriptionNumber,
        customerId,
        planId: plan.id,
        deliveryAddressId: address.id,
        kitchenId,
        wellnessGoal: dto.wellnessGoal || 'EVERYDAY_WELLNESS',
        durationModel: plan.durationModel,
        totalEntitlement: plan.totalEntitlement,
        consumedDeliveries: 0,
        startDate,
        expiryDate,
        mealSelectionModel: dto.mealSelectionModel as any,
        repeatPatternConfig: dto.repeatPatternConfig ?? null,
        status: subscriptionStatus as any,
        paymentStatus: paymentStatus as any,
        paymentMethod,
        prepaidAmount: pricing.totalPayable,
        deliveries: {
          create: deliveriesData,
        },
      },
      include: {
        plan: true,
        deliveryAddress: true,
        kitchen: true,
        deliveries: {
          orderBy: { deliveryDate: 'asc' },
        },
      },
    });

    return {
      success: true,
      message: 'Subscription created and queued in pending payment state. Awaiting payment confirmation.',
      subscription,
      pricing,
    };
  }

  // 6. Customer Subscriptions List
  async getCustomerSubscriptions(customerId: string) {
    return this.prisma.subscription.findMany({
      where: { customerId },
      include: {
        plan: true,
        deliveryAddress: true,
        kitchen: true,
        _count: {
          select: { deliveries: true },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  // 7. Subscription Schedule Details
  async getSubscriptionDetails(
    subscriptionId: string,
    customerId?: string,
    isAdminOverride = false,
  ) {
    const sub = await this.prisma.subscription.findUnique({
      where: { id: subscriptionId },
      include: {
        plan: true,
        customer: true,
        deliveryAddress: true,
        kitchen: true,
        deliveries: {
          orderBy: { deliveryDate: 'asc' },
          include: { deliverySlot: true },
        },
        pauses: {
          orderBy: { createdAt: 'desc' },
        },
        skips: {
          orderBy: { createdAt: 'desc' },
        },
        renewals: {
          orderBy: { createdAt: 'desc' },
        },
      },
    });

    if (!sub) {
      throw new NotFoundException('Subscription not found.');
    }

    // Mandatory customer isolation enforcement unless explicitly called via AdminRbacGuard
    if (!isAdminOverride && (!customerId || sub.customerId !== customerId)) {
      throw new ForbiddenException(
        'Access denied: You do not have permission to view or modify this subscription.',
      );
    }

    return sub;
  }

  // 8. Individual Delivery Mutation (SWAP_MEAL, PAUSE, RESUME, SKIP) with Cutoff Enforcement
  async mutateDelivery(
    subscriptionId: string,
    deliveryDateStr: string,
    dto: MutateDeliveryDto,
    customerId?: string,
  ) {
    const sub = await this.getSubscriptionDetails(subscriptionId, customerId);

    const targetDate = new Date(deliveryDateStr);
    const delivery = await this.prisma.subscriptionDelivery.findUnique({
      where: {
        subscriptionId_deliveryDate: {
          subscriptionId: sub.id,
          deliveryDate: targetDate,
        },
      },
      include: { deliverySlot: true },
    });

    if (!delivery) {
      throw new NotFoundException(`No scheduled delivery found for date '${deliveryDateStr}'.`);
    }

    // Historical completed delivery immutability check
    if (['DELIVERED', 'DISPATCHED', 'COMPLETED'].includes(delivery.status)) {
      throw new BadRequestException(
        `Cannot modify delivery with status '${delivery.status}'. Historical completed deliveries are immutable.`,
      );
    }

    // Strict Asia/Kolkata timezone cutoff enforcement
    const cutoffCheck = this.isCutoffPassedForSlot(deliveryDateStr, delivery.deliverySlot);
    if (cutoffCheck.isPassed || delivery.isCutoffPassed) {
      throw new ForbiddenException(
        `Modification cutoff passed at ${cutoffCheck.cutoffTimeStr} (Asia/Kolkata). Kitchen preparation has commenced.`,
      );
    }

    let updatedStatus = delivery.status;
    let updatedMeal = delivery.mealSnapshot;

    if (dto.action === 'SKIP') {
      updatedStatus = 'SKIPPED';
      await this.prisma.subscriptionSkip.create({
        data: {
          subscriptionId: sub.id,
          deliveryDate: targetDate,
          reason: 'Customer initiated skip before cutoff',
        },
      });

      // DELIVERY_COUNT model: preserve entitlement by scheduling a compensatory delivery
      if (sub.durationModel === 'DELIVERY_COUNT') {
        const lastDelivery = await this.prisma.subscriptionDelivery.findFirst({
          where: { subscriptionId: sub.id },
          orderBy: { deliveryDate: 'desc' },
        });

        const nextDate = new Date(lastDelivery ? lastDelivery.deliveryDate : targetDate);
        nextDate.setDate(nextDate.getDate() + 1);
        while (nextDate.getDay() === 0) { // Skip Sunday
          nextDate.setDate(nextDate.getDate() + 1);
        }

        if (nextDate <= new Date(sub.expiryDate)) {
          await this.prisma.subscriptionDelivery.create({
            data: {
              subscriptionId: sub.id,
              deliverySlotId: delivery.deliverySlotId,
              deliveryDate: nextDate,
              status: 'SCHEDULED',
              mealSnapshot: delivery.mealSnapshot,
            },
          });
        }
      }

      await this.prisma.subscription.update({
        where: { id: sub.id },
        data: { skipCount: { increment: 1 } },
      });
    } else if (dto.action === 'PAUSE') {
      updatedStatus = 'PAUSED';
    } else if (dto.action === 'RESUME') {
      updatedStatus = 'SCHEDULED';
    } else if (dto.action === 'SWAP_MEAL') {
      if (!dto.newMealSnapshot) {
        throw new BadRequestException('newMealSnapshot required for SWAP_MEAL action.');
      }
      updatedMeal = { ...dto.newMealSnapshot, isCustomized: true };
    }

    const updated = await this.prisma.subscriptionDelivery.update({
      where: { id: delivery.id },
      data: {
        status: updatedStatus as any,
        mealSnapshot: updatedMeal,
      },
    });

    return {
      success: true,
      message: `Delivery for ${deliveryDateStr} updated to ${dto.action}.`,
      delivery: updated,
    };
  }

  // 9. Pause Subscription
  async pauseSubscription(subscriptionId: string, dto: PauseSubscriptionDto, customerId?: string) {
    const sub = await this.getSubscriptionDetails(subscriptionId, customerId);

    const start = new Date(dto.startDate);
    const end = new Date(dto.endDate);
    const diffTime = Math.abs(end.getTime() - start.getTime());
    const pauseDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24)) + 1;

    if (pauseDays > 14) {
      throw new BadRequestException('Maximum pause duration is 14 days per request.');
    }
    if (pauseDays < 1) {
      throw new BadRequestException('Minimum pause duration is 1 day.');
    }

    // Shift expiry date forward
    const newExpiry = new Date(sub.expiryDate);
    newExpiry.setDate(newExpiry.getDate() + pauseDays);

    await this.prisma.$transaction([
      this.prisma.subscriptionDelivery.updateMany({
        where: {
          subscriptionId: sub.id,
          deliveryDate: { gte: start, lte: end },
          status: 'SCHEDULED',
        },
        data: { status: 'PAUSED' },
      }),
      this.prisma.subscriptionPause.create({
        data: {
          subscriptionId: sub.id,
          startDate: start,
          endDate: end,
          pauseDays,
          reason: dto.reason || 'Customer requested pause',
        },
      }),
      this.prisma.subscription.update({
        where: { id: sub.id },
        data: {
          status: 'PAUSED',
          expiryDate: newExpiry,
          pauseCount: { increment: 1 },
        },
      }),
    ]);

    return {
      success: true,
      message: `Subscription paused for ${pauseDays} days. Expiry date extended to ${newExpiry.toISOString().split('T')[0]}.`,
      newExpiryDate: newExpiry,
    };
  }

  // 10. Resume Subscription
  async resumeSubscription(subscriptionId: string, customerId?: string) {
    const sub = await this.getSubscriptionDetails(subscriptionId, customerId);

    const today = new Date();
    await this.prisma.$transaction([
      this.prisma.subscriptionDelivery.updateMany({
        where: {
          subscriptionId: sub.id,
          deliveryDate: { gte: today },
          status: 'PAUSED',
        },
        data: { status: 'SCHEDULED' },
      }),
      this.prisma.subscription.update({
        where: { id: sub.id },
        data: { status: 'ACTIVE' },
      }),
    ]);

    return {
      success: true,
      message: 'Subscription resumed successfully. Upcoming deliveries scheduled.',
    };
  }

  // 11. Renewal Eligibility & Customer-Initiated Renewal
  async getRenewalEligibility(subscriptionId: string, customerId?: string) {
    const sub = await this.getSubscriptionDetails(subscriptionId, customerId);
    const plan = sub.plan;

    const remainingDeliveries = await this.prisma.subscriptionDelivery.count({
      where: {
        subscriptionId: sub.id,
        status: { in: ['SCHEDULED', 'PAUSED'] },
      },
    });

    return {
      subscriptionId: sub.id,
      subscriptionNumber: sub.subscriptionNumber,
      planName: plan.name,
      currentExpiryDate: sub.expiryDate,
      remainingDeliveries,
      isEligibleForRenewal: true,
      renewalPrice: Number(plan.basePrice),
      renewalEntitlement: plan.totalEntitlement,
      renewalValidityDays: plan.validityDays,
    };
  }

  async renewSubscription(subscriptionId: string, dto: RenewSubscriptionDto, customerId?: string) {
    const sub = await this.getSubscriptionDetails(subscriptionId, customerId);
    const targetPlan = dto.planId ? await this.getPlanById(dto.planId) : sub.plan;

    const previousExpiry = new Date(sub.expiryDate);
    const newExpiry = new Date(previousExpiry);
    newExpiry.setDate(newExpiry.getDate() + targetPlan.validityDays);

    const renewalNumber = `RNW-${Date.now().toString().slice(-6)}-${Math.floor(100 + Math.random() * 900)}`;

    const renewal = await this.prisma.subscriptionRenewal.create({
      data: {
        subscriptionId: sub.id,
        renewalNumber,
        previousExpiryDate: previousExpiry,
        newExpiryDate: newExpiry,
        additionalEntitlement: targetPlan.totalEntitlement,
        amountPaid: targetPlan.basePrice,
      },
    });

    await this.prisma.subscription.update({
      where: { id: sub.id },
      data: {
        expiryDate: newExpiry,
        totalEntitlement: { increment: targetPlan.totalEntitlement },
      },
    });

    return {
      success: true,
      message: 'Subscription renewed successfully by customer. Zero auto-debit applied.',
      renewal,
    };
  }

  // 12. Admin Subscription Management & Metrics
  async getAdminDashboardMetrics() {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const [statusGroups, scheduledToday] = await Promise.all([
      this.prisma.subscription.groupBy({
        by: ['status'],
        _count: { _all: true },
      }),
      this.prisma.subscriptionDelivery.count({
        where: {
          deliveryDate: today,
          status: { in: ['SCHEDULED', 'PREPARING'] },
        },
      }),
    ]);

    const counts = new Map<string, number>();
    let total = 0;
    for (const row of statusGroups) {
      counts.set(row.status, row._count._all);
      total += row._count._all;
    }

    return {
      total,
      active: counts.get('ACTIVE') ?? 0,
      pendingPayment: counts.get('PENDING_PAYMENT') ?? 0,
      paused: counts.get('PAUSED') ?? 0,
      expired: counts.get('EXPIRED') ?? 0,
      scheduledToday,
    };
  }

  async getAllSubscriptions(query?: { search?: string; status?: string }) {
    const where: any = {};
    if (query?.status) where.status = query.status;

    return this.prisma.subscription.findMany({
      where,
      include: {
        plan: true,
        customer: true,
        kitchen: true,
        deliveryAddress: true,
        _count: {
          select: { deliveries: true },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
  }

  async activateSubscription(id: string, adminUser?: any, dto?: AdminActivateSubscriptionDto) {
    const sub = await this.prisma.subscription.findUnique({
      where: { id },
      include: { plan: true, customer: true },
    });
    if (!sub) {
      throw new NotFoundException('Subscription not found.');
    }

    // Prevent repeated activation or duplicate payment confirmation
    if (sub.status === 'ACTIVE' && sub.paymentStatus === 'PAID') {
      throw new BadRequestException(`Subscription ${sub.subscriptionNumber} is already ACTIVE with verified payment.`);
    }

    const paymentMethod = dto?.paymentMethod?.toUpperCase() || sub.paymentMethod || 'MANUAL_VERIFIED';
    const paymentRef = dto?.paymentReference || 'OFFLINE_VERIFIED';
    if (!adminUser?.sub) {
      throw new ForbiddenException('Authenticated Admin context required to activate subscription.');
    }
    const verifiedBy = adminUser.fullName || adminUser.phone || adminUser.email || adminUser.sub;
    const adminId = adminUser.sub;

    const [updated] = await this.prisma.$transaction([
      this.prisma.subscription.update({
        where: { id },
        data: {
          status: 'ACTIVE',
          paymentStatus: 'PAID',
          paymentMethod,
        },
        include: { plan: true, customer: true },
      }),
      this.prisma.auditLog.create({
        data: {
          adminUserId: adminId,
          action: 'CONFIRM_SUBSCRIPTION_PAYMENT',
          resourceType: 'SUBSCRIPTION',
          resourceId: sub.id,
          diffJson: {
            subscriptionNumber: sub.subscriptionNumber,
            customerEmail: sub.customer.email || sub.customer.phone,
            planName: sub.plan.name,
            amountPaid: Number(sub.prepaidAmount),
            previousStatus: sub.status,
            newStatus: 'ACTIVE',
            previousPaymentStatus: sub.paymentStatus,
            newPaymentStatus: 'PAID',
            paymentMethod,
            paymentReference: paymentRef,
            verifiedBy,
            adminNotes: dto?.adminNotes || 'Operations administrator explicitly verified offline/UPI/bank transfer payment',
            verifiedAt: new Date().toISOString(),
          },
        },
      }),
    ]);

    return {
      success: true,
      message: `Subscription ${sub.subscriptionNumber} payment confirmed (${paymentMethod}: ${paymentRef}) and activated by ${verifiedBy}.`,
      subscription: updated,
    };
  }

  async createPlan(dto: AdminCreatePlanDto) {
    return this.prisma.subscriptionPlan.create({
      data: {
        code: dto.code,
        name: dto.name,
        description: dto.description ?? null,
        durationModel: dto.durationModel as any,
        totalEntitlement: dto.totalEntitlement,
        validityDays: dto.validityDays,
        basePrice: dto.basePrice,
        discountPercentage: dto.discountPercentage ?? 0.0,
        includedMealOptions: dto.includedMealOptions ?? null,
        deliveryFee: dto.deliveryFee ?? 0.0,
        displayOrder: dto.displayOrder ?? 0,
        isFeatured: dto.isFeatured ?? false,
        terms: dto.terms ?? null,
        isActive: true,
      },
    });
  }

  async updatePlan(id: string, dto: AdminUpdatePlanDto) {
    return this.prisma.subscriptionPlan.update({
      where: { id },
      data: {
        ...(dto.name && { name: dto.name }),
        ...(dto.description !== undefined && { description: dto.description }),
        ...(dto.basePrice && { basePrice: dto.basePrice }),
        ...(dto.discountPercentage !== undefined && { discountPercentage: dto.discountPercentage }),
        ...(dto.totalEntitlement && { totalEntitlement: dto.totalEntitlement }),
        ...(dto.validityDays && { validityDays: dto.validityDays }),
        ...(dto.isActive !== undefined && { isActive: dto.isActive }),
        ...(dto.isFeatured !== undefined && { isFeatured: dto.isFeatured }),
      },
    });
  }

  async getRules() {
    return this.prisma.subscriptionRule.findMany();
  }
}
