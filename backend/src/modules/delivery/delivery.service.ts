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
    const settings = await this.prisma.platformSetting.findMany({
      where: {
        key: {
          in: [
            DELIVERY_SETTING_KEYS.RADIUS_ENABLED,
            DELIVERY_SETTING_KEYS.RADIUS_KM,
            DELIVERY_SETTING_KEYS.CHARGE_AMOUNT,
          ],
        },
      },
    });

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

    const deliveryChargeAmount =
      !isNaN(parsedCharge) && parsedCharge >= 0
        ? parsedCharge
        : DEFAULT_DELIVERY_CONFIG.temporaryDefaultDeliveryCharge;

    const freeDeliveryThreshold = 499.0;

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

  async validateEligibility(_dto: ValidateAddressDto) {
    const config = await this.getDeliveryConfig();
    return {
      isEligible: true,
      deliveryRadiusEnabled: config.deliveryRadiusEnabled,
      distanceKm: 0,
      maxAllowedRadiusKm: config.deliveryRadiusKm,
      deliveryChargeAmount: config.deliveryChargeAmount,
      deliverableDivisions: config.deliverableDivisions,
      kitchen: null,
      message: 'Standard courier shipping is available for this address.',
    };
  }

  // -------------------------------------------------------------
  // STANDARD COURIER SHIPPING ZONES & QUOTES
  // -------------------------------------------------------------

  async getShippingZones(includeInactive = false) {
    return this.prisma.shippingZone.findMany({
      where: includeInactive ? {} : { isActive: true },
      orderBy: [{ isDefault: 'desc' }, { name: 'asc' }],
    });
  }

  async createShippingZone(dto: {
    code: string;
    name: string;
    pincodePrefixes?: string[];
    states?: string[];
    shippingFee?: number;
    freeShippingThreshold?: number;
    estimatedDaysMin?: number;
    estimatedDaysMax?: number;
    isDefault?: boolean;
    isActive?: boolean;
  }) {
    const code = dto.code.trim().toUpperCase();
    const existing = await this.prisma.shippingZone.findUnique({ where: { code } });
    if (existing) {
      throw new BadRequestException(`Shipping zone with code "${code}" already exists.`);
    }
    if (dto.isDefault) {
      await this.prisma.shippingZone.updateMany({ data: { isDefault: false } });
    }
    return this.prisma.shippingZone.create({
      data: {
        code,
        name: dto.name.trim(),
        pincodePrefixes: (dto.pincodePrefixes ?? []).map((p) => p.trim()).filter(Boolean),
        states: (dto.states ?? []).map((s) => s.trim()).filter(Boolean),
        shippingFee: dto.shippingFee ?? 49.0,
        freeShippingThreshold: dto.freeShippingThreshold ?? 499.0,
        estimatedDaysMin: dto.estimatedDaysMin ?? 2,
        estimatedDaysMax: dto.estimatedDaysMax ?? 5,
        isDefault: dto.isDefault ?? false,
        isActive: dto.isActive ?? true,
      },
    });
  }

  async updateShippingZone(
    id: string,
    dto: {
      name?: string;
      pincodePrefixes?: string[];
      states?: string[];
      shippingFee?: number;
      freeShippingThreshold?: number;
      estimatedDaysMin?: number;
      estimatedDaysMax?: number;
      isDefault?: boolean;
      isActive?: boolean;
    },
  ) {
    const existing = await this.prisma.shippingZone.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('Shipping zone not found.');
    if (dto.isDefault) {
      await this.prisma.shippingZone.updateMany({
        where: { id: { not: id } },
        data: { isDefault: false },
      });
    }
    return this.prisma.shippingZone.update({
      where: { id },
      data: {
        ...(dto.name !== undefined ? { name: dto.name.trim() } : {}),
        ...(dto.pincodePrefixes !== undefined
          ? { pincodePrefixes: dto.pincodePrefixes.map((p) => p.trim()).filter(Boolean) }
          : {}),
        ...(dto.states !== undefined
          ? { states: dto.states.map((s) => s.trim()).filter(Boolean) }
          : {}),
        ...(dto.shippingFee !== undefined ? { shippingFee: dto.shippingFee } : {}),
        ...(dto.freeShippingThreshold !== undefined
          ? { freeShippingThreshold: dto.freeShippingThreshold }
          : {}),
        ...(dto.estimatedDaysMin !== undefined
          ? { estimatedDaysMin: dto.estimatedDaysMin }
          : {}),
        ...(dto.estimatedDaysMax !== undefined
          ? { estimatedDaysMax: dto.estimatedDaysMax }
          : {}),
        ...(dto.isDefault !== undefined ? { isDefault: dto.isDefault } : {}),
        ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
      },
    });
  }

  async calculateShippingQuote(input: {
    pincode?: string;
    state?: string;
    subtotal?: number;
  }) {
    const cleanPin = (input.pincode ?? '').trim();
    const cleanState = (input.state ?? '').trim().toLowerCase();
    const subtotal = Number(input.subtotal ?? 0);

    if (cleanPin && !/^\d{6}$/.test(cleanPin)) {
      return {
        serviceable: false,
        reason: 'Please enter a valid 6-digit pincode.',
        shippingZoneId: null,
        zoneCode: 'INVALID_PINCODE',
        zoneName: 'Unserviceable',
        baseShippingFee: 0,
        shippingFee: 0,
        freeShippingThreshold: 0,
        isFreeShipping: false,
        estimatedDaysMin: 0,
        estimatedDaysMax: 0,
      };
    }

    const zones = await this.prisma.shippingZone.findMany({
      where: { isActive: true },
      orderBy: [{ isDefault: 'desc' }, { name: 'asc' }],
    });

    let matched = zones.find((z) =>
      cleanPin &&
      z.pincodePrefixes.some((prefix) => cleanPin.startsWith(prefix.trim())),
    );
    if (!matched && cleanState) {
      matched = zones.find((z) =>
        z.states.some((s) => s.trim().toLowerCase() === cleanState),
      );
    }
    if (!matched) {
      matched = zones.find((z) => z.isDefault);
    }

    if (matched) {
      const baseFee = Number(matched.shippingFee);
      const freeThreshold = Number(matched.freeShippingThreshold);
      const isFreeShipping = subtotal >= freeThreshold;
      return {
        serviceable: true,
        shippingZoneId: matched.id,
        zoneCode: matched.code,
        zoneName: matched.name,
        baseShippingFee: baseFee,
        shippingFee: isFreeShipping ? 0.0 : baseFee,
        freeShippingThreshold: freeThreshold,
        isFreeShipping,
        estimatedDaysMin: matched.estimatedDaysMin,
        estimatedDaysMax: matched.estimatedDaysMax,
      };
    }

    if (zones.length > 0) {
      return {
        serviceable: false,
        reason: 'Shipping is not currently available for this pincode.',
        shippingZoneId: null,
        zoneCode: 'UNSERVICEABLE',
        zoneName: 'Unserviceable',
        baseShippingFee: 0,
        shippingFee: 0,
        freeShippingThreshold: 0,
        isFreeShipping: false,
        estimatedDaysMin: 0,
        estimatedDaysMax: 0,
      };
    }

    const fallback = await this.getDeliveryConfig();
    const isFreeShipping = subtotal >= fallback.freeDeliveryThreshold;
    return {
      serviceable: true,
      shippingZoneId: null,
      zoneCode: 'STANDARD',
      zoneName: 'Standard Courier Shipping',
      baseShippingFee: fallback.deliveryChargeAmount,
      shippingFee: isFreeShipping ? 0.0 : fallback.deliveryChargeAmount,
      freeShippingThreshold: fallback.freeDeliveryThreshold,
      isFreeShipping,
      estimatedDaysMin: 2,
      estimatedDaysMax: 5,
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

    const ordersCount = await this.prisma.order.count({
      where: { deliveryAddressId: addressId },
    });

    if (ordersCount > 0) {
      throw new BadRequestException(
        'This address is linked to an existing order and cannot be removed. Add or set another default address instead.',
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

}
