import * as assert from 'node:assert/strict';
import { BadRequestException } from '@nestjs/common';
import { OperationsService } from './operations.service';
import { BusinessDivisionDto } from '../inventory/inventory.dto';

async function runTests() {
  let passed = 0;
  const test = async (name: string, fn: () => Promise<void> | void) => {
    await fn();
    passed++;
    console.log(`  ✓ ${name}`);
  };

  console.log('Running Phase 2 Suppliers & Purchase Orders Tests...\n');

  const suppliersStore: any[] = [];
  const invStore: any[] = [
    {
      id: 'inv-romaine',
      sku: 'INV-ROMAINE-01',
      name: 'Romaine Lettuce',
      division: 'SALADOVA_FRESH',
      category: 'PRODUCE',
      unitOfMeasure: 'g',
      currentStock: 1000,
      reservedStock: 0,
      availableStock: 1000,
      unitCost: 0.4,
      isActive: true,
    },
    {
      id: 'inv-dressing',
      sku: 'INV-DRESSING-01',
      name: 'Herb Vinaigrette',
      division: 'SALADOVA_FRESH',
      category: 'OILS_DRESSINGS',
      unitOfMeasure: 'ml',
      currentStock: 500,
      reservedStock: 0,
      availableStock: 500,
      unitCost: 0.5,
      isActive: true,
    },
    {
      id: 'inv-vinegar',
      sku: 'INV-SPICES-VINEGAR',
      name: 'Coconut Vinegar 500ml',
      division: 'SPICES_ROOTS_PANTRY',
      category: 'FINISHED_GOODS',
      unitOfMeasure: 'pcs',
      currentStock: 10,
      reservedStock: 0,
      availableStock: 10,
      unitCost: 180,
      isActive: true,
    },
  ];
  const poStore: any[] = [];
  const poItemStore: any[] = [];
  const movementsStore: any[] = [];

  const mockPrisma: any = {
    supplier: {
      findMany: async ({ where }: any) =>
        suppliersStore.filter((s) => {
          if (where?.isActive !== undefined && s.isActive !== where.isActive) return false;
          if (where?.divisions?.has && !s.divisions.includes(where.divisions.has)) return false;
          if (where?.OR) {
            const q = where.OR[0]?.name?.contains?.toLowerCase() ?? '';
            const hit =
              s.name.toLowerCase().includes(q) ||
              s.code.toLowerCase().includes(q) ||
              (s.contactPerson ?? '').toLowerCase().includes(q);
            if (!hit) return false;
          }
          return true;
        }),
      findUnique: async ({ where }: any) => {
        const sup =
          suppliersStore.find((s) => s.id === where.id || s.code === where.code) ?? null;
        if (!sup) return null;
        return {
          ...sup,
          _count: {
            inventoryItems: 0,
            purchaseOrders: poStore.filter((p) => p.supplierId === sup.id).length,
          },
          purchaseOrders: poStore
            .filter((p) => p.supplierId === sup.id)
            .map((p) => ({
              ...p,
              items: poItemStore
                .filter((i) => i.purchaseOrderId === p.id)
                .map((i) => ({
                  ...i,
                  inventoryItem: invStore.find((inv) => inv.id === i.inventoryItemId),
                })),
            })),
        };
      },
      create: async ({ data }: any) => {
        const sup = { id: `sup-${suppliersStore.length + 1}`, ...data };
        suppliersStore.push(sup);
        return sup;
      },
      update: async ({ where, data }: any) => {
        const sup = suppliersStore.find((s) => s.id === where.id);
        Object.assign(sup, data);
        return sup;
      },
    },
    inventoryItem: {
      findMany: async ({ where }: any) =>
        invStore.filter((i) => (where?.id?.in ? where.id.in.includes(i.id) : true)),
      update: async ({ where, data }: any) => {
        const it = invStore.find((i) => i.id === where.id);
        Object.assign(it, data);
        return it;
      },
    },
    purchaseOrder: {
      findMany: async ({ where }: any) =>
        poStore
          .filter((p) => {
            if (where?.status && p.status !== where.status) return false;
            if (where?.division !== undefined && p.division !== where.division) return false;
            if (where?.supplierId && p.supplierId !== where.supplierId) return false;
            return true;
          })
          .map((p) => ({
            ...p,
            supplier: suppliersStore.find((s) => s.id === p.supplierId),
            items: poItemStore
              .filter((i) => i.purchaseOrderId === p.id)
              .map((i) => ({
                ...i,
                inventoryItem: invStore.find((inv) => inv.id === i.inventoryItemId),
              })),
          })),
      findUnique: async ({ where }: any) => {
        const p = poStore.find((x) => x.id === where.id);
        if (!p) return null;
        return {
          ...p,
          supplier: suppliersStore.find((s) => s.id === p.supplierId),
          items: poItemStore
            .filter((i) => i.purchaseOrderId === p.id)
            .map((i) => ({
              ...i,
              inventoryItem: invStore.find((inv) => inv.id === i.inventoryItemId),
            })),
        };
      },
      create: async ({ data }: any) => {
        const poId = `po-${poStore.length + 1}`;
        const { items, ...rest } = data;
        const po = { id: poId, createdAt: new Date(), ...rest };
        poStore.push(po);
        for (const it of items.create) {
          poItemStore.push({
            id: `poi-${poItemStore.length + 1}`,
            purchaseOrderId: poId,
            ...it,
          });
        }
        return mockPrisma.purchaseOrder.findUnique({ where: { id: poId } });
      },
      update: async ({ where, data }: any) => {
        const p = poStore.find((x) => x.id === where.id);
        const { items, ...rest } = data;
        Object.assign(p, rest);
        if (items?.create) {
          for (const it of items.create) {
            poItemStore.push({
              id: `poi-${poItemStore.length + 1}`,
              purchaseOrderId: p.id,
              ...it,
            });
          }
        }
        return mockPrisma.purchaseOrder.findUnique({ where: { id: p.id } });
      },
    },
    purchaseOrderItem: {
      findMany: async ({ where }: any) =>
        poItemStore.filter((i) => i.purchaseOrderId === where.purchaseOrderId),
      findUnique: async ({ where }: any) => {
        const it = poItemStore.find((i) => i.id === where.id);
        if (!it) return null;
        return {
          ...it,
          inventoryItem: invStore.find((inv) => inv.id === it.inventoryItemId),
        };
      },
      update: async ({ where, data }: any) => {
        const it = poItemStore.find((i) => i.id === where.id);
        Object.assign(it, data);
        return it;
      },
      deleteMany: async ({ where }: any) => {
        for (let i = poItemStore.length - 1; i >= 0; i--) {
          if (poItemStore[i].purchaseOrderId === where.purchaseOrderId) {
            poItemStore.splice(i, 1);
          }
        }
      },
    },
    inventoryMovement: {
      create: async ({ data }: any) => {
        movementsStore.push(data);
        return data;
      },
    },
    auditLog: {
      create: async ({ data }: any) => data,
    },
    $transaction: async (fn: any) => fn(mockPrisma),
  };

  const service = new OperationsService(mockPrisma, {} as any);

  await test('Supplier creation, editing, search, and division filtering', async () => {
    const freshSup = await service.createSupplier(
      {
        code: 'SUP_FRESH_01',
        name: 'Green Valley Farms',
        contactPerson: 'Asha',
        phone: '9999900001',
        divisions: [BusinessDivisionDto.SALADOVA_FRESH],
      },
      'admin-1',
    );
    await service.createSupplier(
      {
        code: 'SUP_PANTRY_01',
        name: 'Kerala Spice House',
        divisions: [BusinessDivisionDto.SPICES_ROOTS_PANTRY],
        isActive: true,
      },
      'admin-1',
    );

    await service.updateSupplier(freshSup.id, { paymentTerms: 'Net 15' }, 'admin-1');
    const searched = await service.getSuppliers({
      search: 'Green Valley',
      division: 'SALADOVA_FRESH',
    });
    assert.equal(searched.length, 1);
    assert.equal(searched[0].paymentTerms, 'Net 15');
  });

  let createdPoId = '';

  await test('Multi-item PO creation, division separation enforcement, and editing before approval', async () => {
    const freshSupId = suppliersStore[0].id;

    // Reject mixing Pantry item into SALADOVA_FRESH PO
    await assert.rejects(
      () =>
        service.createPurchaseOrder(
          {
            supplierId: freshSupId,
            division: BusinessDivisionDto.SALADOVA_FRESH,
            items: [
              {
                inventoryItemId: 'inv-vinegar',
                orderedQuantity: 5,
                unitOfMeasure: 'pcs',
                unitCost: 150,
              },
            ],
          },
          'admin-1',
        ),
      BadRequestException,
    );

    // Create valid multi-item SALADOVA_FRESH PO (2 kg Romaine + 1 L Dressing)
    const po = await service.createPurchaseOrder(
      {
        supplierId: freshSupId,
        division: BusinessDivisionDto.SALADOVA_FRESH,
        taxAmount: 50,
        items: [
          {
            inventoryItemId: 'inv-romaine',
            orderedQuantity: 2,
            unitOfMeasure: 'kg',
            unitCost: 400, // ₹400/kg = ₹0.40/g -> line total 800
          },
          {
            inventoryItemId: 'inv-dressing',
            orderedQuantity: 1,
            unitOfMeasure: 'L',
            unitCost: 500, // ₹500/L = ₹0.50/ml -> line total 500
          },
        ],
      },
      'admin-1',
    );
    createdPoId = po.id;
    assert.equal(po.division, 'SALADOVA_FRESH');
    assert.equal(po.subtotal, 1300);
    assert.equal(po.totalAmount, 1350);
    assert.equal(po.items.length, 2);

    // Edit PO before approval (change Romaine to 3 kg -> subtotal 1700, total 1750)
    const updated = await service.updatePurchaseOrder(
      createdPoId,
      {
        items: [
          {
            inventoryItemId: 'inv-romaine',
            orderedQuantity: 3,
            unitOfMeasure: 'kg',
            unitCost: 400,
          },
          {
            inventoryItemId: 'inv-dressing',
            orderedQuantity: 1,
            unitOfMeasure: 'L',
            unitCost: 500,
          },
        ],
      },
      'admin-1',
    );
    assert.equal(updated.subtotal, 1700);
    assert.equal(updated.totalAmount, 1750);
  });

  await test('PO approval, ordering, partial & full receiving with unit conversion, traceability & duplicate prevention', async () => {
    await service.approvePurchaseOrder(createdPoId, 'admin-1');
    await service.markPoOrdered(createdPoId, 'admin-1');

    // Editing after approval is blocked
    await assert.rejects(
      () => service.updatePurchaseOrder(createdPoId, { notes: 'Late edit' }, 'admin-1'),
      BadRequestException,
    );

    const po = await service.getPurchaseOrderById(createdPoId);
    const romaineLine = po.items.find((i: any) => i.inventoryItemId === 'inv-romaine');
    const dressingLine = po.items.find((i: any) => i.inventoryItemId === 'inv-dressing');

    // Partial receive: 1 kg of Romaine (converts to +1000 g)
    const partialPo = await service.receivePurchaseOrderStock(
      createdPoId,
      {
        receivedDate: '2026-12-08',
        receivedItems: [
          {
            purchaseOrderItemId: romaineLine.id,
            receivedQuantity: 1,
            batchNumber: 'BATCH-R1',
          },
        ],
      },
      'admin-1',
    );
    assert.equal(partialPo.status, 'PARTIALLY_RECEIVED');
    assert.equal(invStore.find((i) => i.id === 'inv-romaine').currentStock, 2000);
    assert.equal(invStore.find((i) => i.id === 'inv-romaine').availableStock, 2000);

    // Over-receiving rejected (only 2 kg remaining on Romaine)
    await assert.rejects(
      () =>
        service.receivePurchaseOrderStock(
          createdPoId,
          {
            receivedItems: [
              { purchaseOrderItemId: romaineLine.id, receivedQuantity: 2.5 },
            ],
          },
          'admin-1',
        ),
      BadRequestException,
    );

    // Complete receiving: remaining 2 kg Romaine (+2000 g) + 1 L Dressing (+1000 ml)
    const completePo = await service.receivePurchaseOrderStock(
      createdPoId,
      {
        receivedItems: [
          { purchaseOrderItemId: romaineLine.id, receivedQuantity: 2, batchNumber: 'BATCH-R2' },
          { purchaseOrderItemId: dressingLine.id, receivedQuantity: 1, batchNumber: 'BATCH-D1' },
        ],
      },
      'admin-1',
    );
    assert.equal(completePo.status, 'RECEIVED');
    assert.equal(invStore.find((i) => i.id === 'inv-romaine').currentStock, 4000);
    assert.equal(invStore.find((i) => i.id === 'inv-dressing').currentStock, 1500);
    assert.equal(movementsStore.length, 3);
    assert.ok(movementsStore[0].reason.includes('Green Valley Farms'));

    // Duplicate receiving after RECEIVED rejected
    await assert.rejects(
      () =>
        service.receivePurchaseOrderStock(
          createdPoId,
          { receivedItems: [{ purchaseOrderItemId: romaineLine.id, receivedQuantity: 1 }] },
          'admin-1',
        ),
      BadRequestException,
    );

    // Supplier purchase history includes this PO
    const supDetails = await service.getSupplierById(suppliersStore[0].id);
    assert.equal(supDetails.purchaseOrders.length, 1);
    assert.equal(supDetails.purchaseOrders[0].status, 'RECEIVED');
  });

  console.log(`\nAll ${passed} Phase 2 tests passed!`);
}

runTests().catch((err) => {
  console.error('Phase 2 test failed:', err);
  process.exit(1);
});
