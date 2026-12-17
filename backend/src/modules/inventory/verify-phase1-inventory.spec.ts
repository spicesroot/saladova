import * as assert from 'node:assert/strict';
import { BadRequestException } from '@nestjs/common';
import {
  areUnitsCompatible,
  convertQuantity,
  getCompatibleUnits,
  normalizeUnit,
} from './unit-conversion.util';
import { InventoryService } from './inventory.service';
import { BusinessDivisionDto, InventoryMovementTypeDto } from './inventory.dto';
import { CatalogService } from '../catalog/catalog.service';

async function runTests() {
  let passed = 0;
  const test = async (name: string, fn: () => Promise<void> | void) => {
    await fn();
    passed++;
    console.log(`  ✓ ${name}`);
  };

  console.log('Running Phase 1 Inventory Foundation Tests...\n');

  // 1. Canonical Unit Conversion Tests
  await test('Unit normalization and g/kg, ml/L, pcs conversions', () => {
    assert.equal(normalizeUnit('grams'), 'g');
    assert.equal(normalizeUnit('kg'), 'kg');
    assert.equal(normalizeUnit('ltr'), 'L');
    assert.equal(normalizeUnit('ml'), 'ml');
    assert.equal(normalizeUnit('unit'), 'pcs');

    assert.equal(convertQuantity(2.5, 'kg', 'g'), 2500);
    assert.equal(convertQuantity(750, 'g', 'kg'), 0.75);
    assert.equal(convertQuantity(1.5, 'L', 'ml'), 1500);
    assert.equal(convertQuantity(500, 'ml', 'L'), 0.5);
    assert.equal(convertQuantity(4, 'unit', 'pcs'), 4);

    assert.equal(areUnitsCompatible('g', 'kg'), true);
    assert.equal(areUnitsCompatible('ml', 'L'), true);
    assert.equal(areUnitsCompatible('g', 'ml'), false);
    assert.deepEqual(getCompatibleUnits('kg'), ['g', 'kg']);
    assert.deepEqual(getCompatibleUnits('ml'), ['ml', 'L']);
    assert.deepEqual(getCompatibleUnits('pcs'), ['pcs']);
  });

  await test('Rejects incompatible unit conversions (g <-> ml, kg <-> pcs)', () => {
    assert.throws(() => convertQuantity(100, 'g', 'ml'), BadRequestException);
    assert.throws(() => convertQuantity(1, 'kg', 'pcs'), BadRequestException);
    assert.throws(() => convertQuantity(10, 'L', 'g'), BadRequestException);
  });

  // 2. InventoryService: Division Separation, Stock Adjustments, Low-Stock & Valuation
  await test('Fresh Food vs Pantry division filtering, adjustments with unit conversion, and low-stock alerts', async () => {
    const itemsStore: any[] = [
      {
        id: 'inv-fresh-1',
        sku: 'INV-ROMAINE',
        name: 'Romaine Lettuce',
        division: 'SALADOVA_FRESH',
        category: 'PRODUCE',
        unitOfMeasure: 'g',
        currentStock: 1000,
        reservedStock: 200,
        availableStock: 800,
        reorderLevel: 1000,
        maxStock: 5000,
        unitCost: 0.4,
        isActive: true,
      },
      {
        id: 'inv-pantry-1',
        sku: 'INV-SPICES-VINEGAR',
        name: 'Coconut Vinegar 500ml',
        division: 'SPICES_ROOTS_PANTRY',
        category: 'FINISHED_GOODS',
        unitOfMeasure: 'pcs',
        currentStock: 25,
        reservedStock: 0,
        availableStock: 25,
        reorderLevel: 10,
        maxStock: 100,
        unitCost: 180,
        isActive: true,
      },
      {
        id: 'inv-ambiguous-1',
        sku: 'INV-LEGACY-01',
        name: 'Legacy Unclassified Item',
        division: null,
        category: 'MISC',
        unitOfMeasure: 'pcs',
        currentStock: 0,
        reservedStock: 0,
        availableStock: 0,
        reorderLevel: 5,
        maxStock: 50,
        unitCost: 10,
        isActive: true,
      },
    ];
    const movements: any[] = [];

    const mockPrisma: any = {
      inventoryItem: {
        findMany: async ({ where }: any) => {
          return itemsStore.filter((it) => {
            if (where?.isActive !== undefined && it.isActive !== where.isActive) return false;
            if (where?.division !== undefined && it.division !== where.division) return false;
            return true;
          });
        },
        findUnique: async ({ where }: any) =>
          itemsStore.find((it) => it.id === where.id || it.sku === where.sku) ?? null,
        create: async ({ data }: any) => {
          const created = { id: `inv-${itemsStore.length + 1}`, ...data, isActive: true };
          itemsStore.push(created);
          return created;
        },
        update: async ({ where, data }: any) => {
          const item = itemsStore.find((it) => it.id === where.id);
          Object.assign(item, data);
          return item;
        },
      },
      inventoryMovement: {
        create: async ({ data }: any) => {
          movements.push(data);
          return data;
        },
      },
      auditLog: {
        create: async ({ data }: any) => data,
      },
      $transaction: async (ops: any[]) => Promise.all(ops),
    };

    const service = new InventoryService(mockPrisma);

    const freshItems = await service.getItems({ division: 'SALADOVA_FRESH' });
    assert.equal(freshItems.length, 1);
    assert.equal(freshItems[0].sku, 'INV-ROMAINE');

    const pantryItems = await service.getItems({ division: 'SPICES_ROOTS_PANTRY' });
    assert.equal(pantryItems.length, 1);
    assert.equal(pantryItems[0].sku, 'INV-SPICES-VINEGAR');

    const unclassified = await service.getItems({ division: 'UNCLASSIFIED' });
    assert.equal(unclassified.length, 1);
    assert.equal(unclassified[0].sku, 'INV-LEGACY-01');

    // Low stock alerts scoped by division
    const freshAlerts = await service.getLowStockAlerts('SALADOVA_FRESH');
    assert.equal(freshAlerts.length, 1);
    const pantryAlerts = await service.getLowStockAlerts('SPICES_ROOTS_PANTRY');
    assert.equal(pantryAlerts.length, 0);

    // Valuation scoped by division
    const pantryVal = await service.getValuationSummary('SPICES_ROOTS_PANTRY');
    assert.equal(pantryVal.totalItems, 1);
    assert.equal(pantryVal.totalValuation, 4500);

    // Create item normalizes unit ('grams' -> 'g')
    const created = await service.createItem(
      {
        sku: 'INV-AVOCADO',
        name: 'Hass Avocado',
        division: BusinessDivisionDto.SALADOVA_FRESH,
        category: 'PRODUCE',
        unitOfMeasure: 'grams',
        currentStock: 500,
      },
      'admin-1',
    );
    assert.equal(created.unitOfMeasure, 'g');
    assert.equal(created.division, 'SALADOVA_FRESH');

    // Adjust Romaine Lettuce by +1.5 kg -> converts to +1500 g
    const adj = await service.manualStockAdjustment(
      {
        inventoryItemId: 'inv-fresh-1',
        movementType: InventoryMovementTypeDto.STOCK_ADJUSTMENT,
        quantityDelta: 1.5,
        unitOfMeasure: 'kg',
        reason: 'Morning crate weight check',
      },
      'admin-1',
    );
    assert.equal(adj.item.currentStock, 2500);
    assert.equal(adj.item.availableStock, 2300);
    assert.equal(adj.movement.unitOfMeasure, 'g');
    assert.equal(adj.movement.quantity, 1500);

    // Reject incompatible adjustment unit (ml on g item)
    await assert.rejects(
      () =>
        service.manualStockAdjustment(
          {
            inventoryItemId: 'inv-fresh-1',
            movementType: InventoryMovementTypeDto.STOCK_WASTAGE,
            quantityDelta: -100,
            unitOfMeasure: 'ml',
            reason: 'Invalid unit test',
          },
          'admin-1',
        ),
      BadRequestException,
    );
  });

  // 3. Order Inventory Reservation, BYOS Ingredient Library Mapping & Consumption
  await test('Order reservation & consumption with BYOS ingredient library mapping and kg/g conversion', async () => {
    const invRows: Record<string, any> = {
      '11111111-1111-1111-1111-111111111111': {
        id: '11111111-1111-1111-1111-111111111111',
        sku: 'INV-QUINOA',
        name: 'Tri-Color Quinoa',
        division: 'SALADOVA_FRESH',
        unitOfMeasure: 'kg',
        current_stock: 5,
        reserved_stock: 0,
        available_stock: 5,
        currentStock: 5,
        reservedStock: 0,
        availableStock: 5,
        unit_of_measure: 'kg',
      },
      '22222222-2222-2222-2222-222222222222': {
        id: '22222222-2222-2222-2222-222222222222',
        sku: 'INV-SPICES-VINEGAR',
        name: 'Coconut Vinegar 500ml',
        division: 'SPICES_ROOTS_PANTRY',
        unitOfMeasure: 'pcs',
        current_stock: 10,
        reserved_stock: 0,
        available_stock: 10,
        currentStock: 10,
        reservedStock: 0,
        availableStock: 10,
        unit_of_measure: 'pcs',
      },
    };
    const movements: any[] = [];
    const orderState: any = {
      id: 'order-1',
      orderNumber: 'ORD-1001',
      allocatedInventoryAt: null,
      consumedInventoryAt: null,
      items: [
        // Product with active recipe using g -> kg unit conversion
        {
          id: 'oi-1',
          quantity: 2,
          product: {
            id: 'prod-recipe-1',
            sku: 'PROD-QUINOA-PACK',
            name: 'Quinoa Pack',
            productType: 'HEALTHY_BOWL',
            recipes: [
              {
                isActive: true,
                ingredients: [
                  {
                    inventoryItemId: '11111111-1111-1111-1111-111111111111',
                    quantityPerPortion: 250,
                    unitOfMeasure: 'g',
                    inventoryItem: {
                      id: '11111111-1111-1111-1111-111111111111',
                      name: 'Quinoa Base',
                      unitOfMeasure: 'kg',
                    },
                  },
                ],
              },
            ],
          },
          customConfiguration: null,
        },
        // Spices Roots finished product
        {
          id: 'oi-2',
          quantity: 3,
          product: {
            id: 'prod-sr-1',
            sku: 'SPICES-VINEGAR',
            name: 'Coconut Vinegar 500ml',
            productType: 'SPICES_ROOTS_PRODUCT',
            recipes: [],
          },
          customConfiguration: null,
        },
      ],
    };

    const txMock: any = {
      order: {
        findUnique: async () => orderState,
        update: async ({ data }: any) => Object.assign(orderState, data),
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
                  inventoryItemId: '11111111-1111-1111-1111-111111111111',
                  grams: 250,
                  unitOfMeasure: 'g',
                },
              ],
            }),
          },
        ],
      },
      inventoryItem: {
        findUnique: async ({ where }: any) => invRows[where.id] ?? null,
        findFirst: async () => invRows['22222222-2222-2222-2222-222222222222'],
        update: async ({ where, data }: any) => {
          const r = invRows[where.id];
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
          movements.push(data);
          return data;
        },
      },
      $queryRaw: async (_strings: TemplateStringsArray, invId: string) => {
        return invRows[invId] ? [invRows[invId]] : [];
      },
    };

    const service = new InventoryService(txMock);
    await service.reserveOrderInventory('order-1', 'admin-1', txMock);

    // 2 orders * 250g = 500g -> converted to 0.5 kg on kg-tracked Quinoa
    assert.equal(invRows['11111111-1111-1111-1111-111111111111'].reservedStock, 0.5);
    assert.equal(invRows['11111111-1111-1111-1111-111111111111'].availableStock, 4.5);
    // 3 pcs of Coconut Vinegar reserved
    assert.equal(invRows['22222222-2222-2222-2222-222222222222'].reservedStock, 3);
    assert.equal(invRows['22222222-2222-2222-2222-222222222222'].availableStock, 7);
    assert.ok(movements.some((m) => String(m.reason).includes('Quinoa Base')));

    await service.consumeOrderInventory('order-1', 'admin-1', txMock);
    assert.equal(invRows['11111111-1111-1111-1111-111111111111'].currentStock, 4.5);
    assert.equal(invRows['11111111-1111-1111-1111-111111111111'].reservedStock, 0);
    assert.equal(invRows['22222222-2222-2222-2222-222222222222'].currentStock, 7);
    assert.equal(invRows['22222222-2222-2222-2222-222222222222'].reservedStock, 0);
  });

  // 4. Product Recipe Synchronization on BOTH Create and Update
  await test('CatalogService.createProduct and updateProduct both synchronize ProductRecipe', async () => {
    const createdRecipes: any[] = [];
    const mockCatalogPrisma: any = {
      category: {
        findUnique: async ({ where }: any) => ({ id: where.id, code: 'READY_SALADS', name: 'Ready Salads' }),
      },
      product: {
        findUnique: async ({ where }: any) =>
          where.id === 'prod-1'
            ? { id: 'prod-1', sku: 'SALAD-01', name: 'Caesar Salad', basePrice: 250, isActive: true }
            : null,
        create: async ({ data }: any) => ({
          id: 'prod-1',
          sku: data.sku,
          name: data.name,
          categoryId: 'cat-1',
          productType: data.productType,
          basePrice: data.basePrice,
          isActive: true,
        }),
        update: async ({ data }: any) => ({
          id: 'prod-1',
          sku: 'SALAD-01',
          name: data.name ?? 'Caesar Salad',
          basePrice: data.basePrice ?? 250,
          isActive: true,
        }),
      },
      inventoryItem: {
        findMany: async () => [
          { id: 'inv-romaine', name: 'Romaine Lettuce', unitOfMeasure: 'g' },
        ],
      },
      productRecipe: {
        findFirst: async () =>
          createdRecipes.length > 0
            ? { ...createdRecipes[createdRecipes.length - 1], ingredients: [] }
            : null,
        update: async () => ({}),
        create: async ({ data }: any) => {
          const rec = { id: `rec-${createdRecipes.length + 1}`, ...data };
          createdRecipes.push(rec);
          return rec;
        },
      },
      auditLog: {
        create: async () => ({}),
      },
      $transaction: async (fn: any) => fn(mockCatalogPrisma),
    };

    const catalogService = new CatalogService(mockCatalogPrisma);

    await catalogService.createProduct(
      {
        categoryId: 'cat-1',
        sku: 'SALAD-01',
        name: 'Caesar Salad',
        productType: 'READY_SALAD' as any,
        measurementType: 'FIXED_VARIANT' as any,
        basePrice: 250,
        metadataJson: {
          ingredientBreakdown: [
            { inventoryItemId: 'inv-romaine', grams: 120, unit: 'g' },
          ],
        },
      } as any,
      'admin-1',
    );
    assert.equal(createdRecipes.length, 1);
    assert.equal(createdRecipes[0].version, 1);

    await catalogService.updateProduct(
      'prod-1',
      {
        metadataJson: {
          ingredientBreakdown: [
            { inventoryItemId: 'inv-romaine', grams: 0.15, unit: 'kg' },
          ],
        },
      } as any,
      'admin-1',
    );
    assert.equal(createdRecipes.length, 2);
    assert.equal(createdRecipes[1].version, 2);
  });

  console.log(`\nAll ${passed} Phase 1 tests passed!`);
}

runTests().catch((err) => {
  console.error('Test failed:', err);
  process.exit(1);
});
