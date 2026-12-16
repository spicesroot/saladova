import * as assert from 'node:assert/strict';
import { InventoryService } from '../inventory/inventory.service';
import { OperationsService } from './operations.service';

async function runTests() {
  let passed = 0;
  const test = async (name: string, fn: () => Promise<void> | void) => {
    await fn();
    passed++;
    console.log(`  ✓ ${name}`);
  };

  console.log('Running Phase 3 Kitchen & Daily Batches Tests...\n');

  const invStore: Record<string, any> = {
    '11111111-1111-1111-1111-111111111111': {
      id: '11111111-1111-1111-1111-111111111111',
      sku: 'INV-ROMAINE-01',
      name: 'Romaine Lettuce',
      division: 'SALADOVA_FRESH',
      unitOfMeasure: 'g',
      currentStock: 500,
      reservedStock: 0,
      availableStock: 500,
      current_stock: 500,
      reserved_stock: 0,
      available_stock: 500,
      unit_of_measure: 'g',
    },
    '22222222-2222-2222-2222-222222222222': {
      id: '22222222-2222-2222-2222-222222222222',
      sku: 'INV-QUINOA-01',
      name: 'Tri-Color Quinoa',
      division: 'SALADOVA_FRESH',
      unitOfMeasure: 'kg',
      currentStock: 0.2, // 200g available -> will show shortage when 350g needed
      reservedStock: 0,
      availableStock: 0.2,
      current_stock: 0.2,
      reserved_stock: 0,
      available_stock: 0.2,
      unit_of_measure: 'kg',
    },
    '33333333-3333-3333-3333-333333333333': {
      id: '33333333-3333-3333-3333-333333333333',
      sku: 'INV-SPICES-VINEGAR',
      name: 'Coconut Vinegar',
      division: 'SPICES_ROOTS_PANTRY',
      unitOfMeasure: 'pcs',
      currentStock: 20,
      reservedStock: 0,
      availableStock: 20,
      current_stock: 20,
      reserved_stock: 0,
      available_stock: 20,
      unit_of_measure: 'pcs',
    },
  };

  const ordersStore: any[] = [
    {
      id: 'ord-1',
      orderNumber: 'ORD-301',
      deliveryDate: new Date('2026-12-08T00:00:00.000Z'),
      deliverySlotId: 'slot-morning',
      status: 'CONFIRMED',
      allocatedInventoryAt: null,
      consumedInventoryAt: null,
      kitchenBatchId: null,
      items: [
        // Standard salad recipe: 150g Romaine * 2 = 300g Romaine
        {
          id: 'oi-1',
          itemNameSnapshot: 'Classic Caesar',
          quantity: 2,
          product: {
            id: 'prod-caesar',
            name: 'Classic Caesar',
            productType: 'READY_SALAD',
            recipes: [
              {
                ingredients: [
                  {
                    inventoryItemId: '11111111-1111-1111-1111-111111111111',
                    quantityPerPortion: 0.15,
                    unitOfMeasure: 'kg',
                    inventoryItem: invStore['11111111-1111-1111-1111-111111111111'],
                  },
                ],
              },
            ],
          },
          customConfiguration: null,
        },
        // BYOS salad: 200g Quinoa
        {
          id: 'oi-2',
          itemNameSnapshot: 'Custom Salad',
          quantity: 1,
          product: null,
          customConfiguration: {
            selections: [{ ingredientId: 'lib-quinoa', portions: 1 }],
          },
        },
        // Pantry finished product: MUST be excluded from kitchen prep batch
        {
          id: 'oi-3',
          itemNameSnapshot: 'Coconut Vinegar',
          quantity: 2,
          product: {
            id: 'prod-vinegar',
            sku: 'SPICES-VINEGAR',
            name: 'Coconut Vinegar',
            productType: 'SPICES_ROOTS_PRODUCT',
            recipes: [],
          },
          customConfiguration: null,
        },
      ],
    },
  ];

  const subDeliveriesStore: any[] = [
    {
      id: 'sd-1',
      subscriptionId: 'sub-1',
      deliveryDate: new Date('2026-12-08T00:00:00.000Z'),
      deliverySlotId: 'slot-morning',
      status: 'SCHEDULED',
      allocatedInventoryAt: null,
      consumedInventoryAt: null,
      kitchenBatchId: null,
      subscription: { subscriptionNumber: 'SUB-901', customer: { fullName: 'Riya', phone: '999' }, plan: { name: 'Weekly' } },
      deliverySlot: { id: 'slot-morning', name: 'Morning Slot', startTime: '07:00', endTime: '09:00' },
      mealSnapshot: {
        name: 'Quinoa Power Bowl',
        selections: [{ ingredientId: 'lib-quinoa', portions: 1 }], // +150g via override or 200g
      },
    },
  ];

  const batchesStore: any[] = [];
  const movementsStore: any[] = [];

  const mockPrisma: any = {
    kitchen: {
      findFirst: async () => ({
        id: 'kitchen-1',
        name: 'Horamavu Central Kitchen',
        code: 'KITCHEN_BLR',
        latitude: 13.0,
        longitude: 77.6,
        serviceRadiusKm: 10,
        dailyCapacityOrders: 200,
        openingTime: '06:00',
        closingTime: '22:00',
        deliverySlots: [{ id: 'slot-morning', name: 'Morning Slot', startTime: '07:00', endTime: '09:00' }],
        deliveryZones: [],
      }),
    },
    deliverySlot: {
      findUnique: async ({ where }: any) =>
        where.id === 'slot-morning'
          ? { id: 'slot-morning', name: 'Morning Slot', startTime: '07:00', endTime: '09:00' }
          : null,
    },
    platformSetting: {
      findMany: async () => [
        {
          key: 'ingredient_library',
          value: JSON.stringify({
            items: [
              {
                id: 'lib-quinoa',
                name: 'Quinoa Base',
                inventoryItemId: '22222222-2222-2222-2222-222222222222',
                grams: 150,
                unitOfMeasure: 'g',
              },
            ],
          }),
        },
      ],
    },
    inventoryItem: {
      findMany: async ({ where }: any) => {
        const ids: string[] = where?.id?.in ?? Object.keys(invStore);
        return ids.map((id) => invStore[id]).filter(Boolean);
      },
      findUnique: async ({ where }: any) => invStore[where.id] ?? null,
      findFirst: async () => invStore['33333333-3333-3333-3333-333333333333'],
      update: async ({ where, data }: any) => {
        const r = invStore[where.id];
        Object.assign(r, data, {
          current_stock: data.currentStock ?? r.current_stock,
          reserved_stock: data.reservedStock ?? r.reserved_stock,
          available_stock: data.availableStock ?? r.available_stock,
        });
        return r;
      },
    },
    inventoryMovement: {
      create: async ({ data }: any) => {
        movementsStore.push(data);
        return data;
      },
    },
    order: {
      findMany: async () => ordersStore,
      findUnique: async ({ where }: any) => ordersStore.find((o) => o.id === where.id) ?? null,
      update: async ({ where, data }: any) => {
        const o = ordersStore.find((x) => x.id === where.id);
        Object.assign(o, data);
        return o;
      },
      updateMany: async ({ where, data }: any) => {
        for (const o of ordersStore) {
          if (where?.id?.in && where.id.in.includes(o.id)) Object.assign(o, data);
        }
      },
    },
    subscriptionDelivery: {
      findMany: async () => subDeliveriesStore,
      findUnique: async ({ where }: any) => subDeliveriesStore.find((s) => s.id === where.id) ?? null,
      update: async ({ where, data }: any) => {
        const s = subDeliveriesStore.find((x) => x.id === where.id);
        Object.assign(s, data);
        return s;
      },
      updateMany: async ({ where, data }: any) => {
        for (const s of subDeliveriesStore) {
          if (where?.id?.in && where.id.in.includes(s.id)) Object.assign(s, data);
        }
      },
    },
    kitchenPreparationBatch: {
      findUnique: async ({ where }: any) => {
        const b = batchesStore.find(
          (x) =>
            x.id === where.id ||
            (where.kitchenId_deliverySlotId_batchDate &&
              x.deliverySlotId === where.kitchenId_deliverySlotId_batchDate.deliverySlotId),
        );
        if (!b) return null;
        return {
          ...b,
          deliverySlot: { id: 'slot-morning', name: 'Morning Slot', startTime: '07:00', endTime: '09:00' },
          orders: ordersStore.filter((o) => o.kitchenBatchId === b.id),
          subscriptionDeliveries: subDeliveriesStore.filter((s) => s.kitchenBatchId === b.id),
        };
      },
      findMany: async () =>
        batchesStore.map((b) => ({
          ...b,
          deliverySlot: { id: 'slot-morning', name: 'Morning Slot', startTime: '07:00', endTime: '09:00' },
          _count: {
            orders: ordersStore.filter((o) => o.kitchenBatchId === b.id).length,
            subscriptionDeliveries: subDeliveriesStore.filter((s) => s.kitchenBatchId === b.id).length,
          },
        })),
      upsert: async ({ update, create }: any) => {
        let b = batchesStore.find((x) => x.deliverySlotId === create.deliverySlotId);
        if (b) {
          Object.assign(b, update);
        } else {
          b = { id: `batch-${batchesStore.length + 1}`, ...create };
          batchesStore.push(b);
        }
        return {
          ...b,
          deliverySlot: { id: 'slot-morning', name: 'Morning Slot', startTime: '07:00', endTime: '09:00' },
        };
      },
      update: async ({ where, data }: any) => {
        const b = batchesStore.find((x) => x.id === where.id);
        Object.assign(b, data);
        return b;
      },
    },
    auditLog: { create: async () => ({}) },
    $queryRaw: async (_strings: TemplateStringsArray, invId: string) =>
      invStore[invId] ? [invStore[invId]] : [],
    $transaction: async (fn: any) => fn(mockPrisma),
  };

  const inventoryService = new InventoryService(mockPrisma);
  const opsService = new OperationsService(mockPrisma, inventoryService);

  await test('Idempotent daily batch generation with recipe, BYOS, subscription meals & shortage detection', async () => {
    const res1 = await opsService.generatePreparationBatch(
      { deliveryDate: '2026-12-08', deliverySlotId: 'slot-morning' },
      'admin-1',
    );
    const res2 = await opsService.generatePreparationBatch(
      { deliveryDate: '2026-12-08', deliverySlotId: 'slot-morning' },
      'admin-1',
    );

    assert.equal(batchesStore.length, 1); // Duplicate batch prevented
    assert.equal(res1.batch.id, res2.batch.id);
    assert.equal(ordersStore[0].kitchenBatchId, res1.batch.id);
    assert.equal(subDeliveriesStore[0].kitchenBatchId, res1.batch.id);

    // 2 Classic Caesar + 1 Custom Salad + 1 Subscription Bowl = 4 portions (Coconut Vinegar excluded!)
    assert.equal(res1.batch.totalPortions, 4);

    const romaineReq = res1.ingredientRequirements.find(
      (r: any) => r.inventoryItemId === '11111111-1111-1111-1111-111111111111',
    );
    const quinoaReq = res1.ingredientRequirements.find(
      (r: any) => r.inventoryItemId === '22222222-2222-2222-2222-222222222222',
    );
    assert.equal(romaineReq.requiredQty, 300); // 2 * 0.15kg -> 300g
    assert.equal(romaineReq.shortageQty, 0);
    assert.equal(quinoaReq.requiredQty, 0.3); // (150g BYOS + 150g Sub) -> 0.3kg
    assert.equal(quinoaReq.shortageQty, 0.1); // 0.3kg needed - 0.2kg avail = 0.1kg shortage

    // Prep sheet returns live shortage & breakdown
    const prepSheet = await opsService.getDailyPrepSheet('2026-12-08');
    assert.equal(prepSheet.batchesCount, 1);
    assert.equal(prepSheet.prepSheets[0].ingredientRequirements.length, 2);
  });

  await test('Batch lifecycle reserves, avoids double-reservation on pre-reserved orders, and releases on cancel', async () => {
    // Pre-reserve order 1 BEFORE batch moves to IN_PREPARATION
    await inventoryService.reserveOrderInventory('ord-1', 'admin-1', mockPrisma);
    assert.equal(invStore['11111111-1111-1111-1111-111111111111'].reservedStock, 300);

    // Give Quinoa enough stock (0.5kg) so subscription reservation succeeds
    invStore['22222222-2222-2222-2222-222222222222'].currentStock = 0.5;
    invStore['22222222-2222-2222-2222-222222222222'].availableStock = 0.35;
    invStore['22222222-2222-2222-2222-222222222222'].current_stock = 0.5;
    invStore['22222222-2222-2222-2222-222222222222'].available_stock = 0.35;

    await opsService.updateBatchStatus(
      batchesStore[0].id,
      { status: 'IN_PREPARATION' },
      'admin-1',
    );

    // Romaine must NOT be double-reserved (remains 300g, not 600g!)
    assert.equal(invStore['11111111-1111-1111-1111-111111111111'].reservedStock, 300);
    // Quinoa reserved: 0.15kg (Order 1) + 0.15kg (Subscription 1) = 0.3kg
    assert.equal(invStore['22222222-2222-2222-2222-222222222222'].reservedStock, 0.3);
    assert.equal(ordersStore[0].status, 'PREPARING');
    assert.equal(subDeliveriesStore[0].status, 'PREPARING');

    // Cancel batch -> releases both order and subscription reservations
    await opsService.updateBatchStatus(
      batchesStore[0].id,
      { status: 'CANCELLED', notes: 'Kitchen maintenance' },
      'admin-1',
    );
    assert.equal(invStore['11111111-1111-1111-1111-111111111111'].reservedStock, 0);
    assert.equal(invStore['22222222-2222-2222-2222-222222222222'].reservedStock, 0);
    assert.ok(movementsStore.some((m) => m.referenceType === 'SUBSCRIPTION_DELIVERY' && m.movementType === 'STOCK_RELEASED'));
  });

  await test('Batch completion consumes order & subscription inventory without double-consumption', async () => {
    // Reset flags for a clean completion cycle
    ordersStore[0].allocatedInventoryAt = null;
    ordersStore[0].consumedInventoryAt = null;
    ordersStore[0].status = 'CONFIRMED';
    subDeliveriesStore[0].allocatedInventoryAt = null;
    subDeliveriesStore[0].consumedInventoryAt = null;
    subDeliveriesStore[0].status = 'SCHEDULED';
    batchesStore[0].status = 'PLANNED';

    await opsService.updateBatchStatus(
      batchesStore[0].id,
      { status: 'IN_PREPARATION' },
      'admin-1',
    );
    await opsService.updateBatchStatus(
      batchesStore[0].id,
      { status: 'COMPLETED' },
      'admin-1',
    );
    // Calling COMPLETED / consumeOrderInventory again is idempotent (no double consumption)
    await inventoryService.consumeOrderInventory('ord-1', 'admin-1', mockPrisma);

    assert.equal(invStore['11111111-1111-1111-1111-111111111111'].currentStock, 200); // 500 - 300
    assert.equal(invStore['11111111-1111-1111-1111-111111111111'].reservedStock, 0);
    assert.equal(invStore['22222222-2222-2222-2222-222222222222'].currentStock, 0.2); // 0.5 - 0.3
    assert.equal(invStore['22222222-2222-2222-2222-222222222222'].reservedStock, 0);
  });

  console.log(`\nAll ${passed} Phase 3 tests passed!`);
}

runTests().catch((err) => {
  console.error('Phase 3 test failed:', err);
  process.exit(1);
});
