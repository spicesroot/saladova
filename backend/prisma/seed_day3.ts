import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  console.log('Seeding Day 3 Subscription Plans, Wellness Goals, and Rules...');

  // 1. Subscription Plans
  const plans = [
    {
      code: 'PLAN_CALENDAR_7D',
      name: '7-Day Clean Reset',
      description: 'Quick 7-day organic detox and gut health rejuvenation with chef-crafted gourmet salads.',
      durationModel: 'CALENDAR_DAYS' as const,
      totalEntitlement: 6,
      validityDays: 7,
      basePrice: 1899.0,
      discountPercentage: 5.0,
      displayOrder: 1,
      isFeatured: false,
      deliveryFee: 0.0,
      terms: 'Prepaid subscription. Pause or skip before cutoff. Non-refundable after commencement.',
      isActive: true,
    },
    {
      code: 'PLAN_CALENDAR_14D',
      name: '14-Day Active Protein',
      description: 'High-protein clean nutrition for active lifestyles. Low-GI ingredients and optimal macro balance.',
      durationModel: 'CALENDAR_DAYS' as const,
      totalEntitlement: 12,
      validityDays: 14,
      basePrice: 3699.0,
      discountPercentage: 10.0,
      displayOrder: 2,
      isFeatured: true,
      deliveryFee: 0.0,
      terms: 'Prepaid subscription. Includes priority fresh morning harvest dispatch.',
      isActive: true,
    },
    {
      code: 'PLAN_CALENDAR_30D',
      name: '30-Day Everyday Wellness',
      description: 'Complete monthly clean-eating lifestyle. Pure organic produce harvested daily from local hydroponic farms.',
      durationModel: 'CALENDAR_DAYS' as const,
      totalEntitlement: 26,
      validityDays: 30,
      basePrice: 6999.0,
      discountPercentage: 15.0,
      displayOrder: 3,
      isFeatured: true,
      deliveryFee: 0.0,
      terms: 'Includes complimentary Spices Roots cold-pressed coconut prebiotic vinaigrette pairing.',
      isActive: true,
    },
    {
      code: 'PLAN_DELIVERY_20M',
      name: 'Flexi 20-Meals Quota',
      description: 'Ultimate flexibility: 20 meal credits valid for 45 days. Schedule, pause, or skip on your own schedule.',
      durationModel: 'DELIVERY_COUNT' as const,
      totalEntitlement: 20,
      validityDays: 45,
      basePrice: 5799.0,
      discountPercentage: 10.0,
      displayOrder: 4,
      isFeatured: false,
      deliveryFee: 0.0,
      terms: 'Credits valid for 45 calendar days. Consumed upon scheduled delivery confirmation.',
      isActive: true,
    },
  ];

  for (const p of plans) {
    await prisma.subscriptionPlan.upsert({
      where: { code: p.code },
      update: p,
      create: p,
    });
  }
  console.log('✔ 4 Subscription Plans upserted.');

  // 2. Wellness Goals
  const goals = [
    {
      code: 'EVERYDAY_WELLNESS',
      name: 'Everyday Wellness',
      tagline: 'Daily balanced organic energy and clean greens.',
      description: 'A wholesome foundation of crisp hydroponic greens, antioxidant toppings, and gentle prebiotic vinaigrettes.',
      recommendedCategories: ['READY_SALADS', 'HEALTHY_BOWLS'],
      targetCalories: 400,
      targetProtein: 22.0,
      targetCarbs: 38.0,
      targetFats: 14.0,
      displayOrder: 1,
      isActive: true,
    },
    {
      code: 'PROTEIN_FOCUS',
      name: 'Protein Focus',
      tagline: 'Lean artisanal paneer, organic tofu, and legume power.',
      description: 'Specially engineered for athletic recovery and sustained satiety with 28g+ clean protein per portion.',
      recommendedCategories: ['READY_SALADS', 'FRESH_MEALS'],
      targetCalories: 450,
      targetProtein: 30.0,
      targetCarbs: 32.0,
      targetFats: 16.0,
      displayOrder: 2,
      isActive: true,
    },
    {
      code: 'LIGHTER_MEALS',
      name: 'Lighter Meals',
      tagline: 'Crisp hydration, digestive ease, and light dressings.',
      description: 'Low-calorie density bowls packed with cucumber ribbons, heirloom cherry tomatoes, and citrus infusions.',
      recommendedCategories: ['READY_SALADS'],
      targetCalories: 320,
      targetProtein: 18.0,
      targetCarbs: 28.0,
      targetFats: 10.0,
      displayOrder: 3,
      isActive: true,
    },
    {
      code: 'FIBRE_FOCUS',
      name: 'Fibre Focus',
      tagline: 'Ancient grains, raw crunch, and microbiome diversity.',
      description: 'Tri-color quinoa, roasted seeds, and high-fibre legumes to nurture a resilient gut microbiome.',
      recommendedCategories: ['HEALTHY_BOWLS'],
      targetCalories: 420,
      targetProtein: 24.0,
      targetCarbs: 50.0,
      targetFats: 12.0,
      displayOrder: 4,
      isActive: true,
    },
    {
      code: 'PLANT_POWERED',
      name: 'Plant Powered',
      tagline: '100% plant-derived vitality, organic tofu, and nuts.',
      description: 'Pure vegan nourishment without compromise, featuring smoked organic tofu and cold-pressed dressing pairings.',
      recommendedCategories: ['HEALTHY_BOWLS', 'READY_SALADS'],
      targetCalories: 440,
      targetProtein: 26.0,
      targetCarbs: 48.0,
      targetFats: 15.0,
      displayOrder: 5,
      isActive: true,
    },
    {
      code: 'BALANCED_EATING',
      name: 'Balanced Eating',
      tagline: 'Harmonious macros, cold-pressed dressings, and whole foods.',
      description: 'The golden mean of balanced macronutrients for sustainable clean eating every single workday.',
      recommendedCategories: ['READY_SALADS', 'FRESH_MEALS'],
      targetCalories: 410,
      targetProtein: 25.0,
      targetCarbs: 36.0,
      targetFats: 14.0,
      displayOrder: 6,
      isActive: true,
    },
    {
      code: 'MY_OWN_CHOICE',
      name: 'My Own Choice',
      tagline: 'Full culinary freedom across the entire SALADOVA catalogue.',
      description: 'Select whichever signature salad, warm bowl, or chef meal matches your appetite each delivery morning.',
      recommendedCategories: ['READY_SALADS', 'HEALTHY_BOWLS', 'FRESH_MEALS', 'SPICES_ROOTS'],
      targetCalories: null,
      targetProtein: null,
      targetCarbs: null,
      targetFats: null,
      displayOrder: 7,
      isActive: true,
    },
  ];

  for (const g of goals) {
    await prisma.wellnessGoalConfig.upsert({
      where: { code: g.code },
      update: g,
      create: g,
    });
  }
  console.log('✔ 7 Wellness Goals upserted.');

  // 3. Subscription Rules
  const rules = [
    {
      ruleKey: 'MAX_PAUSE_DAYS',
      ruleValue: { value: 14, unit: 'DAYS' },
      description: 'Maximum consecutive pause days allowed per subscription.',
    },
    {
      ruleKey: 'MIN_PAUSE_DAYS',
      ruleValue: { value: 1, unit: 'DAYS' },
      description: 'Minimum pause duration.',
    },
    {
      ruleKey: 'MAX_SKIPS_ALLOWED',
      ruleValue: { value: 5, unit: 'DELIVERIES' },
      description: 'Maximum skips allowed across a 30-day plan without forfeit.',
    },
    {
      ruleKey: 'MEAL_EDIT_CUTOFF_HOURS',
      ruleValue: { value: 12, unit: 'HOURS' },
      description: 'Default cutoff window prior to delivery slot start.',
    },
  ];

  for (const r of rules) {
    await prisma.subscriptionRule.upsert({
      where: { ruleKey: r.ruleKey },
      update: r,
      create: r,
    });
  }
  console.log('✔ Subscription Rules upserted.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
