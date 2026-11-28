import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { PrismaService } from './modules/prisma/prisma.service';
import { AdminService } from './modules/admin/admin.service';
import { OrdersService } from './modules/orders/orders.service';
import { InventoryService } from './modules/inventory/inventory.service';
import { BadRequestException } from '@nestjs/common';

async function run() {
  console.log('🚀 Starting SALADOVA Phase 1.1.3 Atomic Transaction Integrity Verification Suite...\n');

  const app = await NestFactory.createApplicationContext(AppModule, { logger: false });
  const prisma = app.get(PrismaService);
  const adminService = app.get(AdminService);
  const ordersService = app.get(OrdersService);
  const inventoryService = app.get(InventoryService);

  // 1. Fetch prerequisite records
  const admin = await prisma.adminUser.findFirst();
  const kitchen = await prisma.kitchen.findFirst({ where: { isActive: true } });
  const slot = await prisma.deliverySlot.findFirst({ where: { kitchenId: kitchen?.id, isActive: true } });
  const category = await prisma.category.findFirst({ where: { isActive: true } });

  if (!admin || !kitchen || !slot || !category) {
    throw new Error('Prerequisites missing: Admin, Kitchen, Slot, or Category not found.');
  }

  const adminId = admin.id;
  const customerId = await ordersService.getOrCreateCustomerByPhone('9998887773', 'Test P113 Customer');
  const targetDateStr = new Date(Date.now() + 86400000 * 4).toISOString().split('T')[0];

  const baseOrderPayload = {
    customerName: 'Test P113 Customer',
    customerPhone: '9998887773',
    customerAddress: 'Flat 303, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    paymentMethod: 'UPI',
  };

  console.log(`Prerequisites OK: Kitchen ${kitchen.name}, Slot ${slot.name}, Test Date ${targetDateStr}`);

  // 2. Setup isolated test inventory items and product fixtures
  const testPrefix = `INV-TEST-P113-${Date.now().toString().slice(-4)}`;
  const fgSku = `${testPrefix}-FG`; // Finished Good (starting available = 20)
  const itemFG = await prisma.inventoryItem.create({
    data: {
      sku: fgSku,
      name: 'Test P113 Artisan Vinegar',
      category: 'FINISHED_GOODS',
      unitOfMeasure: 'bottle',
      currentStock: 20.0,
      reservedStock: 0.0,
      availableStock: 20.0,
    },
  });

  const productFG = await prisma.product.create({
    data: {
      categoryId: category.id,
      sku: fgSku.replace('INV-', ''),
      name: 'Test P113 Product Bottle',
      productType: 'SPICES_ROOTS_PRODUCT',
      basePrice: 280.0,
      unitOfMeasure: 'bottle',
    },
  });

  console.log('✅ Isolated test fixtures created successfully.\n');

  let allPassed = true;

  try {
    // =========================================================================
    // SCENARIO A: Successful Confirmation (Unified Atomic Commit)
    // =========================================================================
    console.log('--- TEST SCENARIO A: Successful Confirmation (Unified Atomic Commit) ---');
    const orderA = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 2 }],
    });

    const confResultA = await adminService.updateOrderStatus(orderA.order.id, { status: 'CONFIRMED' }, adminId);
    const updatedOrderA = await prisma.order.findUnique({ where: { id: orderA.order.id } });
    const stockA = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const movementsA = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderA.order.id, movementType: 'STOCK_RESERVED' },
    });

    const passedA =
      confResultA.success &&
      updatedOrderA?.status === 'CONFIRMED' &&
      updatedOrderA?.allocatedInventoryAt !== null &&
      Number(stockA?.reservedStock) === 2.0 &&
      Number(stockA?.availableStock) === 18.0 &&
      movementsA.length === 1 &&
      Number(movementsA[0].quantity) === 2.0;

    console.log(`  Order Status: ${updatedOrderA?.status}`);
    console.log(`  Allocated At: ${updatedOrderA?.allocatedInventoryAt?.toISOString()}`);
    console.log(`  Item Stock -> Current: ${stockA?.currentStock}, Reserved: ${stockA?.reservedStock}, Available: ${stockA?.availableStock}`);
    console.log(`  STOCK_RESERVED Movements: ${movementsA.length}`);
    console.log(`  RESULT A: ${passedA ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedA) allPassed = false;

    // =========================================================================
    // SCENARIO B: Forced Status Update Failure -> Complete Rollback
    // =========================================================================
    console.log('--- TEST SCENARIO B: Forced Order Update Failure & Complete Rollback ---');
    const orderB = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 3 }],
    });

    const stockBeforeB = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Simulate an atomic transaction where reservation succeeds, but a downstream write inside the transaction fails
    let simulatedFailureCaught = false;
    try {
      await prisma.$transaction(async (tx) => {
        // Step 1: Lock order
        const [locked] = await tx.$queryRaw<any[]>`SELECT id FROM orders WHERE id = ${orderB.order.id}::uuid FOR UPDATE`;
        // Step 2: Reserve inventory within tx
        await inventoryService.reserveOrderInventory(orderB.order.id, adminId, tx);
        // Step 3: Simulate downstream failure before order status commits
        throw new Error('SIMULATED_DATABASE_FAILURE_AFTER_RESERVATION');
      });
    } catch (err: any) {
      if (err.message === 'SIMULATED_DATABASE_FAILURE_AFTER_RESERVATION') {
        simulatedFailureCaught = true;
      }
    }

    const orderBAfter = await prisma.order.findUnique({ where: { id: orderB.order.id } });
    const stockAfterB = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const movementsB = await prisma.inventoryMovement.findMany({ where: { referenceId: orderB.order.id } });

    const passedB =
      simulatedFailureCaught &&
      orderBAfter?.status === 'RECEIVED' &&
      orderBAfter?.allocatedInventoryAt === null &&
      Number(stockAfterB?.reservedStock) === Number(stockBeforeB?.reservedStock) &&
      Number(stockAfterB?.availableStock) === Number(stockBeforeB?.availableStock) &&
      movementsB.length === 0;

    console.log(`  Simulated Failure Caught: ${simulatedFailureCaught ? 'YES' : 'NO'}`);
    console.log(`  Order Status Remains: ${orderBAfter?.status}`);
    console.log(`  Allocated Timestamp Remains: ${orderBAfter?.allocatedInventoryAt ?? 'null'}`);
    console.log(`  Reserved Stock Remains Unchanged: ${Number(stockAfterB?.reservedStock) === Number(stockBeforeB?.reservedStock) ? 'YES' : 'NO'}`);
    console.log(`  Zero Movement Records Logged: ${movementsB.length === 0 ? 'YES' : 'NO'}`);
    console.log(`  RESULT B: ${passedB ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedB) allPassed = false;

    // =========================================================================
    // SCENARIO C: Insufficient Inventory Rollback
    // =========================================================================
    console.log('--- TEST SCENARIO C: Insufficient Inventory Transaction Rollback ---');
    const orderC = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 100 }], // Available is only 18!
    });

    let scenarioCError: any = null;
    try {
      await adminService.updateOrderStatus(orderC.order.id, { status: 'CONFIRMED' }, adminId);
    } catch (err) {
      scenarioCError = err;
    }

    const orderCAfter = await prisma.order.findUnique({ where: { id: orderC.order.id } });
    const movementsC = await prisma.inventoryMovement.findMany({ where: { referenceId: orderC.order.id } });

    const passedC =
      scenarioCError instanceof BadRequestException &&
      orderCAfter?.status === 'RECEIVED' &&
      orderCAfter?.allocatedInventoryAt === null &&
      movementsC.length === 0;

    console.log(`  Error: "${scenarioCError?.message}"`);
    console.log(`  Order Status Remains: ${orderCAfter?.status}`);
    console.log(`  Allocated At: ${orderCAfter?.allocatedInventoryAt ?? 'null'}`);
    console.log(`  Movements Logged: ${movementsC.length}`);
    console.log(`  RESULT C: ${passedC ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedC) allPassed = false;

    // =========================================================================
    // SCENARIO D: Concurrent Confirmation and Cancellation
    // =========================================================================
    console.log('--- TEST SCENARIO D: Concurrent Confirmation and Cancellation Serialization ---');
    const orderD = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });

    const stockBeforeD = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Fire both CONFIRMED and CANCELLED concurrently on the same order
    const [resConfirmD, resCancelD] = await Promise.allSettled([
      adminService.updateOrderStatus(orderD.order.id, { status: 'CONFIRMED' }, adminId),
      adminService.updateOrderStatus(orderD.order.id, { status: 'CANCELLED' }, adminId),
    ]);

    const orderDAfter = await prisma.order.findUnique({ where: { id: orderD.order.id } });
    const stockAfterD = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Due to serialized row locking, if confirm ran first, cancel releases the stock; if cancel ran first, confirm rejects.
    // In both cases, the final state must be CANCELLED, with 0 net reservation held!
    const passedD =
      orderDAfter?.status === 'CANCELLED' &&
      Number(stockAfterD?.reservedStock) === Number(stockBeforeD?.reservedStock) &&
      Number(stockAfterD?.availableStock) === Number(stockBeforeD?.availableStock);

    console.log(`  Confirm Result: ${resConfirmD.status}`);
    console.log(`  Cancel Result: ${resCancelD.status}`);
    console.log(`  Final Order Status: ${orderDAfter?.status}`);
    console.log(`  Net Reserved Stock Held: ${stockAfterD?.reservedStock} (Consistent: ${passedD ? 'YES' : 'NO'})`);
    console.log(`  RESULT D: ${passedD ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedD) allPassed = false;

    // =========================================================================
    // SCENARIO E: Concurrent Duplicate Confirmations
    // =========================================================================
    console.log('--- TEST SCENARIO E: Concurrent Duplicate Confirmations Idempotency ---');
    const orderE = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });

    const stockBeforeE = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Fire 3 concurrent confirmations on Order E
    const resultsE = await Promise.allSettled([
      adminService.updateOrderStatus(orderE.order.id, { status: 'CONFIRMED' }, adminId),
      adminService.updateOrderStatus(orderE.order.id, { status: 'CONFIRMED' }, adminId),
      adminService.updateOrderStatus(orderE.order.id, { status: 'CONFIRMED' }, adminId),
    ]);

    const orderEAfter = await prisma.order.findUnique({ where: { id: orderE.order.id } });
    const stockAfterE = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const movementsE = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderE.order.id, movementType: 'STOCK_RESERVED' },
    });

    const allSucceededE = resultsE.every((r) => r.status === 'fulfilled');
    const passedE =
      allSucceededE &&
      orderEAfter?.status === 'CONFIRMED' &&
      Number(stockAfterE?.reservedStock) === Number(stockBeforeE?.reservedStock) + 1.0 &&
      movementsE.length === 1;

    console.log(`  Concurrent Confirmations Fulfilled: ${resultsE.filter((r) => r.status === 'fulfilled').length}/3`);
    console.log(`  Reserved Stock Delta: +${Number(stockAfterE?.reservedStock) - Number(stockBeforeE?.reservedStock)}`);
    console.log(`  STOCK_RESERVED Movements Count: ${movementsE.length} (Expected: exactly 1)`);
    console.log(`  RESULT E: ${passedE ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedE) allPassed = false;

    // =========================================================================
    // SCENARIO F: Successful Cancellation Releases Inventory Atomically
    // =========================================================================
    console.log('--- TEST SCENARIO F: Successful Cancellation Releases Inventory Atomically ---');
    // Take Order A (which has 2 units reserved from Scenario A)
    const stockBeforeF = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    await adminService.updateOrderStatus(orderA.order.id, { status: 'CANCELLED' }, adminId);

    const orderFAfter = await prisma.order.findUnique({ where: { id: orderA.order.id } });
    const stockAfterF = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const releaseMovementsF = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderA.order.id, movementType: 'STOCK_RELEASED' },
    });

    const passedF =
      orderFAfter?.status === 'CANCELLED' &&
      orderFAfter?.allocatedInventoryAt === null &&
      Number(stockAfterF?.reservedStock) === Number(stockBeforeF?.reservedStock) - 2.0 &&
      Number(stockAfterF?.availableStock) === Number(stockBeforeF?.availableStock) + 2.0 &&
      releaseMovementsF.length === 1 &&
      Number(releaseMovementsF[0].quantity) === 2.0;

    console.log(`  Order A Cancelled -> Status: ${orderFAfter?.status}`);
    console.log(`  Allocated Timestamp Cleared: ${orderFAfter?.allocatedInventoryAt === null ? 'YES' : 'NO'}`);
    console.log(`  Reserved Stock: ${stockBeforeF?.reservedStock} -> ${stockAfterF?.reservedStock}`);
    console.log(`  Available Stock: ${stockBeforeF?.availableStock} -> ${stockAfterF?.availableStock}`);
    console.log(`  STOCK_RELEASED Movements: ${releaseMovementsF.length}`);
    console.log(`  RESULT F: ${passedF ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedF) allPassed = false;

    // =========================================================================
    // SCENARIO G: Successful Completion Consumes Inventory Atomically
    // =========================================================================
    console.log('--- TEST SCENARIO G: Successful Completion Consumes Inventory Atomically ---');
    // Order E is CONFIRMED with 1 unit reserved. Transition to DELIVERED.
    const stockBeforeG = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    await adminService.updateOrderStatus(orderE.order.id, { status: 'DELIVERED' }, adminId);

    const orderGAfter = await prisma.order.findUnique({ where: { id: orderE.order.id } });
    const stockAfterG = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const consumeMovementsG = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderE.order.id, movementType: 'STOCK_CONSUMED' },
    });

    const passedG =
      orderGAfter?.status === 'DELIVERED' &&
      orderGAfter?.consumedInventoryAt !== null &&
      Number(stockAfterG?.currentStock) === Number(stockBeforeG?.currentStock) - 1.0 &&
      Number(stockAfterG?.reservedStock) === Number(stockBeforeG?.reservedStock) - 1.0 &&
      Number(stockAfterG?.availableStock) === Number(stockBeforeG?.availableStock) &&
      consumeMovementsG.length === 1 &&
      Number(consumeMovementsG[0].quantity) === 1.0;

    console.log(`  Order E Delivered -> Status: ${orderGAfter?.status}`);
    console.log(`  Consumed Timestamp Set: ${orderGAfter?.consumedInventoryAt?.toISOString()}`);
    console.log(`  Current Stock: ${stockBeforeG?.currentStock} -> ${stockAfterG?.currentStock}`);
    console.log(`  Reserved Stock: ${stockBeforeG?.reservedStock} -> ${stockAfterG?.reservedStock}`);
    console.log(`  Available Stock: ${stockBeforeG?.availableStock} -> ${stockAfterG?.availableStock}`);
    console.log(`  STOCK_CONSUMED Movements: ${consumeMovementsG.length}`);
    console.log(`  RESULT G: ${passedG ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedG) allPassed = false;

    // =========================================================================
    // SCENARIO H: Concurrent Completion and Cancellation Conflict Protection
    // =========================================================================
    console.log('--- TEST SCENARIO H: Concurrent Completion & Cancellation Conflict Protection ---');
    const orderH = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });
    await adminService.updateOrderStatus(orderH.order.id, { status: 'CONFIRMED' }, adminId);

    const stockBeforeH = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Fire DELIVERED and CANCELLED concurrently
    const [resDeliverH, resCancelH] = await Promise.allSettled([
      adminService.updateOrderStatus(orderH.order.id, { status: 'DELIVERED' }, adminId),
      adminService.updateOrderStatus(orderH.order.id, { status: 'CANCELLED' }, adminId),
    ]);

    const orderHAfter = await prisma.order.findUnique({ where: { id: orderH.order.id } });
    const stockAfterH = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Exactly one terminal state must win; the other must be rejected cleanly
    const oneWon =
      (resDeliverH.status === 'fulfilled' && resCancelH.status === 'rejected') ||
      (resDeliverH.status === 'rejected' && resCancelH.status === 'fulfilled');

    const consistentState =
      (orderHAfter?.status === 'DELIVERED' && Number(stockAfterH?.currentStock) === Number(stockBeforeH?.currentStock) - 1.0) ||
      (orderHAfter?.status === 'CANCELLED' && Number(stockAfterH?.reservedStock) === Number(stockBeforeH?.reservedStock) - 1.0);

    const passedH = oneWon && consistentState;
    console.log(`  Deliver Status: ${resDeliverH.status}`);
    console.log(`  Cancel Status: ${resCancelH.status}`);
    console.log(`  Winner Exclusivity: ${oneWon ? 'YES (One Succeeded, One Rejected)' : 'NO'}`);
    console.log(`  Final Terminal State: ${orderHAfter?.status}`);
    console.log(`  No Double Deduct / Inconsistent State: ${consistentState ? 'YES' : 'NO'}`);
    console.log(`  RESULT H: ${passedH ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedH) allPassed = false;

  } finally {
    // Clean up isolated test data
    console.log('--- Cleaning Up Isolated Test Data ---');
    const testOrders = await prisma.order.findMany({
      where: {
        items: {
          some: { productId: productFG.id },
        },
      },
      select: { id: true },
    });

    const ids = testOrders.map((o) => o.id);
    if (ids.length > 0) {
      await prisma.auditLog.deleteMany({ where: { resourceId: { in: ids } } });
      await prisma.inventoryMovement.deleteMany({ where: { referenceId: { in: ids } } });
      await prisma.orderItem.deleteMany({ where: { orderId: { in: ids } } });
      await prisma.order.deleteMany({ where: { id: { in: ids } } });
    }

    await prisma.product.deleteMany({ where: { id: productFG.id } });
    await prisma.inventoryMovement.deleteMany({ where: { inventoryItemId: itemFG.id } });
    await prisma.inventoryItem.deleteMany({ where: { id: itemFG.id } });

    console.log('✅ Isolated test data cleaned up. Genuine inventory records intact.\n');
  }

  console.log('========================================================================');
  console.log(`PHASE 1.1.3 VERIFICATION SUMMARY: ${allPassed ? 'ALL TESTS PASSED (8/8) 🎉' : 'TESTS FAILED'}`);
  console.log('========================================================================\n');

  await app.close();
  process.exit(allPassed ? 0 : 1);
}

run().catch((err) => {
  console.error('Fatal error in verification:', err);
  process.exit(1);
});
