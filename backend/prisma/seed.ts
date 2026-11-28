import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  console.log('[SALADOVA Seed] Initializing database seed...');

  // 1. Seed Primary Phase 1 Admin Roles (Owner/Admin and Staff) + preserve legacy role rows
  const roles = [
    {
      name: 'Owner/Admin',
      description: 'Full administrative access across operations, settings, CMS, and Admin user management',
      permissions: { all: true },
    },
    {
      name: 'Staff',
      description: 'Restricted operational access (Dashboard, Orders, Customers view, Kitchen, Inventory, Delivery)',
      permissions: {
        all: false,
        modules: ['dashboard', 'customers_read', 'orders', 'kitchen', 'inventory', 'delivery'],
      },
    },
    { name: 'Super Admin', description: 'Legacy Owner/Admin alias', permissions: { all: true } },
  ];

  const roleMap = new Map<string, string>();
  for (const r of roles) {
    const role = await prisma.adminRole.upsert({
      where: { name: r.name },
      update: { description: r.description, permissions: r.permissions as any },
      create: {
        name: r.name,
        description: r.description,
        permissions: r.permissions as any,
      },
    });
    roleMap.set(r.name, role.id);
  }

  // 2. Seed Pre-Authorised OTP-Only Admin Users (Preserve existing Super Admin record, no password/TOTP login dependency)
  const existingDefaultAdmin = await prisma.adminUser.findUnique({
    where: { email: 'admin@saladova.com' },
  });
  if (existingDefaultAdmin) {
    await prisma.adminUser.update({
      where: { id: existingDefaultAdmin.id },
      data: {
        phone: existingDefaultAdmin.phone ?? '+919876540000',
        fullName: existingDefaultAdmin.fullName || 'SALADOVA Owner',
        roleId: roleMap.get('Owner/Admin')!,
        mfaEnabled: false,
      },
    });
  } else {
    await prisma.adminUser.upsert({
      where: { phone: '+919876540000' },
      update: { roleId: roleMap.get('Owner/Admin')!, isActive: true },
      create: {
        phone: '+919876540000',
        email: 'admin@saladova.com',
        fullName: 'SALADOVA Owner',
        roleId: roleMap.get('Owner/Admin')!,
        isActive: true,
        mfaEnabled: false,
      },
    });
  }

  await prisma.adminUser.upsert({
    where: { phone: '+919876540099' },
    update: {},
    create: {
      phone: '+919876540099',
      fullName: 'SALADOVA Kitchen Staff',
      roleId: roleMap.get('Staff')!,
      isActive: true,
      mfaEnabled: false,
    },
  });

  // 3. Seed Central Launch Kitchen (Horamavu, Bengaluru)
  const kitchen = await prisma.kitchen.upsert({
    where: { code: 'KITCHEN_BLR_HORAMAVU' },
    update: {
      name: 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)',
      latitude: 13.0298000,
      longitude: 77.6599000,
      serviceRadiusKm: 5.0,
      baseDeliveryFee: 30.00,
      freeDeliveryThreshold: 499.00,
    },
    create: {
      code: 'KITCHEN_BLR_HORAMAVU',
      name: 'SALADOVA Launch Cloud Kitchen (Horamavu, Bengaluru)',
      latitude: 13.0298000,
      longitude: 77.6599000,
      serviceRadiusKm: 5.0,
      baseDeliveryFee: 30.00,
      freeDeliveryThreshold: 499.00,
      isActive: true,
    },
  });

  // 3.1 Seed Delivery Zones
  const zones = [
    { name: 'Core Zone (0-3 km)', radiusKm: 3.0, baseFee: 20.0, freeThreshold: 399.0 },
    { name: 'Extended Zone (3-5 km)', radiusKm: 5.0, baseFee: 35.0, freeThreshold: 499.0 },
  ];
  for (const z of zones) {
    const existing = await prisma.deliveryZone.findFirst({
      where: { kitchenId: kitchen.id, name: z.name },
    });
    if (!existing) {
      await prisma.deliveryZone.create({
        data: {
          kitchenId: kitchen.id,
          name: z.name,
          radiusKm: z.radiusKm,
          baseDeliveryFee: z.baseFee,
          freeDeliveryThreshold: z.freeThreshold,
          isActive: true,
        },
      });
    }
  }

  // 4. Seed Delivery Slots with slot-specific configurable cutoffs
  const slots = [
    { name: 'Morning Refresh (Breakfast)', startTime: '07:30', endTime: '09:30', cutoffHour: 20, cutoffMinute: 0, cutoffSameDay: false },
    { name: 'Power Lunch', startTime: '12:00', endTime: '14:00', cutoffHour: 9, cutoffMinute: 30, cutoffSameDay: true },
    { name: 'Clean Dinner', startTime: '19:00', endTime: '21:00', cutoffHour: 16, cutoffMinute: 30, cutoffSameDay: true },
  ];

  for (const s of slots) {
    const existing = await prisma.deliverySlot.findFirst({
      where: { kitchenId: kitchen.id, name: s.name },
    });
    if (!existing) {
      await prisma.deliverySlot.create({
        data: {
          kitchenId: kitchen.id,
          name: s.name,
          startTime: s.startTime,
          endTime: s.endTime,
          cutoffHour: s.cutoffHour,
          cutoffMinute: s.cutoffMinute,
          cutoffSameDay: s.cutoffSameDay,
          maxOrdersCapacity: 60,
          isActive: true,
        },
      });
    }
  }

  // 4.1 Seed Platform Business Settings
  const settings = [
    { key: 'refund_policy', value: 'Cancellations of prepaid subscriptions issue pro-rata wallet credits for remaining unlocked deliveries.' },
    { key: 'default_delivery_radius_km', value: '5.0' },
    { key: 'support_phone', value: '+918049102800' },
    { key: 'byos_base_price', value: '249' },
  ];
  for (const st of settings) {
    await prisma.platformSetting.upsert({
      where: { key: st.key },
      update: { value: st.value },
      create: { key: st.key, value: st.value },
    });
  }

  // 5. Seed Product Categories
  const categoriesData = [
    { code: 'READY_SALADS', name: 'Ready-Made Gourmet Salads', displayOrder: 1 },
    { code: 'HEALTHY_BOWLS', name: 'Nutrient-Dense Warm Bowls', displayOrder: 2 },
    { code: 'FRESH_MEALS', name: 'Fresh Balanced Meals', displayOrder: 3 },
    { code: 'SPICES_ROOTS', name: 'Spices Roots Artisanal Pantry', displayOrder: 4 },
  ];

  const categoryMap = new Map();
  for (const c of categoriesData) {
    const cat = await prisma.category.upsert({
      where: { code: c.code },
      update: {},
      create: {
        code: c.code,
        name: c.name,
        displayOrder: c.displayOrder,
      },
    });
    categoryMap.set(c.code, cat.id);
  }

  // 6. Seed Baseline Products
  const productsData = [
    {
      sku: 'SALAD-AVOCADO-CRUNCH',
      categoryId: categoryMap.get('READY_SALADS'),
      name: 'Avocado Zest & Quinoa Crunch Salad',
      description: 'Organic Haas avocado, tri-color quinoa, Persian cucumbers, baby spinach, tossed in Spices Roots Coconut Vinaigrette.',
      productType: 'READY_SALAD',
      measurementType: 'FIXED_VARIANT',
      basePrice: 349.0,
      baseQuantity: 350,
      unitOfMeasure: 'g',
    },
    {
      sku: 'BOWL-SMOKED-TOFU-TERIYAKI',
      categoryId: categoryMap.get('HEALTHY_BOWLS'),
      name: 'Smoked Tofu & Edamame Macro Bowl',
      description: 'Marinated high-protein smoked tofu, warm brown rice, edamame pods, purple cabbage, toasted sesame seeds.',
      productType: 'HEALTHY_BOWL',
      measurementType: 'FIXED_VARIANT',
      basePrice: 389.0,
      baseQuantity: 400,
      unitOfMeasure: 'g',
    },
    {
      sku: 'SPICES-COCONUT-VINEGAR-500ML',
      categoryId: categoryMap.get('SPICES_ROOTS'),
      name: 'Spices Roots Raw Coconut Vinegar (with Mother)',
      description: 'Naturally fermented coconut sap, unfiltered, unpasteurized, rich in prebiotic amino acids.',
      productType: 'SPICES_ROOTS_PRODUCT',
      measurementType: 'FIXED_VARIANT',
      basePrice: 280.0,
      baseQuantity: 500,
      unitOfMeasure: 'ml',
    },
    {
      sku: 'SPICES-COCONUT-SUGAR-1KG',
      categoryId: categoryMap.get('SPICES_ROOTS'),
      name: 'Spices Roots Low-GI Organic Coconut Sugar',
      description: 'Unrefined, caramel-toned coconut flower nectar with low glycemic index (GI 35).',
      productType: 'SPICES_ROOTS_PRODUCT',
      measurementType: 'CUSTOM_INCREMENT',
      basePrice: 420.0,
      baseQuantity: 1000,
      unitOfMeasure: 'g',
      minQuantity: 250,
      maxQuantity: 2000,
      quantityStep: 250,
    },
  ];

  for (const p of productsData) {
    await prisma.product.upsert({
      where: { sku: p.sku },
      update: {},
      create: {
        sku: p.sku,
        categoryId: p.categoryId,
        name: p.name,
        description: p.description,
        productType: p.productType as any,
        measurementType: p.measurementType as any,
        basePrice: p.basePrice,
        baseQuantity: p.baseQuantity,
        unitOfMeasure: p.unitOfMeasure,
        minQuantity: (p as any).minQuantity ?? 1.0,
        maxQuantity: (p as any).maxQuantity ?? 10.0,
        quantityStep: (p as any).quantityStep ?? 1.0,
      },
    });
  }

  // 7. Seed BYOS Categories & Ingredients
  const byosCats = [
    { code: 'BASE_GREENS', name: 'Base Greens', isMandatory: true, min: 1, max: 2, order: 1 },
    { code: 'PROTEIN', name: 'High Protein Choice', isMandatory: true, min: 1, max: 2, order: 2 },
    { code: 'VEGGIES', name: 'Fresh Veggies & Fruits', isMandatory: false, min: 0, max: 4, order: 3 },
    { code: 'CRUNCH', name: 'Crunch & Toppings', isMandatory: false, min: 0, max: 2, order: 4 },
    { code: 'DRESSING', name: 'Spices Roots Dressing', isMandatory: true, min: 1, max: 1, order: 5 },
  ];

  for (const bc of byosCats) {
    const cat = await prisma.byosCategory.upsert({
      where: { code: bc.code },
      update: {},
      create: {
        code: bc.code,
        name: bc.name,
        isMandatory: bc.isMandatory,
        minSelections: bc.min,
        maxSelections: bc.max,
        displayOrder: bc.order,
      },
    });

    if (bc.code === 'BASE_GREENS') {
      await prisma.byosIngredient.createMany({
        skipDuplicates: true,
        data: [
          { byosCategoryId: cat.id, name: 'Crisp Romaine Lettuce', standardPortionQty: 80, calories: 15, proteinGrams: 1.2, carbsGrams: 2.8, fatsGrams: 0.3 },
          { byosCategoryId: cat.id, name: 'Baby Spinach Leaves', standardPortionQty: 60, calories: 14, proteinGrams: 1.7, carbsGrams: 2.2, fatsGrams: 0.2 },
          { byosCategoryId: cat.id, name: 'Hydroponic Arugula', standardPortionQty: 50, calories: 12, proteinGrams: 1.3, carbsGrams: 1.8, fatsGrams: 0.3 },
        ],
      });
    } else if (bc.code === 'PROTEIN') {
      await prisma.byosIngredient.createMany({
        skipDuplicates: true,
        data: [
          { byosCategoryId: cat.id, name: 'Herb Grilled Paneer', standardPortionQty: 100, extraPortionPrice: 60.0, calories: 265, proteinGrams: 18.0, carbsGrams: 3.5, fatsGrams: 20.0 },
          { byosCategoryId: cat.id, name: 'Smoked Organic Tofu', standardPortionQty: 100, extraPortionPrice: 50.0, calories: 140, proteinGrams: 16.0, carbsGrams: 2.0, fatsGrams: 8.0 },
          { byosCategoryId: cat.id, name: 'Steamed Edamame Pods', standardPortionQty: 80, extraPortionPrice: 40.0, calories: 95, proteinGrams: 9.0, carbsGrams: 7.0, fatsGrams: 4.0 },
        ],
      });
    } else if (bc.code === 'DRESSING') {
      await prisma.byosIngredient.createMany({
        skipDuplicates: true,
        data: [
          { byosCategoryId: cat.id, name: 'Spices Roots Coconut Vinaigrette', standardPortionQty: 30, calories: 85, proteinGrams: 0.2, carbsGrams: 2.1, fatsGrams: 8.5 },
          { byosCategoryId: cat.id, name: 'Cold-Pressed Lime & Cilantro Dressing', standardPortionQty: 30, calories: 60, proteinGrams: 0.4, carbsGrams: 3.0, fatsGrams: 5.2 },
        ],
      });
    }
  }

  // 8. Seed Subscription Plans
  await prisma.subscriptionPlan.upsert({
    where: { code: 'PLAN_CALENDAR_30D' },
    update: {},
    create: {
      code: 'PLAN_CALENDAR_30D',
      name: 'Everyday Wellness (30 Calendar Days)',
      durationModel: 'CALENDAR_DAYS',
      totalEntitlement: 26, // 26 delivery opportunities (excluding Sundays)
      validityDays: 30,
      basePrice: 6999.0,
      isActive: true,
    },
  });

  await prisma.subscriptionPlan.upsert({
    where: { code: 'PLAN_DELIVERY_20M' },
    update: {},
    create: {
      code: 'PLAN_DELIVERY_20M',
      name: 'Flexi 20-Meals Quota',
      durationModel: 'DELIVERY_COUNT',
      totalEntitlement: 20, // Exactly 20 deliveries consumed at user pace
      validityDays: 45, // 45-day validity horizon
      basePrice: 5799.0,
      isActive: true,
    },
  });

  // 9. Seed UI Visibility Configs (Default SHOW)
  const visibilityComponents = [
    { key: 'homepage.hero_banner', type: 'SECTION' },
    { key: 'homepage.byos_cta', type: 'CARD' },
    { key: 'homepage.spices_roots_shop', type: 'SECTION' },
    { key: 'homepage.subscription_plans', type: 'SECTION' },
    { key: 'nav.subscriptions', type: 'NAV_ITEM' },
    { key: 'nav.byos', type: 'NAV_ITEM' },
  ];

  for (const vc of visibilityComponents) {
    await prisma.uiVisibilityConfig.upsert({
      where: { componentKey: vc.key },
      update: {},
      create: {
        componentKey: vc.key,
        componentType: vc.type as any,
        currentState: 'SHOW',
      },
    });
  }

  console.log('[SALADOVA Seed] Database seeded successfully!');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
