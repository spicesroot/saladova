import * as assert from 'node:assert/strict';
import { PrismaClient } from '@prisma/client';
import { DeliveryService } from '../delivery/delivery.service';
import { InventoryService } from '../inventory/inventory.service';
import { OrdersService } from './orders.service';
import { AdminService } from '../admin/admin.service';

async function main() {
  const dbUrl = process.env.DATABASE_URL || '';
  if (!dbUrl.includes('localhost:5439/ecommerce_test')) {
    throw new Error(
      `SAFETY ABORT: postgres-integration.spec.ts must ONLY run against localhost:5439/ecommerce_test (got ${dbUrl})`,
    );
  }

  const prisma = new PrismaClient({
    datasources: { db: { url: dbUrl } },
  });
  await prisma.$connect();

  const prisma2 = new PrismaClient({
    datasources: { db: { url: dbUrl } },
  });
  await prisma2.$connect();

  const inventoryService1 = new InventoryService(prisma as any);
  const inventoryService2 = new InventoryService(prisma2 as any);
  const deliveryService1 = new DeliveryService(prisma as any);
  const deliveryService2 = new DeliveryService(prisma2 as any);
  const ordersService1 = new OrdersService(
    prisma as any,
    deliveryService1,
    inventoryService1,
  );
  const ordersService2 = new OrdersService(
    prisma2 as any,
    deliveryService2,
    inventoryService2,
  );
  const adminService = new AdminService(
    prisma as any,
    inventoryService1,
    {} as any,
    {} as any,
    deliveryService1,
    {} as any,
  );

  console.log('Running Real PostgreSQL Integration Tests (localhost:5439/ecommerce_test)...');

  try {
    // Clean slate
    await prisma.auditLog.deleteMany();
    await prisma.adminUser.deleteMany();
    await prisma.adminRole.deleteMany();
    await prisma.orderItem.deleteMany();
    await prisma.order.deleteMany();
    await prisma.inventoryMovement.deleteMany();
    await prisma.productRecipeIngredient.deleteMany();
    await prisma.productRecipe.deleteMany();
    await prisma.product.deleteMany();
    await prisma.category.deleteMany();
    await prisma.inventoryItem.deleteMany();
    await prisma.coupon.deleteMany();
    await prisma.shippingZone.deleteMany();
    await prisma.customerAddress.deleteMany();
    await prisma.customer.deleteMany();

    // Seed base entities
    await prisma.adminUser.create({
      data: {
        id: '00000000-0000-4000-8000-000000000001',
        email: 'admin-test@example.com',
        passwordHash: 'test-hash',
        fullName: 'Test Admin',
        role: { create: { name: 'OWNER_ADMIN', permissions: {} } },
      },
    });
    const cust1 = await prisma.customer.create({
      data: { phone: '+919900000001', fullName: 'Test Customer 1' },
    });
    const cust2 = await prisma.customer.create({
      data: { phone: '+919900000002', fullName: 'Test Customer 2' },
    });
    const addr1 = await prisma.customerAddress.create({
      data: {
        customerId: cust1.id,
        label: 'Home',
        flatHouse: '101 Test St',
        streetLandmark: 'Indiranagar, Bengaluru',
        postalCode: '560038',
        contactPhone: '+919900000001',
        latitude: 12.9716,
        longitude: 77.5946,
      },
    });
    const addr2 = await prisma.customerAddress.create({
      data: {
        customerId: cust2.id,
        label: 'Home',
        flatHouse: '202 Test St',
        streetLandmark: 'Indiranagar, Bengaluru',
        postalCode: '560038',
        contactPhone: '+919900000002',
        latitude: 12.9716,
        longitude: 77.5946,
      },
    });

    const cat = await prisma.category.create({
      data: { code: 'VINEGAR', name: 'Natural Vinegar', isActive: true },
    });

    const invItem = await prisma.inventoryItem.create({
      data: {
        sku: 'INV-TEST-001',
        name: 'Test Vinegar Bottle Stock',
        category: 'PANTRY',
        division: 'SPICES_ROOTS_PANTRY',
        unitOfMeasure: 'pcs',
        currentStock: 1,
        reservedStock: 0,
        availableStock: 1,
        reorderLevel: 1,
      },
    });

    const prod = await prisma.product.create({
      data: {
        sku: 'SKU-TEST-001',
        name: 'Test Natural Vinegar',
        categoryId: cat.id,
        productType: 'SPICES_ROOTS_PRODUCT',
        basePrice: 350,
        unitOfMeasure: 'pcs',
        isActive: true,
        recipes: {
          create: {
            version: 1,
            isActive: true,
            ingredients: {
              create: {
                inventoryItemId: invItem.id,
                quantityPerPortion: 1,
                unitOfMeasure: 'pcs',
              },
            },
          },
        },
      },
    });

    await prisma.shippingZone.createMany({
      data: [
        {
          code: 'KA_STD',
          name: 'Karnataka Standard',
          pincodePrefixes: ['560'],
          states: ['Karnataka'],
          shippingFee: 50,
          freeShippingThreshold: 500,
          estimatedDaysMin: 2,
          estimatedDaysMax: 3,
          isDefault: false,
          isActive: true,
        },
        {
          code: 'PAN_INDIA',
          name: 'Pan India Standard',
          pincodePrefixes: [],
          states: [],
          shippingFee: 90,
          freeShippingThreshold: 999,
          estimatedDaysMin: 4,
          estimatedDaysMax: 6,
          isDefault: true,
          isActive: true,
        },
      ],
    });

    // ------------------------------------------------------------------
    // A. Inventory Concurrency (Two concurrent connections, last 1 item)
    // ------------------------------------------------------------------
    {
      const [r1, r2] = await Promise.allSettled([
        ordersService1.createOrder(cust1.id, {
          customerName: 'Test Customer 1',
          customerPhone: '+919900000001',
          customerAddress: '101 Test St',
          addressId: addr1.id,
          pincode: '560038',
          paymentMethod: 'COD',
          items: [{ productId: prod.id, name: prod.name, quantity: 1 }],
        } as any),
        ordersService2.createOrder(cust2.id, {
          customerName: 'Test Customer 2',
          customerPhone: '+919900000002',
          customerAddress: '202 Test St',
          addressId: addr2.id,
          pincode: '560038',
          paymentMethod: 'PAYMENT_PENDING',
          items: [{ productId: prod.id, name: prod.name, quantity: 1 }],
        } as any),
      ]);

      const fulfilled = [r1, r2].filter((r) => r.status === 'fulfilled');
      const rejected = [r1, r2].filter((r) => r.status === 'rejected');
      assert.equal(fulfilled.length, 1, 'Exactly one concurrent checkout must succeed');
      assert.equal(rejected.length, 1, 'Second concurrent checkout must fail');

      const invAfter = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      assert.equal(Number(invAfter.reservedStock), 1);
      assert.equal(Number(invAfter.availableStock), 0);
      assert.ok(Number(invAfter.availableStock) >= 0, 'Inventory must never go negative');
      console.log('  ✓ A. Inventory concurrency (FOR UPDATE lock): 1 succeeded, 1 rejected, 0 negative stock');
    }

    // ------------------------------------------------------------------
    // B. Coupon Concurrency (Multiple concurrent checkouts, usageLimit = 1)
    // ------------------------------------------------------------------
    {
      await prisma.inventoryItem.update({
        where: { id: invItem.id },
        data: { currentStock: 10, reservedStock: 0, availableStock: 10 },
      });

      const coupon = await prisma.coupon.create({
        data: {
          code: 'CONCURRENT1',
          description: 'Single-use test coupon',
          discountType: 'FIXED',
          discountValue: 50,
          minOrderAmount: 100,
          usageLimit: 1,
          usedCount: 0,
          isActive: true,
        },
      });

      const results = await Promise.allSettled([
        ordersService1.createOrder(cust1.id, {
          customerName: 'Test Customer 1',
          customerPhone: '+919900000001',
          customerAddress: '101 Test St',
          addressId: addr1.id,
          pincode: '560038',
          paymentMethod: 'COD',
          couponCode: 'CONCURRENT1',
          items: [{ productId: prod.id, name: prod.name, quantity: 1 }],
        } as any),
        ordersService2.createOrder(cust2.id, {
          customerName: 'Test Customer 2',
          customerPhone: '+919900000002',
          customerAddress: '202 Test St',
          addressId: addr2.id,
          pincode: '560038',
          paymentMethod: 'COD',
          couponCode: 'CONCURRENT1',
          items: [{ productId: prod.id, name: prod.name, quantity: 1 }],
        } as any),
      ]);

      const ok = results.filter((r) => r.status === 'fulfilled');
      const fail = results.filter((r) => r.status === 'rejected');
      assert.equal(ok.length, 1, 'Exactly one checkout may consume usageLimit=1 coupon');
      assert.equal(fail.length, 1, 'Second concurrent checkout must fail coupon limit');

      const couponAfter = await prisma.coupon.findUniqueOrThrow({
        where: { id: coupon.id },
      });
      assert.equal(couponAfter.usedCount, 1, 'usedCount must never exceed usageLimit');
      console.log('  ✓ B. Coupon concurrency: usageLimit=1 strictly enforced across concurrent connections');
    }

    // ------------------------------------------------------------------
    // C. Transaction Rollback after Inventory Reservation
    // ------------------------------------------------------------------
    {
      const beforeInv = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      const beforeOrderCount = await prisma.order.count();

      await assert.rejects(
        () =>
          prisma.$transaction(async (tx) => {
            const ord = await tx.order.create({
              data: {
                orderNumber: 'ORD-ROLLBACK-1',
                customerId: cust1.id,
                deliveryAddressId: addr1.id,
                subtotalAmount: 350,
                deliveryFee: 50,
                totalAmount: 400,
                status: 'RECEIVED',
                shipmentStatus: 'PENDING_DISPATCH',
                paymentMethod: 'COD',
                paymentStatus: 'PENDING',
                items: {
                  create: {
                    productId: prod.id,
                    itemNameSnapshot: prod.name,
                    quantity: 2,
                    unitSnapshot: 'pcs',
                    unitPriceSnapshot: 350,
                    totalPriceSnapshot: 700,
                  },
                },
              },
            });
            await inventoryService1.reserveOrderInventory(ord.id, undefined, tx);
            throw new Error('SIMULATED_POST_RESERVATION_FAILURE');
          }),
        /SIMULATED_POST_RESERVATION_FAILURE/,
      );

      const afterInv = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      const afterOrderCount = await prisma.order.count();
      assert.equal(afterOrderCount, beforeOrderCount, 'Order creation must roll back');
      assert.equal(Number(afterInv.reservedStock), Number(beforeInv.reservedStock));
      assert.equal(Number(afterInv.availableStock), Number(beforeInv.availableStock));
      console.log('  ✓ C. Transaction rollback: simulated failure rolled back order & inventory reservation');
    }

    // ------------------------------------------------------------------
    // D. Order Cancellation (Release Inventory Exactly Once)
    // ------------------------------------------------------------------
    {
      const beforeInv = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      const created = await ordersService1.createOrder(cust1.id, {
        customerName: 'Test Customer 1',
        customerPhone: '+919900000001',
        customerAddress: '101 Test St',
        addressId: addr1.id,
        pincode: '560038',
        paymentMethod: 'PAYMENT_PENDING',
        items: [{ productId: prod.id, name: prod.name, quantity: 2 }],
      } as any);

      const midInv = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      assert.equal(Number(midInv.reservedStock), Number(beforeInv.reservedStock) + 2);

      const cancelled = await ordersService1.cancelCustomerOrder(
        created.order.id,
        cust1.id,
        'Changed mind before dispatch',
      );
      assert.equal(cancelled.status, 'CANCELLED');

      const afterCancelInv = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      assert.equal(Number(afterCancelInv.reservedStock), Number(beforeInv.reservedStock));
      assert.equal(Number(afterCancelInv.availableStock), Number(beforeInv.availableStock));

      // Second cancel must reject without double-releasing
      await assert.rejects(
        () => ordersService1.cancelCustomerOrder(created.order.id, cust1.id, 'Duplicate'),
        /already cancelled/,
      );
      console.log('  ✓ D. Order cancellation: pre-dispatch cancel released stock once & blocked duplicate cancel');
    }

    // ------------------------------------------------------------------
    // E. Returns (Approve + Restock vs Reject without Restock)
    // ------------------------------------------------------------------
    {
      const orderToReject = await ordersService1.createOrder(cust1.id, {
        customerName: 'Test Customer 1',
        customerPhone: '+919900000001',
        customerAddress: '101 Test St',
        addressId: addr1.id,
        pincode: '560038',
        paymentMethod: 'COD',
        items: [{ productId: prod.id, name: prod.name, quantity: 1 }],
      } as any);
      await prisma.order.update({
        where: { id: orderToReject.order.id },
        data: { status: 'DELIVERED', shipmentStatus: 'DELIVERED' },
      });
      await inventoryService1.consumeOrderInventory(orderToReject.order.id);
      await ordersService1.requestCustomerReturn(
        orderToReject.order.id,
        cust1.id,
        'Opened bottle',
      );

      const stockBeforeReject = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      await adminService.resolveOrderReturn(
        orderToReject.order.id,
        { returnStatus: 'REJECTED', restockItems: false },
        '00000000-0000-4000-8000-000000000001',
      );
      const stockAfterReject = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      assert.equal(Number(stockAfterReject.currentStock), Number(stockBeforeReject.currentStock));

      // Now test approved + restocked return
      const orderToRestock = await ordersService1.createOrder(cust1.id, {
        customerName: 'Test Customer 1',
        customerPhone: '+919900000001',
        customerAddress: '101 Test St',
        addressId: addr1.id,
        pincode: '560038',
        paymentMethod: 'COD',
        items: [{ productId: prod.id, name: prod.name, quantity: 1 }],
      } as any);
      await prisma.order.update({
        where: { id: orderToRestock.order.id },
        data: { status: 'DELIVERED', shipmentStatus: 'DELIVERED' },
      });
      await inventoryService1.consumeOrderInventory(orderToRestock.order.id);
      await ordersService1.requestCustomerReturn(
        orderToRestock.order.id,
        cust1.id,
        'Unopened sealed bottle return',
      );

      const stockBeforeRestock = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      const resolved = await adminService.resolveOrderReturn(
        orderToRestock.order.id,
        { returnStatus: 'RECEIVED_RESTOCKED', restockItems: true },
        '00000000-0000-4000-8000-000000000001',
      );
      assert.equal(resolved.data.returnStatus, 'RECEIVED_RESTOCKED');
      const stockAfterRestock = await prisma.inventoryItem.findUniqueOrThrow({
        where: { id: invItem.id },
      });
      assert.equal(
        Number(stockAfterRestock.currentStock),
        Number(stockBeforeRestock.currentStock) + 1,
      );
      assert.equal(
        Number(stockAfterRestock.availableStock),
        Number(stockBeforeRestock.availableStock) + 1,
      );
      console.log('  ✓ E. Returns: rejected return skipped restock; RECEIVED_RESTOCKED incremented stock');
    }

    // ------------------------------------------------------------------
    // F. Shipping Zones, Fees, Free-Shipping Threshold & Unserviceable Pincode
    // ------------------------------------------------------------------
    {
      const qKaPaid = await deliveryService1.calculateShippingQuote({
        pincode: '560038',
        subtotal: 300,
      });
      assert.equal(qKaPaid.zoneCode, 'KA_STD');
      assert.equal(qKaPaid.shippingFee, 50);

      const qKaFree = await deliveryService1.calculateShippingQuote({
        pincode: '560038',
        subtotal: 550,
      });
      assert.equal(qKaFree.zoneCode, 'KA_STD');
      assert.equal(qKaFree.shippingFee, 0);
      assert.equal(qKaFree.isFreeShipping, true);

      const qPan = await deliveryService1.calculateShippingQuote({
        pincode: '400001',
        subtotal: 550,
      });
      assert.equal(qPan.zoneCode, 'PAN_INDIA');
      assert.equal(qPan.shippingFee, 90);

      // Deactivate default zone temporarily to verify invalid/unserviceable pincode handling
      await prisma.shippingZone.updateMany({
        where: { code: 'PAN_INDIA' },
        data: { isActive: false },
      });
      const qUnserviceable = await deliveryService1.calculateShippingQuote({
        pincode: '000000',
        subtotal: 300,
      });
      assert.equal(qUnserviceable.serviceable, false);
      console.log('  ✓ F. Shipping: pincode prefix, default fallback, free threshold, and unserviceable pincode verified');
    }

    console.log('\nALL 6 REAL POSTGRESQL INTEGRATION TESTS PASSED!');
  } finally {
    await prisma.$disconnect();
    await prisma2.$disconnect();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
