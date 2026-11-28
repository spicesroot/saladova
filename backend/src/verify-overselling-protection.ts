import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { PrismaService } from './modules/prisma/prisma.service';
import { AdminService } from './modules/admin/admin.service';
import { OrdersService } from './modules/orders/orders.service';
import { BadRequestException } from '@nestjs/common';

async function run() {
  console.log('🚀 Starting SALADOVA Phase 1.1.2 Overselling Protection Verification Suite...\n');

  const app = await NestFactory.createApplicationContext(AppModule, { logger: false });
  const prisma = app.get(PrismaService);
  const adminService = app.get(AdminService);
  const ordersService = app.get(OrdersService);

  // 1. Fetch prerequisite records
  const admin = await prisma.adminUser.findFirst();
  const kitchen = await prisma.kitchen.findFirst({ where: { isActive: true } });
  const slot = await prisma.deliverySlot.findFirst({ where: { kitchenId: kitchen?.id, isActive: true } });
  const category = await prisma.category.findFirst({ where: { isActive: true } });

  if (!admin || !kitchen || !slot || !category) {
    throw new Error('Prerequisites missing: Admin, Kitchen, Slot, or Category not found.');
  }

  const adminId = admin.id;
  const customerId = await ordersService.getOrCreateCustomerByPhone('9998887772', 'Test Oversell Customer');
  const targetDateStr = new Date(Date.now() + 86400000 * 3).toISOString().split('T')[0];

  const baseOrderPayload = {
    customerName: 'Test Oversell Customer',
    customerPhone: '9998887772',
    customerAddress: 'Flat 101, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    paymentMethod: 'UPI',
  };

  console.log(`Prerequisites OK: Kitchen ${kitchen.name}, Slot ${slot.name}, Test Date ${targetDateStr}`);

  // 2. Setup isolated test inventory items to guarantee genuine inventory is untouched
  const testInvPrefix = `INV-TEST-OVERSOLD-${Date.now().toString().slice(-4)}`;
  const fgSku = `${testInvPrefix}-FG`; // Finished Good (starting available = 2)
  const ing1Sku = `${testInvPrefix}-ING1`; // Ingredient 1 (starting available = 500g)
  const ing2Sku = `${testInvPrefix}-ING2`; // Ingredient 2 (starting available = 10g - low stock!)
  const concSku = `${testInvPrefix}-CONC`; // Concurrency Item (starting available = 1)

  const [itemFG, itemIng1, itemIng2, itemConc] = await Promise.all([
    prisma.inventoryItem.create({
      data: {
        sku: fgSku,
        name: 'Test Natural Product Vinegar',
        category: 'FINISHED_GOODS',
        unitOfMeasure: 'bottle',
        currentStock: 2.0,
        reservedStock: 0.0,
        availableStock: 2.0,
      },
    }),
    prisma.inventoryItem.create({
      data: {
        sku: ing1Sku,
        name: 'Test Organic Kale Leaves',
        category: 'FRESH_PRODUCE',
        unitOfMeasure: 'g',
        currentStock: 500.0,
        reservedStock: 0.0,
        availableStock: 500.0,
      },
    }),
    prisma.inventoryItem.create({
      data: {
        sku: ing2Sku,
        name: 'Test Rare Truffle Shavings',
        category: 'SPECIALTY',
        unitOfMeasure: 'g',
        currentStock: 10.0,
        reservedStock: 0.0,
        availableStock: 10.0,
      },
    }),
    prisma.inventoryItem.create({
      data: {
        sku: concSku,
        name: 'Test Single Exclusive Reserve',
        category: 'FINISHED_GOODS',
        unitOfMeasure: 'bottle',
        currentStock: 1.0,
        reservedStock: 0.0,
        availableStock: 1.0,
      },
    }),
  ]);

  // Create corresponding test products
  const productFG = await prisma.product.create({
    data: {
      categoryId: category.id,
      sku: fgSku.replace('INV-', ''),
      name: 'Test Natural Product Bottle',
      productType: 'SPICES_ROOTS_PRODUCT',
      basePrice: 250.0,
      unitOfMeasure: 'bottle',
    },
  });

  const productSalad = await prisma.product.create({
    data: {
      categoryId: category.id,
      sku: `PROD-${testInvPrefix}-SALAD`,
      name: 'Test Gourmet Truffle Salad',
      productType: 'READY_SALAD',
      basePrice: 420.0,
      unitOfMeasure: 'portion',
      recipes: {
        create: {
          version: 1,
          notes: 'Test Recipe with ING1 and ING2',
          ingredients: {
            create: [
              { inventoryItemId: itemIng1.id, quantityPerPortion: 100.0, unitOfMeasure: 'g' },
              { inventoryItemId: itemIng2.id, quantityPerPortion: 50.0, unitOfMeasure: 'g' }, // Requires 50g per salad!
            ],
          },
        },
      },
    },
  });

  const productConc = await prisma.product.create({
    data: {
      categoryId: category.id,
      sku: concSku.replace('INV-', ''),
      name: 'Test Single Exclusive Item',
      productType: 'SPICES_ROOTS_PRODUCT',
      basePrice: 300.0,
      unitOfMeasure: 'bottle',
    },
  });

  console.log('✅ Isolated test inventory and product fixtures created successfully.\n');

  let allPassed = true;

  try {
    // =========================================================================
    // SCENARIO A: Sufficient Stock -> Reservation Succeeds
    // =========================================================================
    console.log('--- TEST SCENARIO A: Sufficient Stock Reservation ---');
    const orderA = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });

    await adminService.updateOrderStatus(orderA.order.id, { status: 'CONFIRMED' }, adminId);

    const updatedOrderA = await prisma.order.findUnique({ where: { id: orderA.order.id } });
    const updatedItemFGA = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    const passedA =
      updatedOrderA?.status === 'CONFIRMED' &&
      Number(updatedItemFGA?.reservedStock) === 1.0 &&
      Number(updatedItemFGA?.availableStock) === 1.0;

    console.log(`  Order Status: ${updatedOrderA?.status}`);
    console.log(`  Item Stock -> Current: ${updatedItemFGA?.currentStock}, Reserved: ${updatedItemFGA?.reservedStock}, Available: ${updatedItemFGA?.availableStock}`);
    console.log(`  RESULT A: ${passedA ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedA) allPassed = false;

    // =========================================================================
    // SCENARIO B: Insufficient Stock -> Rejects without changing balances
    // =========================================================================
    console.log('--- TEST SCENARIO B: Insufficient Stock Rejection & Balance Safety ---');
    const stockBeforeB = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Request 5 units when only 1 is available
    const orderB = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 5 }],
    });

    let scenarioBError: any = null;
    try {
      await adminService.updateOrderStatus(orderB.order.id, { status: 'CONFIRMED' }, adminId);
    } catch (err) {
      scenarioBError = err;
    }

    const stockAfterB = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const orderBAfter = await prisma.order.findUnique({ where: { id: orderB.order.id } });
    const movementsB = await prisma.inventoryMovement.findMany({ where: { referenceId: orderB.order.id } });

    const errorIdentifiesItem =
      scenarioBError instanceof BadRequestException &&
      scenarioBError.message.includes('Insufficient inventory') &&
      scenarioBError.message.includes(itemFG.name) &&
      scenarioBError.message.includes('Requested: 5') &&
      scenarioBError.message.includes('Available: 1');

    const balancesUnchanged =
      Number(stockBeforeB?.reservedStock) === Number(stockAfterB?.reservedStock) &&
      Number(stockBeforeB?.availableStock) === Number(stockAfterB?.availableStock);

    const orderNotConfirmed = orderBAfter?.status === 'RECEIVED';
    const noMovementsCreated = movementsB.length === 0;

    const passedB = errorIdentifiesItem && balancesUnchanged && orderNotConfirmed && noMovementsCreated;
    console.log(`  Error Thrown: "${scenarioBError?.message}"`);
    console.log(`  Order Status Remains: ${orderBAfter?.status} (Confirmation Prevented: ${orderNotConfirmed ? 'YES' : 'NO'})`);
    console.log(`  Balances Unchanged: ${balancesUnchanged ? 'YES' : 'NO'}`);
    console.log(`  Incomplete Movements Created: ${movementsB.length}`);
    console.log(`  RESULT B: ${passedB ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedB) allPassed = false;

    // =========================================================================
    // SCENARIO C: Mixed Order Atomic Rollback
    // =========================================================================
    console.log('--- TEST SCENARIO C: Mixed Order Atomic Rollback ---');
    // Order C requests 1 portion of Truffle Salad (requires 100g ING1 [500g available] and 50g ING2 [only 10g available!])
    const stockIng1BeforeC = await prisma.inventoryItem.findUnique({ where: { id: itemIng1.id } });
    const stockIng2BeforeC = await prisma.inventoryItem.findUnique({ where: { id: itemIng2.id } });

    const orderC = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productSalad.id, quantity: 1 }],
    });

    let scenarioCError: any = null;
    try {
      await adminService.updateOrderStatus(orderC.order.id, { status: 'CONFIRMED' }, adminId);
    } catch (err) {
      scenarioCError = err;
    }

    const stockIng1AfterC = await prisma.inventoryItem.findUnique({ where: { id: itemIng1.id } });
    const stockIng2AfterC = await prisma.inventoryItem.findUnique({ where: { id: itemIng2.id } });
    const orderCAfter = await prisma.order.findUnique({ where: { id: orderC.order.id } });
    const movementsC = await prisma.inventoryMovement.findMany({ where: { referenceId: orderC.order.id } });

    const errorIdentifiesIng2 =
      scenarioCError instanceof BadRequestException &&
      scenarioCError.message.includes('Insufficient inventory') &&
      scenarioCError.message.includes(itemIng2.name) &&
      scenarioCError.message.includes('Requested: 50') &&
      scenarioCError.message.includes('Available: 10');

    // ING1 had plenty of stock (500g), but MUST be rolled back because ING2 failed!
    const ing1RolledBack =
      Number(stockIng1AfterC?.reservedStock) === Number(stockIng1BeforeC?.reservedStock) &&
      Number(stockIng1AfterC?.availableStock) === Number(stockIng1BeforeC?.availableStock);

    const ing2Untouched =
      Number(stockIng2AfterC?.reservedStock) === Number(stockIng2BeforeC?.reservedStock) &&
      Number(stockIng2AfterC?.availableStock) === Number(stockIng2BeforeC?.availableStock);

    const passedC = errorIdentifiesIng2 && ing1RolledBack && ing2Untouched && movementsC.length === 0 && orderCAfter?.status === 'RECEIVED';
    console.log(`  Error Thrown: "${scenarioCError?.message}"`);
    console.log(`  Sufficient Ingredient (ING1) Rolled Back: ${ing1RolledBack ? 'YES' : 'NO'}`);
    console.log(`  Insufficient Ingredient (ING2) Untouched: ${ing2Untouched ? 'YES' : 'NO'}`);
    console.log(`  Zero Incomplete Movements Logged: ${movementsC.length === 0 ? 'YES' : 'NO'}`);
    console.log(`  RESULT C: ${passedC ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedC) allPassed = false;

    // =========================================================================
    // SCENARIO D: Concurrent Requests Under Row Locking
    // =========================================================================
    console.log('--- TEST SCENARIO D: Concurrency Safety (5 Concurrent Orders for 1 Unit) ---');
    // itemConc has exactly 1 bottle available. We create 5 separate orders and confirm them in parallel.
    const concurrentOrders = await Promise.all([
      ordersService.createOrder(customerId, { ...baseOrderPayload, items: [{ productId: productConc.id, quantity: 1 }] }),
      ordersService.createOrder(customerId, { ...baseOrderPayload, items: [{ productId: productConc.id, quantity: 1 }] }),
      ordersService.createOrder(customerId, { ...baseOrderPayload, items: [{ productId: productConc.id, quantity: 1 }] }),
      ordersService.createOrder(customerId, { ...baseOrderPayload, items: [{ productId: productConc.id, quantity: 1 }] }),
      ordersService.createOrder(customerId, { ...baseOrderPayload, items: [{ productId: productConc.id, quantity: 1 }] }),
    ]);

    // Launch all 5 confirmations concurrently
    const confirmationResults = await Promise.allSettled(
      concurrentOrders.map((ord) => adminService.updateOrderStatus(ord.order.id, { status: 'CONFIRMED' }, adminId))
    );

    const succeeded = confirmationResults.filter((r) => r.status === 'fulfilled');
    const failed = confirmationResults.filter((r) => r.status === 'rejected');

    const stockConcAfterD = await prisma.inventoryItem.findUnique({ where: { id: itemConc.id } });

    const passedD =
      succeeded.length === 1 &&
      failed.length === 4 &&
      Number(stockConcAfterD?.reservedStock) === 1.0 &&
      Number(stockConcAfterD?.availableStock) === 0.0;

    console.log(`  Concurrent Confirmations -> Succeeded: ${succeeded.length}, Rejected: ${failed.length}`);
    console.log(`  Final Inventory -> Current: ${stockConcAfterD?.currentStock}, Reserved: ${stockConcAfterD?.reservedStock}, Available: ${stockConcAfterD?.availableStock}`);
    console.log(`  Stock Never Negative: ${Number(stockConcAfterD?.availableStock) >= 0 ? 'YES' : 'NO'}`);
    console.log(`  RESULT D: ${passedD ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedD) allPassed = false;

    // Find the single successful order from Scenario D for use in Scenario F
    const successfulOrderD = concurrentOrders.find((_, idx) => confirmationResults[idx].status === 'fulfilled')!.order;

    // =========================================================================
    // SCENARIO E: Duplicate Confirmation Idempotency
    // =========================================================================
    console.log('--- TEST SCENARIO E: Duplicate Confirmation Idempotency ---');
    // Confirm Order A a second time
    const dupResult = await adminService.updateOrderStatus(orderA.order.id, { status: 'CONFIRMED' }, adminId);
    const movementsA = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderA.order.id, movementType: 'STOCK_RESERVED' },
    });

    const passedE = dupResult.success && movementsA.length === 1;
    console.log(`  Duplicate Confirmation Handled Gracefully: ${dupResult.success ? 'YES' : 'NO'}`);
    console.log(`  STOCK_RESERVED Movement Count: ${movementsA.length} (Expected: exactly 1)`);
    console.log(`  RESULT E: ${passedE ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedE) allPassed = false;

    // =========================================================================
    // SCENARIO F: Cancellation and Completion Lifecycle
    // =========================================================================
    console.log('--- TEST SCENARIO F: Cancellation & Consumption Lifecycle ---');
    // 1. Cancel Order A: verify stock release
    await adminService.updateOrderStatus(orderA.order.id, { status: 'CANCELLED' }, adminId);
    const stockAfterCancelA = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const releaseMovementsA = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderA.order.id, movementType: 'STOCK_RELEASED' },
    });

    const releasePassed =
      Number(stockAfterCancelA?.reservedStock) === 0.0 &&
      Number(stockAfterCancelA?.availableStock) === 2.0 &&
      releaseMovementsA.length === 1;

    console.log(`  [Release] Order A Cancelled: Reserved returned to ${stockAfterCancelA?.reservedStock}, Available returned to ${stockAfterCancelA?.availableStock}`);
    console.log(`  [Release] STOCK_RELEASED Movements: ${releaseMovementsA.length}`);

    // 2. Complete Order D (Delivered): verify stock consumption
    await adminService.updateOrderStatus(successfulOrderD.id, { status: 'DELIVERED' }, adminId);
    const stockAfterDeliverD = await prisma.inventoryItem.findUnique({ where: { id: itemConc.id } });
    const consumeMovementsD = await prisma.inventoryMovement.findMany({
      where: { referenceId: successfulOrderD.id, movementType: 'STOCK_CONSUMED' },
    });

    const consumePassed =
      Number(stockAfterDeliverD?.currentStock) === 0.0 &&
      Number(stockAfterDeliverD?.reservedStock) === 0.0 &&
      Number(stockAfterDeliverD?.availableStock) === 0.0 &&
      consumeMovementsD.length === 1;

    console.log(`  [Consume] Order D Delivered: Current ${stockAfterDeliverD?.currentStock}, Reserved ${stockAfterDeliverD?.reservedStock}, Available ${stockAfterDeliverD?.availableStock}`);
    console.log(`  [Consume] STOCK_CONSUMED Movements: ${consumeMovementsD.length}`);

    const passedF = releasePassed && consumePassed;
    console.log(`  RESULT F: ${passedF ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedF) allPassed = false;

  } finally {
    // Clean up only our isolated test data created in this script
    console.log('--- Cleaning Up Isolated Test Data ---');
    const testOrderIds = await prisma.order.findMany({
      where: {
        items: {
          some: {
            productId: { in: [productFG.id, productSalad.id, productConc.id] },
          },
        },
      },
      select: { id: true },
    });

    const ids = testOrderIds.map((o) => o.id);
    if (ids.length > 0) {
      await prisma.inventoryMovement.deleteMany({ where: { referenceId: { in: ids } } });
      await prisma.orderItem.deleteMany({ where: { orderId: { in: ids } } });
      await prisma.order.deleteMany({ where: { id: { in: ids } } });
    }

    await prisma.productRecipeIngredient.deleteMany({
      where: { inventoryItemId: { in: [itemFG.id, itemIng1.id, itemIng2.id, itemConc.id] } },
    });
    await prisma.productRecipe.deleteMany({
      where: { productId: { in: [productFG.id, productSalad.id, productConc.id] } },
    });
    await prisma.product.deleteMany({
      where: { id: { in: [productFG.id, productSalad.id, productConc.id] } },
    });
    await prisma.inventoryMovement.deleteMany({
      where: { inventoryItemId: { in: [itemFG.id, itemIng1.id, itemIng2.id, itemConc.id] } },
    });
    await prisma.inventoryItem.deleteMany({
      where: { id: { in: [itemFG.id, itemIng1.id, itemIng2.id, itemConc.id] } },
    });

    console.log('✅ Isolated test data cleaned up. Genuine inventory records intact.\n');
  }

  console.log('========================================================================');
  console.log(`PHASE 1.1.2 VERIFICATION SUMMARY: ${allPassed ? 'ALL TESTS PASSED (6/6) 🎉' : 'TESTS FAILED'}`);
  console.log('========================================================================\n');

  await app.close();
  process.exit(allPassed ? 0 : 1);
}

run().catch((err) => {
  console.error('Fatal error running verification:', err);
  process.exit(1);
});
