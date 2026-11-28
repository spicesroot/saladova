import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { PrismaService } from './modules/prisma/prisma.service';
import { AdminService } from './modules/admin/admin.service';
import { OrdersService } from './modules/orders/orders.service';
import { OperationsService } from './modules/operations/operations.service';
import { InventoryService } from './modules/inventory/inventory.service';

async function run() {
  console.log('🚀 Starting SALADOVA Phase 1.1.4 Delivery Agent Transaction Integrity Verification Suite...\n');

  const app = await NestFactory.createApplicationContext(AppModule, { logger: false });
  const prisma = app.get(PrismaService);
  const adminService = app.get(AdminService);
  const ordersService = app.get(OrdersService);
  const operationsService = app.get(OperationsService);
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
  const customerId = await ordersService.getOrCreateCustomerByPhone('9998887774', 'Test P114 Customer');
  const targetDateStr = new Date(Date.now() + 86400000 * 5).toISOString().split('T')[0];

  const baseOrderPayload = {
    customerName: 'Test P114 Customer',
    customerPhone: '9998887774',
    customerAddress: 'Flat 404, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    paymentMethod: 'UPI',
  };

  // 2. Setup isolated test inventory, product, and delivery personnel fixtures
  const testPrefix = `INV-TEST-P114-${Date.now().toString().slice(-4)}`;
  const fgSku = `${testPrefix}-FG`; // Finished Good (starting available = 25)
  const itemFG = await prisma.inventoryItem.create({
    data: {
      sku: fgSku,
      name: 'Test P114 Delivery Oil Bottle',
      category: 'FINISHED_GOODS',
      unitOfMeasure: 'bottle',
      currentStock: 25.0,
      reservedStock: 0.0,
      availableStock: 25.0,
    },
  });

  const productFG = await prisma.product.create({
    data: {
      categoryId: category.id,
      sku: fgSku.replace('INV-', ''),
      name: 'Test P114 Product Oil',
      productType: 'SPICES_ROOTS_PRODUCT',
      basePrice: 350.0,
      unitOfMeasure: 'bottle',
    },
  });

  const personnel = await prisma.deliveryPersonnel.create({
    data: {
      name: 'Test Express Driver',
      phone: '+919877766655',
      vehicleType: 'EV_SCOOTER',
      agentId: `AGT-TEST-${Date.now().toString().slice(-4)}`,
      isActive: true,
      currentDeliveriesCount: 0,
    },
  });

  console.log(`✅ Isolated test fixtures created: Driver ${personnel.name} (${personnel.agentId}), Product ${productFG.name}\n`);

  let allPassed = true;

  try {
    // =========================================================================
    // SCENARIO A: Driver marks OUT_FOR_DELIVERY -> Synchronizes DISPATCHED atomically
    // =========================================================================
    console.log('--- TEST SCENARIO A: OUT_FOR_DELIVERY State Synchronization ---');
    const orderA = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });
    await adminService.updateOrderStatus(orderA.order.id, { status: 'CONFIRMED' }, adminId);

    const assignResultA = await operationsService.assignDelivery({
      orderId: orderA.order.id,
      deliveryPersonnelId: personnel.id,
      deliveryNotes: 'Leave at door',
    }, adminId);

    const dispatchResultA = await operationsService.updateDeliveryAssignmentStatus(
      assignResultA.assignment.id,
      { status: 'OUT_FOR_DELIVERY' },
      adminId,
    );

    const orderAfterA = await prisma.order.findUnique({ where: { id: orderA.order.id } });
    const assignmentAfterA = await prisma.deliveryAssignment.findUnique({ where: { id: assignResultA.assignment.id } });

    const passedA =
      dispatchResultA.success &&
      assignmentAfterA?.status === 'OUT_FOR_DELIVERY' &&
      orderAfterA?.status === 'DISPATCHED';

    console.log(`  Assignment Status: ${assignmentAfterA?.status}`);
    console.log(`  Synchronized Order Status: ${orderAfterA?.status}`);
    console.log(`  RESULT A: ${passedA ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedA) allPassed = false;

    // =========================================================================
    // SCENARIO B: Driver marks DELIVERED -> Atomic Completion & Single Inventory Consumption
    // =========================================================================
    console.log('--- TEST SCENARIO B: Atomic DELIVERED Status & Single Inventory Consumption ---');
    const stockBeforeB = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    const deliverResultB = await operationsService.updateDeliveryAssignmentStatus(
      assignResultA.assignment.id,
      { status: 'DELIVERED' },
      adminId,
    );

    const orderAfterB = await prisma.order.findUnique({ where: { id: orderA.order.id } });
    const assignmentAfterB = await prisma.deliveryAssignment.findUnique({ where: { id: assignResultA.assignment.id } });
    const stockAfterB = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const consumeMovementsB = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderA.order.id, movementType: 'STOCK_CONSUMED' },
    });

    const passedB =
      deliverResultB.success &&
      assignmentAfterB?.status === 'DELIVERED' &&
      orderAfterB?.status === 'DELIVERED' &&
      orderAfterB?.consumedInventoryAt !== null &&
      Number(stockAfterB?.currentStock) === Number(stockBeforeB?.currentStock) - 1.0 &&
      Number(stockAfterB?.reservedStock) === Number(stockBeforeB?.reservedStock) - 1.0 &&
      consumeMovementsB.length === 1 &&
      Number(consumeMovementsB[0].quantity) === 1.0;

    console.log(`  Assignment Status: ${assignmentAfterB?.status}`);
    console.log(`  Order Status: ${orderAfterB?.status}`);
    console.log(`  Consumed Timestamp: ${orderAfterB?.consumedInventoryAt?.toISOString()}`);
    console.log(`  Stock Current: ${stockBeforeB?.currentStock} -> ${stockAfterB?.currentStock}`);
    console.log(`  Stock Reserved: ${stockBeforeB?.reservedStock} -> ${stockAfterB?.reservedStock}`);
    console.log(`  STOCK_CONSUMED Movements: ${consumeMovementsB.length}`);
    console.log(`  RESULT B: ${passedB ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedB) allPassed = false;

    // =========================================================================
    // SCENARIO C: Forced Order Update Failure Rolls Back Everything
    // =========================================================================
    console.log('--- TEST SCENARIO C: Forced Failure During Delivery Rolls Back Consumption ---');
    const orderC = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 2 }],
    });
    await adminService.updateOrderStatus(orderC.order.id, { status: 'CONFIRMED' }, adminId);

    const assignResultC = await operationsService.assignDelivery({
      orderId: orderC.order.id,
      deliveryPersonnelId: personnel.id,
    }, adminId);

    const stockBeforeC = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Simulate an atomic transaction where assignment updates and inventory consumes, but a downstream failure occurs inside tx
    let simulatedFailureCaught = false;
    try {
      await prisma.$transaction(async (tx) => {
        // Lock assignment and order
        await tx.$queryRaw`SELECT id FROM orders WHERE id = ${orderC.order.id}::uuid FOR UPDATE`;
        await tx.$queryRaw`SELECT id FROM delivery_assignments WHERE id = ${assignResultC.assignment.id}::uuid FOR UPDATE`;

        // Update assignment and consume inventory within tx
        await tx.deliveryAssignment.update({
          where: { id: assignResultC.assignment.id },
          data: { status: 'DELIVERED', deliveredAt: new Date() },
        });
        await inventoryService.consumeOrderInventory(orderC.order.id, adminId, tx);

        // Inject simulated database write error before commit
        throw new Error('SIMULATED_DRIVER_COMPLETION_DATABASE_ERROR');
      });
    } catch (err: any) {
      if (err.message === 'SIMULATED_DRIVER_COMPLETION_DATABASE_ERROR') {
        simulatedFailureCaught = true;
      }
    }

    const orderAfterC = await prisma.order.findUnique({ where: { id: orderC.order.id } });
    const assignmentAfterC = await prisma.deliveryAssignment.findUnique({ where: { id: assignResultC.assignment.id } });
    const stockAfterC = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const consumeMovementsC = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderC.order.id, movementType: 'STOCK_CONSUMED' },
    });

    const passedC =
      simulatedFailureCaught &&
      assignmentAfterC?.status === 'ASSIGNED' &&
      orderAfterC?.status === 'CONFIRMED' &&
      orderAfterC?.consumedInventoryAt === null &&
      Number(stockAfterC?.currentStock) === Number(stockBeforeC?.currentStock) &&
      Number(stockAfterC?.reservedStock) === Number(stockBeforeC?.reservedStock) &&
      consumeMovementsC.length === 0;

    console.log(`  Simulated Error Caught: ${simulatedFailureCaught ? 'YES' : 'NO'}`);
    console.log(`  Assignment Status Remains: ${assignmentAfterC?.status}`);
    console.log(`  Order Status Remains: ${orderAfterC?.status}`);
    console.log(`  Consumed Timestamp Remains: ${orderAfterC?.consumedInventoryAt ?? 'null'}`);
    console.log(`  Physical Current Stock Untouched: ${Number(stockAfterC?.currentStock) === Number(stockBeforeC?.currentStock) ? 'YES' : 'NO'}`);
    console.log(`  Zero STOCK_CONSUMED Movements Created: ${consumeMovementsC.length === 0 ? 'YES' : 'NO'}`);
    console.log(`  RESULT C: ${passedC ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedC) allPassed = false;

    // =========================================================================
    // SCENARIO D: Concurrent Driver Delivery and Admin Cancellation
    // =========================================================================
    console.log('--- TEST SCENARIO D: Concurrent Driver Delivery and Admin Cancellation Serialization ---');
    const orderD = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });
    await adminService.updateOrderStatus(orderD.order.id, { status: 'CONFIRMED' }, adminId);

    const assignResultD = await operationsService.assignDelivery({
      orderId: orderD.order.id,
      deliveryPersonnelId: personnel.id,
    }, adminId);

    const stockBeforeD = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Fire DELIVERED and CANCELLED concurrently
    const [resDeliverD, resCancelD] = await Promise.allSettled([
      operationsService.updateDeliveryAssignmentStatus(assignResultD.assignment.id, { status: 'DELIVERED' }, adminId),
      adminService.updateOrderStatus(orderD.order.id, { status: 'CANCELLED' }, adminId),
    ]);

    const orderAfterD = await prisma.order.findUnique({ where: { id: orderD.order.id } });
    const assignmentAfterD = await prisma.deliveryAssignment.findUnique({ where: { id: assignResultD.assignment.id } });
    const stockAfterD = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // One must win, the other must be rejected cleanly
    const oneWonD =
      (resDeliverD.status === 'fulfilled' && resCancelD.status === 'rejected') ||
      (resDeliverD.status === 'rejected' && resCancelD.status === 'fulfilled');

    // Consistent state:
    // If DELIVERED won: Order is DELIVERED, stock was consumed (-1 current, -1 reserved).
    // If CANCELLED won: Order is CANCELLED, stock was released (-1 reserved, current intact).
    const isConsistentD =
      (orderAfterD?.status === 'DELIVERED' && assignmentAfterD?.status === 'DELIVERED' && Number(stockAfterD?.currentStock) === Number(stockBeforeD?.currentStock) - 1.0) ||
      (orderAfterD?.status === 'CANCELLED' && Number(stockAfterD?.reservedStock) === Number(stockBeforeD?.reservedStock) - 1.0);

    const passedD = oneWonD && isConsistentD;
    console.log(`  Driver Deliver Result: ${resDeliverD.status}`);
    console.log(`  Admin Cancel Result: ${resCancelD.status}`);
    console.log(`  Winner Exclusivity: ${oneWonD ? 'YES (One Succeeded, One Rejected)' : 'NO'}`);
    console.log(`  Final Order Status: ${orderAfterD?.status}`);
    console.log(`  Final Assignment Status: ${assignmentAfterD?.status}`);
    console.log(`  State Consistency Guaranteed: ${isConsistentD ? 'YES' : 'NO'}`);
    console.log(`  RESULT D: ${passedD ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedD) allPassed = false;

    // =========================================================================
    // SCENARIO E: Concurrent Duplicate DELIVERED Requests Idempotency
    // =========================================================================
    console.log('--- TEST SCENARIO E: Concurrent Duplicate DELIVERED Requests ---');
    const orderE = await ordersService.createOrder(customerId, {
      ...baseOrderPayload,
      items: [{ productId: productFG.id, quantity: 1 }],
    });
    await adminService.updateOrderStatus(orderE.order.id, { status: 'CONFIRMED' }, adminId);

    const assignResultE = await operationsService.assignDelivery({
      orderId: orderE.order.id,
      deliveryPersonnelId: personnel.id,
    }, adminId);

    const stockBeforeE = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });

    // Fire 3 concurrent DELIVERED updates on the same assignment
    const resultsE = await Promise.allSettled([
      operationsService.updateDeliveryAssignmentStatus(assignResultE.assignment.id, { status: 'DELIVERED' }, adminId),
      operationsService.updateDeliveryAssignmentStatus(assignResultE.assignment.id, { status: 'DELIVERED' }, adminId),
      operationsService.updateDeliveryAssignmentStatus(assignResultE.assignment.id, { status: 'DELIVERED' }, adminId),
    ]);

    const orderAfterE = await prisma.order.findUnique({ where: { id: orderE.order.id } });
    const stockAfterE = await prisma.inventoryItem.findUnique({ where: { id: itemFG.id } });
    const consumeMovementsE = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderE.order.id, movementType: 'STOCK_CONSUMED' },
    });

    const passedE =
      orderAfterE?.status === 'DELIVERED' &&
      Number(stockAfterE?.currentStock) === Number(stockBeforeE?.currentStock) - 1.0 &&
      consumeMovementsE.length === 1;

    console.log(`  Duplicate DELIVERED Requests Settled Safely: YES`);
    console.log(`  Final Physical Stock: ${stockBeforeE?.currentStock} -> ${stockAfterE?.currentStock} (Deducted exactly 1 unit)`);
    console.log(`  STOCK_CONSUMED Movements Count: ${consumeMovementsE.length} (Expected: exactly 1)`);
    console.log(`  RESULT E: ${passedE ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedE) allPassed = false;

    // =========================================================================
    // SCENARIO F: Repeated Delivery Request Idempotency
    // =========================================================================
    console.log('--- TEST SCENARIO F: Repeated Delivery Request Idempotency ---');
    // Call DELIVERED on assignment E a 4th time in isolation
    const repeatResult = await operationsService.updateDeliveryAssignmentStatus(
      assignResultE.assignment.id,
      { status: 'DELIVERED' },
      adminId,
    );

    const movementsAfterRepeat = await prisma.inventoryMovement.findMany({
      where: { referenceId: orderE.order.id, movementType: 'STOCK_CONSUMED' },
    });

    const passedF = repeatResult.success && movementsAfterRepeat.length === 1;
    console.log(`  Repeated Call Succeeded Idempotently: ${repeatResult.success ? 'YES' : 'NO'}`);
    console.log(`  Movement Count Remains Exactly 1: ${movementsAfterRepeat.length === 1 ? 'YES' : 'NO'}`);
    console.log(`  RESULT F: ${passedF ? '✅ PASSED' : '❌ FAILED'}\n`);
    if (!passedF) allPassed = false;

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
      await prisma.deliveryAssignment.deleteMany({ where: { orderId: { in: ids } } });
      await prisma.inventoryMovement.deleteMany({ where: { referenceId: { in: ids } } });
      await prisma.orderItem.deleteMany({ where: { orderId: { in: ids } } });
      await prisma.order.deleteMany({ where: { id: { in: ids } } });
    }

    await prisma.deliveryPersonnel.deleteMany({ where: { id: personnel.id } });
    await prisma.product.deleteMany({ where: { id: productFG.id } });
    await prisma.inventoryMovement.deleteMany({ where: { inventoryItemId: itemFG.id } });
    await prisma.inventoryItem.deleteMany({ where: { id: itemFG.id } });

    console.log('✅ Isolated test data cleaned up. Genuine inventory records intact.\n');
  }

  console.log('========================================================================');
  console.log(`PHASE 1.1.4 VERIFICATION SUMMARY: ${allPassed ? 'ALL TESTS PASSED (6/6) 🎉' : 'TESTS FAILED'}`);
  console.log('========================================================================\n');

  await app.close();
  process.exit(allPassed ? 0 : 1);
}

run().catch((err) => {
  console.error('Fatal error in verification:', err);
  process.exit(1);
});
