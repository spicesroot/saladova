import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function seedDay4() {
  console.log('[SALADOVA Day 4 Seed] Starting operational data seed...');

  // 1. Seed Granular Permissions for the 8 Admin Roles
  const rolePermissions: Record<string, any> = {
    'Super Admin': { all: true },
    'Operations Manager': {
      dashboard: ['VIEW', 'MANAGE'],
      customers: ['VIEW', 'EDIT'],
      products: ['VIEW', 'CREATE', 'EDIT'],
      categories: ['VIEW', 'CREATE', 'EDIT'],
      kitchens: ['VIEW', 'EDIT', 'MANAGE'],
      inventory: ['VIEW', 'MANAGE'],
      suppliers: ['VIEW', 'CREATE', 'EDIT'],
      purchase_orders: ['VIEW', 'CREATE', 'APPROVE'],
      delivery: ['VIEW', 'MANAGE'],
      orders: ['VIEW', 'EDIT', 'MANAGE'],
      subscriptions: ['VIEW', 'MANAGE'],
      reports: ['VIEW', 'EXPORT'],
    },
    'Kitchen Manager': {
      dashboard: ['VIEW'],
      kitchens: ['VIEW'],
      orders: ['VIEW', 'EDIT'],
      subscriptions: ['VIEW'],
      inventory: ['VIEW', 'EDIT'],
      reports: ['VIEW'],
    },
    'Subscription Manager': {
      dashboard: ['VIEW'],
      subscriptions: ['VIEW', 'CREATE', 'EDIT', 'APPROVE', 'MANAGE'],
      meal_planning: ['VIEW', 'EDIT', 'MANAGE'],
      customers: ['VIEW'],
      reports: ['VIEW', 'EXPORT'],
    },
    'Inventory Manager': {
      dashboard: ['VIEW'],
      inventory: ['VIEW', 'CREATE', 'EDIT', 'MANAGE'],
      suppliers: ['VIEW', 'CREATE', 'EDIT', 'MANAGE'],
      purchase_orders: ['VIEW', 'CREATE', 'EDIT', 'APPROVE'],
      reports: ['VIEW', 'EXPORT'],
    },
    'Delivery Manager': {
      dashboard: ['VIEW'],
      delivery: ['VIEW', 'CREATE', 'EDIT', 'MANAGE'],
      orders: ['VIEW', 'EDIT'],
      reports: ['VIEW', 'EXPORT'],
    },
    'Customer Support': {
      dashboard: ['VIEW'],
      customers: ['VIEW', 'EDIT'],
      orders: ['VIEW'],
      subscriptions: ['VIEW'],
      notifications: ['VIEW', 'CREATE'],
    },
    'Finance Manager': {
      dashboard: ['VIEW'],
      payments: ['VIEW', 'EXPORT', 'APPROVE'],
      purchase_orders: ['VIEW', 'APPROVE'],
      reports: ['VIEW', 'EXPORT'],
      orders: ['VIEW'],
      subscriptions: ['VIEW'],
    },
  };

  for (const [roleName, permissions] of Object.entries(rolePermissions)) {
    await prisma.adminRole.upsert({
      where: { name: roleName },
      update: { permissions },
      create: {
        name: roleName,
        description: `${roleName} with tailored operational permissions`,
        permissions,
      },
    });
  }
  console.log('✅ Admin Roles & Granular Permissions updated');

  // 2. Seed Notification Templates
  const templates = [
    {
      eventCode: 'ORDER_RECEIVED',
      titleTemplate: 'Order Received #{{orderNumber}}',
      bodyTemplate: 'Hi {{customerName}}, your SALADOVA order #{{orderNumber}} for ₹{{totalAmount}} has been received and queued at our Horamavu kitchen.',
      channel: 'SMS',
    },
    {
      eventCode: 'ORDER_CONFIRMED',
      titleTemplate: 'Order Confirmed #{{orderNumber}}',
      bodyTemplate: 'Hi {{customerName}}, your order #{{orderNumber}} is confirmed and scheduled for delivery on {{deliveryDate}} during {{slotName}}.',
      channel: 'SMS',
    },
    {
      eventCode: 'ORDER_PREPARING',
      titleTemplate: 'Fresh Preparation Underway #{{orderNumber}}',
      bodyTemplate: 'Chef is crafting your wholesome bowl with cold-pressed dressings at Horamavu Launch Hub.',
      channel: 'SMS',
    },
    {
      eventCode: 'ORDER_READY_FOR_DISPATCH',
      titleTemplate: 'Order Packed #{{orderNumber}}',
      bodyTemplate: 'Your meal #{{orderNumber}} is hygienically packed, sealed, and awaiting delivery executive assignment.',
      channel: 'SMS',
    },
    {
      eventCode: 'ORDER_DISPATCHED',
      titleTemplate: 'Out for Delivery #{{orderNumber}}',
      bodyTemplate: 'Delivery Agent {{agentName}} ({{agentPhone}}) is en route with your SALADOVA order #{{orderNumber}}.',
      channel: 'SMS',
    },
    {
      eventCode: 'ORDER_DELIVERED',
      titleTemplate: 'Delivered Fresh! #{{orderNumber}}',
      bodyTemplate: 'Enjoy your clean nutrition! Eat Fresh. Live Bold with SALADOVA.',
      channel: 'SMS',
    },
    {
      eventCode: 'DELIVERY_FAILED',
      titleTemplate: 'Delivery Exception #{{orderNumber}}',
      bodyTemplate: 'Delivery attempt failed: {{failureReason}}. Our Horamavu hub dispatch is contacting you immediately.',
      channel: 'SMS',
    },
    {
      eventCode: 'SUBSCRIPTION_ACTIVATED',
      titleTemplate: 'Subscription Activated #{{subscriptionNumber}}',
      bodyTemplate: 'Congratulations! Your {{planName}} subscription is active. Your first delivery is scheduled for {{startDate}}.',
      channel: 'SMS',
    },
    {
      eventCode: 'SUBSCRIPTION_PAUSED',
      titleTemplate: 'Subscription Paused #{{subscriptionNumber}}',
      bodyTemplate: 'Your subscription is paused until {{resumeDate}}. No meals will be dispatched during this pause.',
      channel: 'SMS',
    },
    {
      eventCode: 'SUBSCRIPTION_RESUMED',
      titleTemplate: 'Subscription Resumed #{{subscriptionNumber}}',
      bodyTemplate: 'Welcome back! Daily clean meal deliveries have resumed for your subscription.',
      channel: 'SMS',
    },
    {
      eventCode: 'MEAL_CUTOFF_REMINDER',
      titleTemplate: 'Meal Cutoff Reminder for {{deliveryDate}}',
      bodyTemplate: 'Friendly reminder: Customization cutoff for tomorrow is {{cutoffTime}}. Lock your meal preferences now!',
      channel: 'SMS',
    },
  ];

  for (const t of templates) {
    await prisma.notificationTemplate.upsert({
      where: { eventCode: t.eventCode },
      update: {
        titleTemplate: t.titleTemplate,
        bodyTemplate: t.bodyTemplate,
        channel: t.channel,
      },
      create: t,
    });
  }
  console.log(`✅ Seeded ${templates.length} Notification Templates`);

  // 3. Seed Suppliers
  const suppliers = [
    {
      code: 'SUP_ORGANIC_FARMS',
      name: 'Spices Roots Organic Farms & Orchards',
      contactPerson: 'Sanjay Gowda',
      phone: '9845011901',
      email: 'produce@spicesroots.com',
      address: 'Plot 42, Agro Corridors, Devanahalli, Bengaluru',
      postalCode: '562110',
      paymentTerms: 'NET 15 Days',
      notes: 'Certified zero-pesticide fresh hydroponic and organic greens.',
    },
    {
      code: 'SUP_ARTISAN_DAIRY',
      name: 'Malnad Artisan Dairy Co.',
      contactPerson: 'Vinay Hegde',
      phone: '9845011902',
      email: 'orders@malnaddairy.in',
      address: 'Dairy Complex 8, Whitefield-Hoskote Rd, Bengaluru',
      postalCode: '560067',
      paymentTerms: 'NET 7 Days',
      notes: 'Farm-fresh A2 cow milk paneer, curd, and artisanal cheeses.',
    },
    {
      code: 'SUP_COLD_PRESSED',
      name: 'PurePress Cold Pressed Mills',
      contactPerson: 'Meera Nambiar',
      phone: '9845011903',
      email: 'supply@purepress.in',
      address: 'Industrial Estate Phase 2, Peenya, Bengaluru',
      postalCode: '560058',
      paymentTerms: 'NET 30 Days',
      notes: 'Extra virgin olive oil, cold-pressed coconut oil, seed emulsions.',
    },
    {
      code: 'SUP_ECO_PACKAGING',
      name: 'BioPack Eco Solutions',
      contactPerson: 'Karthik Rao',
      phone: '9845011904',
      email: 'sales@biopack.co.in',
      address: 'Export Zone 3, Bommasandra, Bengaluru',
      postalCode: '560099',
      paymentTerms: 'Advance 50%',
      notes: '100% compostable bagasse salad bowls and PLA cutlery.',
    },
  ];

  const supplierMap = new Map<string, string>();
  for (const s of suppliers) {
    const sup = await prisma.supplier.upsert({
      where: { code: s.code },
      update: s,
      create: s,
    });
    supplierMap.set(s.code, sup.id);
  }
  console.log(`✅ Seeded ${suppliers.length} Suppliers`);

  // 4. Seed Inventory Items & Stock
  const inventoryData = [
    {
      sku: 'INV-AVOCADO',
      name: 'Hass Avocado (Fresh Grade A)',
      category: 'PRODUCE',
      unitOfMeasure: 'g',
      currentStock: 15000.0,
      reservedStock: 0.0,
      availableStock: 15000.0,
      reorderLevel: 3000.0,
      maxStock: 30000.0,
      unitCost: 0.60,
      storageInstructions: 'Chilled crisper 4°C - 7°C',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
    {
      sku: 'INV-QUINOA',
      name: 'Organic White Quinoa',
      category: 'DRY_GOODS',
      unitOfMeasure: 'g',
      currentStock: 25000.0,
      reservedStock: 0.0,
      availableStock: 25000.0,
      reorderLevel: 5000.0,
      maxStock: 50000.0,
      unitCost: 0.35,
      storageInstructions: 'Dry airtight pantry 18°C',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
    {
      sku: 'INV-PANEER',
      name: 'Artisan Malnad Fresh Paneer',
      category: 'DAIRY',
      unitOfMeasure: 'g',
      currentStock: 18000.0,
      reservedStock: 0.0,
      availableStock: 18000.0,
      reorderLevel: 4000.0,
      maxStock: 35000.0,
      unitCost: 0.45,
      storageInstructions: 'Refrigerated 2°C - 4°C',
      supplierCode: 'SUP_ARTISAN_DAIRY',
    },
    {
      sku: 'INV-TOFU',
      name: 'Organic Smoked Tofu',
      category: 'PRODUCE',
      unitOfMeasure: 'g',
      currentStock: 14000.0,
      reservedStock: 0.0,
      availableStock: 14000.0,
      reorderLevel: 3000.0,
      maxStock: 25000.0,
      unitCost: 0.40,
      storageInstructions: 'Refrigerated vacuum sealed 3°C',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
    {
      sku: 'INV-GREENS-ROMAINE',
      name: 'Crisp Romaine & Baby Spinach Leaves',
      category: 'PRODUCE',
      unitOfMeasure: 'g',
      currentStock: 30000.0,
      reservedStock: 0.0,
      availableStock: 30000.0,
      reorderLevel: 6000.0,
      maxStock: 60000.0,
      unitCost: 0.25,
      storageInstructions: 'Ozone-washed hydro cooler 2°C',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
    {
      sku: 'INV-DRESSING-PREBIOTIC',
      name: 'Spices Roots Prebiotic Herb Vinaigrette',
      category: 'OILS_DRESSINGS',
      unitOfMeasure: 'ml',
      currentStock: 12000.0,
      reservedStock: 0.0,
      availableStock: 12000.0,
      reorderLevel: 2500.0,
      maxStock: 25000.0,
      unitCost: 0.50,
      storageInstructions: 'Chilled bottle 4°C',
      supplierCode: 'SUP_COLD_PRESSED',
    },
    {
      sku: 'INV-DRESSING-LIME',
      name: 'Cold-Pressed Lime & Cilantro Emulsion',
      category: 'OILS_DRESSINGS',
      unitOfMeasure: 'ml',
      currentStock: 10000.0,
      reservedStock: 0.0,
      availableStock: 10000.0,
      reorderLevel: 2000.0,
      maxStock: 20000.0,
      unitCost: 0.45,
      storageInstructions: 'Chilled bottle 4°C',
      supplierCode: 'SUP_COLD_PRESSED',
    },
    {
      sku: 'INV-BOWL-750',
      name: 'Compostable Salad Bowl 750ml + Lid',
      category: 'PACKAGING',
      unitOfMeasure: 'pcs',
      currentStock: 800.0,
      reservedStock: 0.0,
      availableStock: 800.0,
      reorderLevel: 150.0,
      maxStock: 2000.0,
      unitCost: 14.50,
      storageInstructions: 'Dry shelf storage',
      supplierCode: 'SUP_ECO_PACKAGING',
    },
    // Natural Products Finished Goods Inventory
    {
      sku: 'INV-SPICES-COCONUT-VINEGAR-500ML',
      name: 'Spices Roots Raw Coconut Vinegar 500ml',
      category: 'FINISHED_GOODS',
      unitOfMeasure: 'bottle',
      currentStock: 100.0,
      reservedStock: 0.0,
      availableStock: 100.0,
      reorderLevel: 20.0,
      maxStock: 500.0,
      unitCost: 140.0,
      storageInstructions: 'Dry ambient pantry 18°C - 24°C',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
    {
      sku: 'INV-SPICES-COCONUT-SUGAR-1KG',
      name: 'Spices Roots Low-GI Organic Coconut Sugar 1kg',
      category: 'FINISHED_GOODS',
      unitOfMeasure: 'pack',
      currentStock: 100.0,
      reservedStock: 0.0,
      availableStock: 100.0,
      reorderLevel: 20.0,
      maxStock: 500.0,
      unitCost: 210.0,
      storageInstructions: 'Dry cool pantry airtight',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
    {
      sku: 'INV-SPICES-WHOLE-SPICES-200G',
      name: 'Spices Roots Handcrafted Artisanal Spices 200g',
      category: 'FINISHED_GOODS',
      unitOfMeasure: 'pack',
      currentStock: 100.0,
      reservedStock: 0.0,
      availableStock: 100.0,
      reorderLevel: 20.0,
      maxStock: 500.0,
      unitCost: 180.0,
      storageInstructions: 'Dry cool pantry airtight',
      supplierCode: 'SUP_ORGANIC_FARMS',
    },
  ];

  const inventoryMap = new Map<string, string>();
  for (const item of inventoryData) {
    const supplierId = supplierMap.get(item.supplierCode);
    const inv = await prisma.inventoryItem.upsert({
      where: { sku: item.sku },
      update: {
        name: item.name,
        category: item.category,
        unitOfMeasure: item.unitOfMeasure,
        unitCost: item.unitCost,
        reorderLevel: item.reorderLevel,
        maxStock: item.maxStock,
        storageInstructions: item.storageInstructions,
        supplierId,
      },
      create: {
        sku: item.sku,
        name: item.name,
        category: item.category,
        unitOfMeasure: item.unitOfMeasure,
        currentStock: item.currentStock,
        reservedStock: item.reservedStock,
        availableStock: item.availableStock,
        reorderLevel: item.reorderLevel,
        maxStock: item.maxStock,
        unitCost: item.unitCost,
        storageInstructions: item.storageInstructions,
        supplierId,
      },
    });
    inventoryMap.set(item.sku, inv.id);

    // Record initial stock receipt movement if no movements exist
    const movementCount = await prisma.inventoryMovement.count({
      where: { inventoryItemId: inv.id },
    });
    if (movementCount === 0) {
      await prisma.inventoryMovement.create({
        data: {
          inventoryItemId: inv.id,
          movementType: 'STOCK_RECEIVED',
          quantity: item.currentStock,
          unitOfMeasure: item.unitOfMeasure,
          previousStock: 0.0,
          newStock: item.currentStock,
          referenceType: 'INITIAL_OPENING_BALANCE',
          reason: 'Initial opening stock intake for Horamavu Central Kitchen',
        },
      });
    }
  }
  console.log(`✅ Seeded ${inventoryData.length} Inventory Items with stock movements`);

  // 5. Seed Product Recipes (Connecting catalogue products to inventory)
  const products = await prisma.product.findMany();
  for (const prod of products) {
    if (prod.productType === 'SPICES_ROOTS_PRODUCT') {
      // Natural Products are finished goods!
      // Assign a 1:1 finished-good inventory link pointing to its own packaged inventory item
      let recipe = await prisma.productRecipe.findFirst({
        where: { productId: prod.id, version: 1 },
      });
      if (!recipe) {
        recipe = await prisma.productRecipe.create({
          data: {
            productId: prod.id,
            version: 1,
            notes: `Finished-good inventory link for ${prod.name}`,
          },
        });
      } else {
        await prisma.productRecipe.update({
          where: { id: recipe.id },
          data: { notes: `Finished-good inventory link for ${prod.name}` },
        });
      }

      // Remove any incorrect fresh-food salad ingredients
      await prisma.productRecipeIngredient.deleteMany({
        where: { recipeId: recipe.id },
      });

      // Find the corresponding finished good inventory item
      const fgInvId =
        inventoryMap.get(`INV-${prod.sku}`) ||
        inventoryMap.get(prod.sku) ||
        inventoryMap.get(prod.sku.replace('SPICES-', 'INV-SPICES-'));

      if (fgInvId) {
        await prisma.productRecipeIngredient.create({
          data: {
            recipeId: recipe.id,
            inventoryItemId: fgInvId,
            quantityPerPortion: 1.0,
            unitOfMeasure: prod.unitOfMeasure,
          },
        });
      }
      continue;
    }

    // Fresh Food products (Salads, Bowls, Meals)
    let recipe = await prisma.productRecipe.findFirst({
      where: { productId: prod.id, version: 1 },
    });
    if (!recipe) {
      recipe = await prisma.productRecipe.create({
        data: {
          productId: prod.id,
          version: 1,
          notes: `Standard production recipe for ${prod.name}`,
        },
      });
    }

    // Assign standard ingredients
    await prisma.productRecipeIngredient.deleteMany({
      where: { recipeId: recipe.id },
    });

    const bowlInvId = inventoryMap.get('INV-BOWL-750')!;
    const greensInvId = inventoryMap.get('INV-GREENS-ROMAINE')!;
    const dressingInvId = inventoryMap.get('INV-DRESSING-PREBIOTIC')!;

    const ingredientsToAttach: Array<{ inventoryItemId: string; quantity: number; unit: string }> = [
      { inventoryItemId: bowlInvId, quantity: 1, unit: 'pcs' },
      { inventoryItemId: greensInvId, quantity: 90, unit: 'g' },
      { inventoryItemId: dressingInvId, quantity: 35, unit: 'ml' },
    ];

    if (prod.sku.includes('PANEER')) {
      ingredientsToAttach.push({ inventoryItemId: inventoryMap.get('INV-PANEER')!, quantity: 120, unit: 'g' });
    } else if (prod.sku.includes('TOFU') || prod.sku.includes('TERIYAKI')) {
      ingredientsToAttach.push({ inventoryItemId: inventoryMap.get('INV-TOFU')!, quantity: 110, unit: 'g' });
      ingredientsToAttach.push({ inventoryItemId: inventoryMap.get('INV-QUINOA')!, quantity: 70, unit: 'g' });
    } else {
      ingredientsToAttach.push({ inventoryItemId: inventoryMap.get('INV-AVOCADO')!, quantity: 80, unit: 'g' });
      ingredientsToAttach.push({ inventoryItemId: inventoryMap.get('INV-QUINOA')!, quantity: 60, unit: 'g' });
    }

    for (const ing of ingredientsToAttach) {
      await prisma.productRecipeIngredient.create({
        data: {
          recipeId: recipe.id,
          inventoryItemId: ing.inventoryItemId,
          quantityPerPortion: ing.quantity,
          unitOfMeasure: ing.unit,
        },
      });
    }
  }
  console.log(`✅ Seeded Recipes for ${products.length} Products`);

  // 6. Link BYOS Ingredients to Inventory Items
  const byosIngredients = await prisma.byosIngredient.findMany();
  for (const bi of byosIngredients) {
    let matchedInvSku: string | null = null;
    if (bi.name.includes('Romaine') || bi.name.includes('Spinach') || bi.name.includes('Arugula')) {
      matchedInvSku = 'INV-GREENS-ROMAINE';
    } else if (bi.name.includes('Paneer')) {
      matchedInvSku = 'INV-PANEER';
    } else if (bi.name.includes('Tofu')) {
      matchedInvSku = 'INV-TOFU';
    } else if (bi.name.includes('Vinaigrette') || bi.name.includes('Dressing')) {
      matchedInvSku = 'INV-DRESSING-PREBIOTIC';
    }
    if (matchedInvSku && inventoryMap.has(matchedInvSku)) {
      await prisma.byosIngredient.update({
        where: { id: bi.id },
        data: { inventoryItemId: inventoryMap.get(matchedInvSku) },
      });
    }
  }
  console.log(`✅ Linked ${byosIngredients.length} BYOS Ingredients to inventory items`);

  // 7. Seed Delivery Personnel
  const personnel = [
    {
      agentId: 'DEL-AGT-001',
      name: 'Ramesh Kumar',
      phone: '9845011001',
      vehicleType: 'EV_SCOOTER',
      isActive: true,
    },
    {
      agentId: 'DEL-AGT-002',
      name: 'Suresh Gowda',
      phone: '9845011002',
      vehicleType: 'BIKE',
      isActive: true,
    },
    {
      agentId: 'DEL-AGT-003',
      name: 'Anand Patil',
      phone: '9845011003',
      vehicleType: 'EV_SCOOTER',
      isActive: true,
    },
  ];

  for (const p of personnel) {
    await prisma.deliveryPersonnel.upsert({
      where: { agentId: p.agentId },
      update: p,
      create: p,
    });
  }
  console.log(`✅ Seeded ${personnel.length} Delivery Personnel`);

  console.log('[SALADOVA Day 4 Seed] Completed successfully!');
  await prisma.$disconnect();
}

seedDay4().catch(async (e) => {
  console.error(e);
  await prisma.$disconnect();
  process.exit(1);
});
