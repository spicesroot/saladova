import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { PrismaService } from './modules/prisma/prisma.service';
import { InventoryService } from './modules/inventory/inventory.service';
import { OrdersService } from './modules/orders/orders.service';
import { AdminService } from './modules/admin/admin.service';
import { OperationsService } from './modules/operations/operations.service';

interface StockSnapshot {
  currentStock: number;
  reservedStock: number;
  availableStock: number;
}

async function getStockMap(prisma: PrismaService): Promise<Map<string, StockSnapshot>> {
  const items = await prisma.inventoryItem.findMany();
  const map = new Map<string, StockSnapshot>();
  for (const it of items) {
    map.set(it.sku, {
      currentStock: Number(it.currentStock),
      reservedStock: Number(it.reservedStock),
      availableStock: Number(it.availableStock),
    });
  }
  return map;
}

function printDelta(sku: string, before: StockSnapshot, after: StockSnapshot) {
  const currentDelta = after.currentStock - before.currentStock;
  const reservedDelta = after.reservedStock - before.reservedStock;
  const availableDelta = after.availableStock - before.availableStock;
  console.log(`    [${sku}] current: ${currentDelta}, reserved: ${reservedDelta}, available: ${availableDelta}`);
}

async function run() {
  console.log('🚀 Starting SALADOVA Phase 1.1 Verification Suite...\n');

  const app = await NestFactory.createApplicationContext(AppModule, { logger: false });
  const prisma = app.get(PrismaService);
  const inventoryService = app.get(InventoryService);
  const ordersService = app.get(OrdersService);
  const adminService = app.get(AdminService);
  const operationsService = app.get(OperationsService);

  // Retrieve baseline operational kitchen & delivery slot
  const kitchen = await prisma.kitchen.findFirst({ where: { isActive: true } });
  if (!kitchen) throw new Error('No active kitchen found.');
  const slot = await prisma.deliverySlot.findFirst({ where: { kitchenId: kitchen.id, isActive: true } });
  if (!slot) throw new Error('No active slot found.');

  // Create or retrieve a test customer
  const customerId = await ordersService.getOrCreateCustomerByPhone('9998887771', 'Test Verification Customer');
  const admin = await prisma.adminUser.findFirst();
  const adminId = admin ? admin.id : '00000000-0000-0000-0000-000000000001';

  const upcomingDate = new Date(Date.now() + 86400000 * 2);
  const targetDateStr = upcomingDate.toISOString().split('T')[0];

  // =========================================================================
  // SCENARIO A: Confirming a Salad order must deduct appropriate salad ingredients
  // =========================================================================
  console.log('--- TEST SCENARIO A: Single Salad Order (Avocado Zest & Quinoa Crunch) ---');
  const stockBeforeA = await getStockMap(prisma);

  const orderA = await ordersService.createOrder(customerId, {
    customerName: 'Test Verification Customer',
    customerPhone: '9998887771',
    customerAddress: 'Flat 101, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    idempotencyKey: `TEST-ORD-A-${Date.now()}`,
    items: [
      {
        productId: 'SALAD-AVOCADO-CRUNCH',
        name: 'Avocado Zest & Quinoa Crunch Salad',
        quantity: 1,
        unitPrice: 349.0,
      },
    ],
  });

  // Confirm order to trigger inventory reservation
  await adminService.updateOrderStatus(orderA.order.id, { status: 'CONFIRMED' }, adminId);
  const stockAfterA = await getStockMap(prisma);

  // Verifications for A:
  // - Salad ingredients should be reserved: INV-BOWL-750 (+1), INV-GREENS-ROMAINE (+90g), INV-AVOCADO (+80g), INV-QUINOA (+60g), INV-DRESSING-PREBIOTIC (+35ml)
  // - Natural products finished goods should NOT be touched: INV-SPICES-COCONUT-VINEGAR-500ML (0), INV-SPICES-COCONUT-SUGAR-1KG (0)
  const bowlReservedA = (stockAfterA.get('INV-BOWL-750')?.reservedStock || 0) - (stockBeforeA.get('INV-BOWL-750')?.reservedStock || 0);
  const greensReservedA = (stockAfterA.get('INV-GREENS-ROMAINE')?.reservedStock || 0) - (stockBeforeA.get('INV-GREENS-ROMAINE')?.reservedStock || 0);
  const avocadoReservedA = (stockAfterA.get('INV-AVOCADO')?.reservedStock || 0) - (stockBeforeA.get('INV-AVOCADO')?.reservedStock || 0);
  const vinegarReservedA = (stockAfterA.get('INV-SPICES-COCONUT-VINEGAR-500ML')?.reservedStock || 0) - (stockBeforeA.get('INV-SPICES-COCONUT-VINEGAR-500ML')?.reservedStock || 0);

  console.log(`  Stock reservation deltas for Salad order:`);
  printDelta('INV-BOWL-750', stockBeforeA.get('INV-BOWL-750')!, stockAfterA.get('INV-BOWL-750')!);
  printDelta('INV-GREENS-ROMAINE', stockBeforeA.get('INV-GREENS-ROMAINE')!, stockAfterA.get('INV-GREENS-ROMAINE')!);
  printDelta('INV-AVOCADO', stockBeforeA.get('INV-AVOCADO')!, stockAfterA.get('INV-AVOCADO')!);
  printDelta('INV-SPICES-COCONUT-VINEGAR-500ML', stockBeforeA.get('INV-SPICES-COCONUT-VINEGAR-500ML')!, stockAfterA.get('INV-SPICES-COCONUT-VINEGAR-500ML')!);

  const passedA = bowlReservedA === 1 && greensReservedA === 90 && avocadoReservedA === 80 && vinegarReservedA === 0;
  console.log(`  RESULT A: ${passedA ? '✅ PASSED' : '❌ FAILED'}\n`);

  // =========================================================================
  // SCENARIO B: Confirming Coconut Vinegar order must deduct Natural Product finished goods only
  // =========================================================================
  console.log('--- TEST SCENARIO B: Single Coconut Vinegar Order (2 Bottles) ---');
  const stockBeforeB = await getStockMap(prisma);

  const orderB = await ordersService.createOrder(customerId, {
    customerName: 'Test Verification Customer',
    customerPhone: '9998887771',
    customerAddress: 'Flat 101, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    idempotencyKey: `TEST-ORD-B-${Date.now()}`,
    items: [
      {
        productId: 'SPICES-COCONUT-VINEGAR-500ML',
        name: 'Spices Roots Raw Coconut Vinegar (with Mother)',
        quantity: 2,
        unitPrice: 280.0,
      },
    ],
  });

  await adminService.updateOrderStatus(orderB.order.id, { status: 'CONFIRMED' }, adminId);
  const stockAfterB = await getStockMap(prisma);

  const vinegarReservedB = (stockAfterB.get('INV-SPICES-COCONUT-VINEGAR-500ML')?.reservedStock || 0) - (stockBeforeB.get('INV-SPICES-COCONUT-VINEGAR-500ML')?.reservedStock || 0);
  const bowlReservedB = (stockAfterB.get('INV-BOWL-750')?.reservedStock || 0) - (stockBeforeB.get('INV-BOWL-750')?.reservedStock || 0);
  const greensReservedB = (stockAfterB.get('INV-GREENS-ROMAINE')?.reservedStock || 0) - (stockBeforeB.get('INV-GREENS-ROMAINE')?.reservedStock || 0);
  const avocadoReservedB = (stockAfterB.get('INV-AVOCADO')?.reservedStock || 0) - (stockBeforeB.get('INV-AVOCADO')?.reservedStock || 0);

  console.log(`  Stock reservation deltas for Coconut Vinegar order:`);
  printDelta('INV-SPICES-COCONUT-VINEGAR-500ML', stockBeforeB.get('INV-SPICES-COCONUT-VINEGAR-500ML')!, stockAfterB.get('INV-SPICES-COCONUT-VINEGAR-500ML')!);
  printDelta('INV-BOWL-750', stockBeforeB.get('INV-BOWL-750')!, stockAfterB.get('INV-BOWL-750')!);
  printDelta('INV-GREENS-ROMAINE', stockBeforeB.get('INV-GREENS-ROMAINE')!, stockAfterB.get('INV-GREENS-ROMAINE')!);
  printDelta('INV-AVOCADO', stockBeforeB.get('INV-AVOCADO')!, stockAfterB.get('INV-AVOCADO')!);

  const passedB = vinegarReservedB === 2 && bowlReservedB === 0 && greensReservedB === 0 && avocadoReservedB === 0;
  console.log(`  RESULT B: ${passedB ? '✅ PASSED' : '❌ FAILED'}\n`);

  // =========================================================================
  // SCENARIO C: Confirming Natural Spices order must NOT deduct salad ingredients
  // =========================================================================
  console.log('--- TEST SCENARIO C: Natural Spices Order (3 Packs) ---');
  const stockBeforeC = await getStockMap(prisma);

  const orderC = await ordersService.createOrder(customerId, {
    customerName: 'Test Verification Customer',
    customerPhone: '9998887771',
    customerAddress: 'Flat 101, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    idempotencyKey: `TEST-ORD-C-${Date.now()}`,
    items: [
      {
        productId: 'SPICES-WHOLE-SPICES-200G',
        name: 'Spices Roots Handcrafted Artisanal Spices 200g',
        quantity: 3,
        unitPrice: 220.0,
      },
    ],
  });

  await adminService.updateOrderStatus(orderC.order.id, { status: 'CONFIRMED' }, adminId);
  const stockAfterC = await getStockMap(prisma);

  const spicesReservedC = (stockAfterC.get('INV-SPICES-WHOLE-SPICES-200G')?.reservedStock || 0) - (stockBeforeC.get('INV-SPICES-WHOLE-SPICES-200G')?.reservedStock || 0);
  const bowlReservedC = (stockAfterC.get('INV-BOWL-750')?.reservedStock || 0) - (stockBeforeC.get('INV-BOWL-750')?.reservedStock || 0);
  const greensReservedC = (stockAfterC.get('INV-GREENS-ROMAINE')?.reservedStock || 0) - (stockBeforeC.get('INV-GREENS-ROMAINE')?.reservedStock || 0);
  const avocadoReservedC = (stockAfterC.get('INV-AVOCADO')?.reservedStock || 0) - (stockBeforeC.get('INV-AVOCADO')?.reservedStock || 0);

  console.log(`  Stock reservation deltas for Natural Spices order:`);
  printDelta('INV-SPICES-WHOLE-SPICES-200G', stockBeforeC.get('INV-SPICES-WHOLE-SPICES-200G')!, stockAfterC.get('INV-SPICES-WHOLE-SPICES-200G')!);
  printDelta('INV-BOWL-750', stockBeforeC.get('INV-BOWL-750')!, stockAfterC.get('INV-BOWL-750')!);
  printDelta('INV-GREENS-ROMAINE', stockBeforeC.get('INV-GREENS-ROMAINE')!, stockAfterC.get('INV-GREENS-ROMAINE')!);
  printDelta('INV-AVOCADO', stockBeforeC.get('INV-AVOCADO')!, stockAfterC.get('INV-AVOCADO')!);

  const passedC = spicesReservedC === 3 && bowlReservedC === 0 && greensReservedC === 0 && avocadoReservedC === 0;
  console.log(`  RESULT C: ${passedC ? '✅ PASSED' : '❌ FAILED'}\n`);

  // =========================================================================
  // SCENARIO D: Mixed Salad + Natural Products order must update both types without double deductions
  // =========================================================================
  console.log('--- TEST SCENARIO D: Mixed Order (1 Salad + 1 Coconut Vinegar + 1 Natural Spices) ---');
  const stockBeforeD = await getStockMap(prisma);

  const orderD = await ordersService.createOrder(customerId, {
    customerName: 'Test Verification Customer',
    customerPhone: '9998887771',
    customerAddress: 'Flat 101, Test Residency, Horamavu',
    latitude: 13.0298,
    longitude: 77.6599,
    deliverySlotId: slot.id,
    deliveryDate: targetDateStr,
    idempotencyKey: `TEST-ORD-D-${Date.now()}`,
    items: [
      {
        productId: 'SALAD-AVOCADO-CRUNCH',
        name: 'Avocado Zest & Quinoa Crunch Salad',
        quantity: 1,
        unitPrice: 349.0,
      },
      {
        productId: 'SPICES-COCONUT-VINEGAR-500ML',
        name: 'Spices Roots Raw Coconut Vinegar (with Mother)',
        quantity: 1,
        unitPrice: 280.0,
      },
      {
        productId: 'SPICES-WHOLE-SPICES-200G',
        name: 'Spices Roots Handcrafted Artisanal Spices 200g',
        quantity: 1,
        unitPrice: 220.0,
      },
    ],
  });

  await adminService.updateOrderStatus(orderD.order.id, { status: 'CONFIRMED' }, adminId);
  const stockAfterD = await getStockMap(prisma);

  const bowlReservedD = (stockAfterD.get('INV-BOWL-750')?.reservedStock || 0) - (stockBeforeD.get('INV-BOWL-750')?.reservedStock || 0);
  const greensReservedD = (stockAfterD.get('INV-GREENS-ROMAINE')?.reservedStock || 0) - (stockBeforeD.get('INV-GREENS-ROMAINE')?.reservedStock || 0);
  const avocadoReservedD = (stockAfterD.get('INV-AVOCADO')?.reservedStock || 0) - (stockBeforeD.get('INV-AVOCADO')?.reservedStock || 0);
  const vinegarReservedD = (stockAfterD.get('INV-SPICES-COCONUT-VINEGAR-500ML')?.reservedStock || 0) - (stockBeforeD.get('INV-SPICES-COCONUT-VINEGAR-500ML')?.reservedStock || 0);
  const spicesReservedD = (stockAfterD.get('INV-SPICES-WHOLE-SPICES-200G')?.reservedStock || 0) - (stockBeforeD.get('INV-SPICES-WHOLE-SPICES-200G')?.reservedStock || 0);

  console.log(`  Stock reservation deltas for Mixed order:`);
  printDelta('INV-BOWL-750', stockBeforeD.get('INV-BOWL-750')!, stockAfterD.get('INV-BOWL-750')!);
  printDelta('INV-GREENS-ROMAINE', stockBeforeD.get('INV-GREENS-ROMAINE')!, stockAfterD.get('INV-GREENS-ROMAINE')!);
  printDelta('INV-AVOCADO', stockBeforeD.get('INV-AVOCADO')!, stockAfterD.get('INV-AVOCADO')!);
  printDelta('INV-SPICES-COCONUT-VINEGAR-500ML', stockBeforeD.get('INV-SPICES-COCONUT-VINEGAR-500ML')!, stockAfterD.get('INV-SPICES-COCONUT-VINEGAR-500ML')!);
  printDelta('INV-SPICES-WHOLE-SPICES-200G', stockBeforeD.get('INV-SPICES-WHOLE-SPICES-200G')!, stockAfterD.get('INV-SPICES-WHOLE-SPICES-200G')!);

  const passedD =
    bowlReservedD === 1 &&
    greensReservedD === 90 &&
    avocadoReservedD === 80 &&
    vinegarReservedD === 1 &&
    spicesReservedD === 1;
  console.log(`  RESULT D: ${passedD ? '✅ PASSED' : '❌ FAILED'}\n`);

  // =========================================================================
  // SCENARIO E: Kitchen Batch Generation Portion Calculation
  // =========================================================================
  console.log('--- TEST SCENARIO E: Kitchen Preparation Batch Portions ---');
  // Generate a preparation batch for today and verify that totalPortions excludes Natural Products
  const result = await operationsService.generatePreparationBatch(
    {
      deliverySlotId: slot.id,
      deliveryDate: targetDateStr,
    },
    adminId,
  );

  const batchRecord = result.batch;
  const summary = batchRecord.summaryJson as any;
  console.log(`  Batch #${batchRecord.id.substring(0, 8)} Generated:`);
  console.log(`    Total Kitchen Portions: ${batchRecord.totalPortions}`);
  console.log(`    Product Breakdown in Kitchen Batch:`, summary.productBreakdown);

  // In our tests, order A had 1 salad, order D had 1 salad.
  // Orders B (2 vinegars), C (3 spices), and the vinegar & spices in D MUST NOT be in productBreakdown!
  const hasNaturalProductsInBatch = summary.productBreakdown.some((p: any) =>
    p.name.includes('Vinegar') || p.name.includes('Spices') || p.name.includes('Sugar'),
  );

  const passedE = !hasNaturalProductsInBatch;
  console.log(`  Natural products excluded from kitchen prep: ${passedE ? 'YES' : 'NO'}`);
  console.log(`  RESULT E: ${passedE ? '✅ PASSED' : '❌ FAILED'}\n`);

  // =========================================================================
  // SUMMARY
  // =========================================================================
  const allPassed = passedA && passedB && passedC && passedD && passedE;
  console.log('====================================================');
  console.log(`VERIFICATION SUITE SUMMARY: ${allPassed ? 'ALL TESTS PASSED (5/5) 🎉' : 'FAILURES DETECTED'}`);
  console.log('====================================================\n');

  await app.close();
}

run().catch((e) => {
  console.error('Test execution error:', e);
  process.exit(1);
});
