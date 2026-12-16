import { Injectable, BadRequestException, NotFoundException, ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { ValidateAddressDto, CreateAddressDto, UpdateAddressDto, UpdateDeliveryConfigDto } from './delivery.dto';

export const DELIVERY_SETTING_KEYS = {
  RADIUS_ENABLED: 'DELIVERY_RADIUS_ENABLED',
  RADIUS_KM: 'DELIVERY_RADIUS_KM',
  CHARGE_AMOUNT: 'DELIVERY_CHARGE_AMOUNT',
} as const;

export const DEFAULT_DELIVERY_CONFIG = {
  deliveryRadiusEnabled: false,
  deliveryRadiusKm: 100,
  // Isolated temporary default charge (₹) used when neither Admin setting nor kitchen baseDeliveryFee is set
  temporaryDefaultDeliveryCharge: 30,
  deliverableDivisions: ['FRESH_FOOD', 'NATURAL_PRODUCTS'] as const,
};

@Injectable()
export class DeliveryService {
  constructor(private readonly prisma: PrismaService) {}

  async getDeliveryConfig() {
    const [settings, activeKitchen] = await Promise.all([
      this.prisma.platformSetting.findMany({
        where: {
          key: {
            in: [
              DELIVERY_SETTING_KEYS.RADIUS_ENABLED,
              DELIVERY_SETTING_KEYS.RADIUS_KM,
              DELIVERY_SETTING_KEYS.CHARGE_AMOUNT,
            ],
          },
        },
      }),
      this.prisma.kitchen.findFirst({
        where: { isActive: true },
        select: { baseDeliveryFee: true, freeDeliveryThreshold: true },
      }),
    ]);

    const settingsMap = new Map(settings.map((s) => [s.key, s.value]));

    const rawEnabled = settingsMap.get(DELIVERY_SETTING_KEYS.RADIUS_ENABLED);
    const deliveryRadiusEnabled =
      rawEnabled !== undefined
        ? rawEnabled.toLowerCase() === 'true'
        : DEFAULT_DELIVERY_CONFIG.deliveryRadiusEnabled;

    const rawRadiusKm = settingsMap.get(DELIVERY_SETTING_KEYS.RADIUS_KM);
    const parsedRadiusKm = rawRadiusKm !== undefined ? Number(rawRadiusKm) : NaN;
    const deliveryRadiusKm =
      !isNaN(parsedRadiusKm) && parsedRadiusKm > 0
        ? parsedRadiusKm
        : DEFAULT_DELIVERY_CONFIG.deliveryRadiusKm;

    const rawCharge = settingsMap.get(DELIVERY_SETTING_KEYS.CHARGE_AMOUNT);
    const parsedCharge = rawCharge !== undefined ? Number(rawCharge) : NaN;
    const existingKitchenFee =
      activeKitchen?.baseDeliveryFee !== undefined && activeKitchen?.baseDeliveryFee !== null
        ? Number(activeKitchen.baseDeliveryFee)
        : NaN;

    const deliveryChargeAmount =
      !isNaN(parsedCharge) && parsedCharge >= 0
        ? parsedCharge
        : !isNaN(existingKitchenFee) && existingKitchenFee >= 0
          ? existingKitchenFee
          : DEFAULT_DELIVERY_CONFIG.temporaryDefaultDeliveryCharge;

    const freeDeliveryThreshold =
      activeKitchen?.freeDeliveryThreshold !== undefined &&
      activeKitchen?.freeDeliveryThreshold !== null
        ? Number(activeKitchen.freeDeliveryThreshold)
        : 499.0;

    return {
      deliveryRadiusEnabled,
      deliveryRadiusKm,
      deliveryChargeAmount,
      freeDeliveryThreshold,
      deliverableDivisions: [...DEFAULT_DELIVERY_CONFIG.deliverableDivisions],
    };
  }

  async updateDeliveryConfig(dto: UpdateDeliveryConfigDto) {
    if (dto.deliveryRadiusEnabled !== undefined) {
      await this.prisma.platformSetting.upsert({
        where: { key: DELIVERY_SETTING_KEYS.RADIUS_ENABLED },
        update: {
          value: String(dto.deliveryRadiusEnabled),
          description: 'Enable or disable kitchen delivery radius restrictions',
        },
        create: {
          key: DELIVERY_SETTING_KEYS.RADIUS_ENABLED,
          value: String(dto.deliveryRadiusEnabled),
          description: 'Enable or disable kitchen delivery radius restrictions',
        },
      });
    }

    if (dto.deliveryRadiusKm !== undefined) {
      await this.prisma.platformSetting.upsert({
        where: { key: DELIVERY_SETTING_KEYS.RADIUS_KM },
        update: {
          value: String(dto.deliveryRadiusKm),
          description: 'Maximum delivery radius in kilometres',
        },
        create: {
          key: DELIVERY_SETTING_KEYS.RADIUS_KM,
          value: String(dto.deliveryRadiusKm),
          description: 'Maximum delivery radius in kilometres',
        },
      });
    }

    if (dto.deliveryChargeAmount !== undefined) {
      await this.prisma.platformSetting.upsert({
        where: { key: DELIVERY_SETTING_KEYS.CHARGE_AMOUNT },
        update: {
          value: String(dto.deliveryChargeAmount),
          description: 'Configured customer delivery charge in INR',
        },
        create: {
          key: DELIVERY_SETTING_KEYS.CHARGE_AMOUNT,
          value: String(dto.deliveryChargeAmount),
          description: 'Configured customer delivery charge in INR',
        },
      });
    }

    return this.getDeliveryConfig();
  }

  calculateHaversineDistanceKm(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const toRad = (value: number) => (value * Math.PI) / 180;
    const R = 6371; // Earth radius in km

    const dLat = toRad(lat2 - lat1);
    const dLon = toRad(lon2 - lon1);

    const a =
      Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) * Math.sin(dLon / 2);

    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return parseFloat((R * c).toFixed(2));
  }

  async validateEligibility(dto: ValidateAddressDto) {
    const config = await this.getDeliveryConfig();
    const kitchens = await this.prisma.kitchen.findMany({
      where: { isActive: true },
    });

    if (kitchens.length === 0) {
      if (!config.deliveryRadiusEnabled) {
        return {
          isEligible: true,
          deliveryRadiusEnabled: config.deliveryRadiusEnabled,
          distanceKm: 0,
          maxAllowedRadiusKm: config.deliveryRadiusKm,
          deliveryChargeAmount: config.deliveryChargeAmount,
          deliverableDivisions: config.deliverableDivisions,
          kitchen: null,
          message:
            'Delivery available! (radius restriction disabled during testing).',
        };
      }
      return {
        isEligible: false,
        message: 'No operating kitchens currently active.',
      };
    }

    let nearestKitchen = null;
    let minDistance = Infinity;

    for (const k of kitchens) {
      const distance = this.calculateHaversineDistanceKm(
        Number(k.latitude),
        Number(k.longitude),
        dto.latitude,
        dto.longitude,
      );

      if (distance < minDistance) {
        minDistance = distance;
        nearestKitchen = k;
      }
    }

    const maxAllowedRadius = config.deliveryRadiusKm;
    const isEligible = !config.deliveryRadiusEnabled
      ? true
      : minDistance <= maxAllowedRadius;

    return {
      isEligible,
      deliveryRadiusEnabled: config.deliveryRadiusEnabled,
      distanceKm: minDistance,
      maxAllowedRadiusKm: maxAllowedRadius,
      deliveryChargeAmount: config.deliveryChargeAmount,
      deliverableDivisions: config.deliverableDivisions,
      kitchen: nearestKitchen
        ? {
            id: nearestKitchen.id,
            name: nearestKitchen.name,
            code: nearestKitchen.code,
          }
        : null,
      message: !config.deliveryRadiusEnabled
        ? `Delivery available! Distance ${minDistance}km (radius restriction disabled during testing).`
        : isEligible
          ? `Delivery available! Your address is ${minDistance}km from our kitchen.`
          : `Delivery is currently unavailable. Your address is ${minDistance}km away, which exceeds our ${maxAllowedRadius}km delivery limit.`,
    };
  }

  async createCustomerAddress(customerId: string, dto: CreateAddressDto) {
    const eligibility = await this.validateEligibility({
      latitude: dto.latitude,
      longitude: dto.longitude,
    });

    if (!eligibility.isEligible) {
      throw new BadRequestException(eligibility.message);
    }

    if (dto.isDefault) {
      await this.prisma.customerAddress.updateMany({
        where: { customerId },
        data: { isDefault: false },
      });
    }

    return this.prisma.customerAddress.create({
      data: {
        customerId,
        label: dto.label,
        flatHouse: dto.flatHouse,
        streetLandmark: dto.streetLandmark,
        postalCode: dto.postalCode,
        latitude: dto.latitude,
        longitude: dto.longitude,
        contactPhone: dto.contactPhone,
        isDefault: dto.isDefault ?? false,
      },
    });
  }

  async getCustomerAddresses(customerId: string) {
    return this.prisma.customerAddress.findMany({
      where: { customerId },
      orderBy: [{ isDefault: 'desc' }, { createdAt: 'desc' }],
    });
  }

  async updateCustomerAddress(customerId: string, addressId: string, dto: UpdateAddressDto) {
    const existing = await this.prisma.customerAddress.findUnique({
      where: { id: addressId },
    });
    if (!existing) {
      throw new NotFoundException('Address not found.');
    }
    if (existing.customerId !== customerId) {
      throw new ForbiddenException('You do not have permission to modify this address.');
    }

    const nextLat = dto.latitude ?? Number(existing.latitude);
    const nextLng = dto.longitude ?? Number(existing.longitude);
    if (dto.latitude !== undefined || dto.longitude !== undefined) {
      const eligibility = await this.validateEligibility({
        latitude: nextLat,
        longitude: nextLng,
      });
      if (!eligibility.isEligible) {
        throw new BadRequestException(eligibility.message);
      }
    }

    if (dto.isDefault === true) {
      await this.prisma.customerAddress.updateMany({
        where: { customerId, id: { not: addressId } },
        data: { isDefault: false },
      });
    }

    return this.prisma.customerAddress.update({
      where: { id: addressId },
      data: {
        ...(dto.label !== undefined ? { label: dto.label.trim() } : {}),
        ...(dto.flatHouse !== undefined ? { flatHouse: dto.flatHouse.trim() } : {}),
        ...(dto.streetLandmark !== undefined ? { streetLandmark: dto.streetLandmark.trim() } : {}),
        ...(dto.postalCode !== undefined ? { postalCode: dto.postalCode.trim() } : {}),
        ...(dto.latitude !== undefined ? { latitude: dto.latitude } : {}),
        ...(dto.longitude !== undefined ? { longitude: dto.longitude } : {}),
        ...(dto.contactPhone !== undefined ? { contactPhone: dto.contactPhone.trim() } : {}),
        ...(dto.isDefault !== undefined ? { isDefault: dto.isDefault } : {}),
      },
    });
  }

  async deleteCustomerAddress(customerId: string, addressId: string) {
    const existing = await this.prisma.customerAddress.findUnique({
      where: { id: addressId },
    });
    if (!existing) {
      throw new NotFoundException('Address not found.');
    }
    if (existing.customerId !== customerId) {
      throw new ForbiddenException('You do not have permission to delete this address.');
    }

    const [ordersCount, subsCount] = await Promise.all([
      this.prisma.order.count({ where: { deliveryAddressId: addressId } }),
      this.prisma.subscription.count({ where: { deliveryAddressId: addressId } }),
    ]);

    if (ordersCount > 0 || subsCount > 0) {
      throw new BadRequestException(
        'This address is linked to an existing order or subscription and cannot be removed. Add or set another default address instead.',
      );
    }

    await this.prisma.customerAddress.delete({
      where: { id: addressId },
    });

    if (existing.isDefault) {
      const nextDefault = await this.prisma.customerAddress.findFirst({
        where: { customerId },
        orderBy: { createdAt: 'desc' },
      });
      if (nextDefault) {
        await this.prisma.customerAddress.update({
          where: { id: nextDefault.id },
          data: { isDefault: true },
        });
      }
    }

    return {
      success: true,
      message: 'Address deleted successfully.',
    };
  }

  async getActiveKitchen() {
    const kitchen = await this.prisma.kitchen.findFirst({
      where: { isActive: true },
      include: { deliveryZones: true, deliverySlots: { where: { isActive: true } } },
    });
    if (!kitchen) {
      throw new BadRequestException('No operating kitchen currently active.');
    }
    return kitchen;
  }

  async getDeliverySlots(kitchenId?: string, targetDateStr?: string) {
    let targetKitchenId = kitchenId;
    if (!targetKitchenId) {
      const active = await this.prisma.kitchen.findFirst({
        where: { isActive: true },
      });
      targetKitchenId = active?.id;
    }

    if (!targetKitchenId) return [];

    const slots = await this.prisma.deliverySlot.findMany({
      where: {
        kitchenId: targetKitchenId,
        isActive: true,
      },
      orderBy: { startTime: 'asc' },
    });

    const targetDate = targetDateStr ? new Date(targetDateStr) : new Date();

    const results = [];
    for (const slot of slots) {
      const bookedCount = await this.prisma.order.count({
        where: {
          deliverySlotId: slot.id,
          deliveryDate: targetDate,
          status: { not: 'CANCELLED' },
        },
      });

      const remainingCapacity = Math.max(0, slot.maxOrdersCapacity - bookedCount);
      const isAvailable = remainingCapacity > 0;

      results.push({
        id: slot.id,
        name: slot.name,
        startTime: slot.startTime,
        endTime: slot.endTime,
        cutoffHour: slot.cutoffHour,
        maxCapacity: slot.maxOrdersCapacity,
        bookedCount,
        remainingCapacity,
        isAvailable,
      });
    }

    return results;
  }

  private getIstNow(): Date {
    return new Date(Date.now() + 5.5 * 60 * 60 * 1000);
  }

  private parseHhMmToMinutes(timeStr?: string | null): number {
    if (!timeStr) return 0;
    const parts = timeStr.split(':');
    const h = parseInt(parts[0] || '0', 10);
    const m = parseInt(parts[1] || '0', 10);
    return (isNaN(h) ? 0 : h) * 60 + (isNaN(m) ? 0 : m);
  }

  private isSlotCutoffPassedIst(
    deliveryDateStr: string,
    slot: { cutoffHour?: number | null; cutoffMinute?: number | null; cutoffSameDay?: boolean | null },
  ): { isPassed: boolean; cutoffTimeStr: string } {
    const dateOnly = deliveryDateStr.split('T')[0];
    const [yStr, mStr, dStr] = dateOnly.split('-');
    const targetDate = new Date(
      Date.UTC(parseInt(yStr, 10), parseInt(mStr, 10) - 1, parseInt(dStr, 10)),
    );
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
    const isPassed = Date.now() > new Date(cutoffIsoIST).getTime();
    const cutoffDesc = isSameDay
      ? `${cutoffH}:${cutoffM} IST same day`
      : `${cutoffH}:${cutoffM} IST previous day`;

    return { isPassed, cutoffTimeStr: cutoffDesc };
  }

  private isOperatingDay(kitchen: { operatingDays?: any }, dateStr: string): boolean {
    if (!Array.isArray(kitchen.operatingDays) || kitchen.operatingDays.length === 0) {
      return true;
    }
    const d = new Date(`${dateStr}T00:00:00Z`);
    const days = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
    const dayCode = days[d.getUTCDay()];
    const normalized = kitchen.operatingDays.map((v: any) => String(v).toUpperCase().slice(0, 3));
    return normalized.includes(dayCode);
  }

  async getOrderDeliveryOptions(targetDateStr?: string) {
    const kitchen = await this.prisma.kitchen.findFirst({
      where: { isActive: true },
      include: {
        deliverySlots: {
          where: { isActive: true },
          orderBy: { startTime: 'asc' },
        },
      },
    });

    const istNow = this.getIstNow();
    const todayIstStr = istNow.toISOString().split('T')[0];
    const nowIstMinutes = istNow.getUTCHours() * 60 + istNow.getUTCMinutes();

    if (!kitchen) {
      return {
        deliverNow: {
          isAvailable: false,
          deliveryDate: todayIstStr,
          earliestSlot: null,
          reason: 'No operating kitchen is currently active. Immediate delivery is unavailable.',
        },
        scheduledDelivery: {
          selectedDate: targetDateStr || todayIstStr,
          availableDates: [],
          slots: [],
        },
      };
    }

    const availableDates: Array<{ date: string; isToday: boolean }> = [];
    for (let i = 0; i < 7; i++) {
      const candidate = new Date(Date.UTC(istNow.getUTCFullYear(), istNow.getUTCMonth(), istNow.getUTCDate() + i));
      const candidateStr = candidate.toISOString().split('T')[0];
      if (this.isOperatingDay(kitchen, candidateStr)) {
        availableDates.push({
          date: candidateStr,
          isToday: i === 0,
        });
      }
    }

    const requestedDate = (targetDateStr || todayIstStr).split('T')[0];
    const validSelectedDate =
      requestedDate >= todayIstStr && this.isOperatingDay(kitchen, requestedDate)
        ? requestedDate
        : (availableDates[0]?.date ?? todayIstStr);

    const buildSlotsForDate = async (dateStr: string) => {
      const dateObj = new Date(dateStr);
      const isToday = dateStr === todayIstStr;
      const list = [];
      for (const slot of kitchen.deliverySlots) {
        const bookedCount = await this.prisma.order.count({
          where: {
            deliverySlotId: slot.id,
            deliveryDate: dateObj,
            status: { not: 'CANCELLED' },
          },
        });
        const remainingCapacity = Math.max(0, slot.maxOrdersCapacity - bookedCount);
        const cutoff = this.isSlotCutoffPassedIst(dateStr, slot);
        const endMinutes = this.parseHhMmToMinutes(slot.endTime);
        const isExpiredToday = isToday && nowIstMinutes >= endMinutes;
        const isSelectable = remainingCapacity > 0 && !cutoff.isPassed && !isExpiredToday;

        let unavailableReason: string | null = null;
        if (remainingCapacity <= 0) {
          unavailableReason = 'Slot capacity reached';
        } else if (cutoff.isPassed || isExpiredToday) {
          unavailableReason = `Cutoff closed (${cutoff.cutoffTimeStr})`;
        }

        list.push({
          id: slot.id,
          name: slot.name,
          startTime: slot.startTime,
          endTime: slot.endTime,
          cutoffDescription: cutoff.cutoffTimeStr,
          remainingCapacity,
          maxCapacity: slot.maxOrdersCapacity,
          isSelectable,
          unavailableReason,
        });
      }
      return list;
    };

    const todaySlots = await buildSlotsForDate(todayIstStr);
    const scheduledSlots =
      validSelectedDate === todayIstStr
        ? todaySlots
        : await buildSlotsForDate(validSelectedDate);

    // Evaluate real immediate delivery eligibility from active kitchen hours, capacity, and today slots
    const openMinutes = this.parseHhMmToMinutes(kitchen.openingTime);
    const closeMinutes = this.parseHhMmToMinutes(kitchen.closingTime);
    const withinKitchenHours = nowIstMinutes >= openMinutes && nowIstMinutes < closeMinutes;
    const isTodayOperating = this.isOperatingDay(kitchen, todayIstStr);

    const todayTotalOrders = await this.prisma.order.count({
      where: {
        kitchenId: kitchen.id,
        deliveryDate: new Date(todayIstStr),
        status: { not: 'CANCELLED' },
      },
    });
    const hasDailyCapacity = todayTotalOrders < kitchen.dailyCapacityOrders;
    const earliestTodaySlot = todaySlots.find((s) => s.isSelectable) ?? null;

    let deliverNowAvailable = true;
    let deliverNowReason: string | null = null;

    if (!isTodayOperating || !withinKitchenHours) {
      deliverNowAvailable = false;
      deliverNowReason = `Kitchen operates ${kitchen.openingTime} – ${kitchen.closingTime} IST. Please schedule delivery.`;
    } else if (!hasDailyCapacity) {
      deliverNowAvailable = false;
      deliverNowReason = 'Daily kitchen order capacity is full for today. Please schedule an upcoming date.';
    } else if (!earliestTodaySlot) {
      deliverNowAvailable = false;
      deliverNowReason = 'Today’s dispatch windows have closed their cutoffs. Please choose Schedule Delivery.';
    }

    return {
      kitchenId: kitchen.id,
      kitchenName: kitchen.name,
      deliverNow: {
        isAvailable: deliverNowAvailable,
        deliveryDate: todayIstStr,
        earliestSlot: earliestTodaySlot,
        reason: deliverNowReason,
      },
      scheduledDelivery: {
        selectedDate: validSelectedDate,
        availableDates,
        slots: scheduledSlots,
      },
    };
  }
}
