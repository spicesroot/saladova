import * as assert from 'node:assert/strict';
import { DeliveryService } from '../delivery/delivery.service';
import { OrdersService } from './orders.service';

async function main() {
  console.log('Running E-commerce Shipping, Coupons, Checkout, Cancel & Return Tests...');

  // 1. Shipping quote calculation (Free shipping threshold & pincode prefix match)
  {
    const mockPrisma: any = {
      shippingZone: {
        findMany: async () => [
          {
            id: 'zone-ka',
            name: 'Karnataka Express',
            code: 'KA_STD',
            isActive: true,
            isDefault: false,
            pincodePrefixes: ['560'],
            states: ['Karnataka'],
            shippingFee: 50,
            freeShippingThreshold: 500,
            estimatedDaysMin: 2,
            estimatedDaysMax: 3,
          },
          {
            id: 'zone-pan',
            name: 'Pan India Standard',
            code: 'PAN_INDIA',
            isActive: true,
            isDefault: true,
            pincodePrefixes: [],
            states: [],
            shippingFee: 90,
            freeShippingThreshold: 1000,
            estimatedDaysMin: 4,
            estimatedDaysMax: 6,
          },
        ],
      },
    };
    const deliverySvc = new DeliveryService(mockPrisma);

    const paidQuote = await deliverySvc.calculateShippingQuote({
      pincode: '560038',
      subtotal: 300,
    });
    assert.equal(paidQuote.zoneCode, 'KA_STD');
    assert.equal(paidQuote.shippingFee, 50);
    assert.equal(paidQuote.isFreeShipping, false);

    const freeQuote = await deliverySvc.calculateShippingQuote({
      pincode: '560038',
      subtotal: 600,
    });
    assert.equal(freeQuote.zoneCode, 'KA_STD');
    assert.equal(freeQuote.shippingFee, 0);
    assert.equal(freeQuote.isFreeShipping, true);

    const panQuote = await deliverySvc.calculateShippingQuote({
      pincode: '400001',
      subtotal: 600,
    });
    assert.equal(panQuote.zoneCode, 'PAN_INDIA');
    assert.equal(panQuote.shippingFee, 90);
    console.log('  ✓ ShippingZone quote matches pincode prefix, fallback zone, and free-shipping threshold');
  }

  // 2. Order Cancel (pre-dispatch releases reserved inventory) & Return Request
  {
    let releasedOrderId = '';
    let updatedOrderData: any = null;

    const findOrder = async ({ where }: any) => {
      if (where.id === 'ord-1') {
        return {
          id: 'ord-1',
          customerId: 'cust-1',
          orderNumber: 'ORD-001',
          status: 'CONFIRMED',
          shipmentStatus: 'PENDING_DISPATCH',
          returnStatus: 'NONE',
        };
      }
      if (where.id === 'ord-2') {
        return {
          id: 'ord-2',
          customerId: 'cust-1',
          orderNumber: 'ORD-002',
          status: 'DELIVERED',
          returnStatus: 'NONE',
        };
      }
      return null;
    };

    const mockPrisma: any = {
      order: {
        findFirst: findOrder,
        findUnique: findOrder,
        update: async ({ data }: any) => {
          updatedOrderData = data;
          return { id: 'ord-upd', ...data };
        },
      },
      orderStatusHistory: { create: async () => ({}) },
      $transaction: async (fn: any) => fn(mockPrisma),
    };
    const mockInventory: any = {
      releaseOrderInventory: async (orderId: string) => {
        releasedOrderId = orderId;
      },
    };
    const mockDelivery: any = { calculateShippingQuote: async () => ({}) };
    const mockNotif: any = { dispatchNotification: async () => ({}) };

    const ordersSvc = new OrdersService(
      mockPrisma,
      mockDelivery,
      mockInventory,
      mockNotif,
    );

    const cancelled = await ordersSvc.cancelCustomerOrder(
      'ord-1',
      'cust-1',
      'Ordered by mistake',
    );
    assert.equal(cancelled.status, 'CANCELLED');
    assert.equal(releasedOrderId, 'ord-1');
    assert.equal(updatedOrderData.status, 'CANCELLED');
    assert.equal(updatedOrderData.cancellationReason, 'Ordered by mistake');

    const ret = await ordersSvc.requestCustomerReturn(
      'ord-2',
      'cust-1',
      'Bottle seal damaged',
    );
    assert.equal(ret.returnStatus, 'REQUESTED');
    assert.equal(updatedOrderData.returnStatus, 'REQUESTED');
    assert.equal(updatedOrderData.returnReason, 'Bottle seal damaged');
    console.log('  ✓ Customer pre-dispatch cancellation releases inventory & delivered return request sets REQUESTED');
  }

  // 3. Atomic Coupon Usage Limit & Stock Reservation on COD / PAYMENT_PENDING Checkout
  {
    let usedCount = 0;
    const usageLimit = 1;
    let simulateStockShortage = false;

    const mockPrisma: any = {
      customer: {
        findUnique: async () => ({ id: 'cust-1', phone: '+919876543210', email: null }),
        create: async () => ({ id: 'cust-1', phone: '+919876543210', email: null }),
      },
      customerAddress: {
        findFirst: async () => null,
        create: async () => ({ id: 'addr-1', postalCode: '560038' }),
      },
      product: {
        findFirst: async () => ({
          id: 'prod-1',
          name: 'Natural Apple Cider Vinegar',
          basePrice: 300,
          unitOfMeasure: 'bottle',
          metadataJson: null,
          pricingTiers: [],
        }),
        findMany: async () => [
          {
            id: 'prod-1',
            name: 'Natural Apple Cider Vinegar',
            basePrice: 300,
            unitOfMeasure: 'bottle',
            metadataJson: null,
            pricingTiers: [],
          },
        ],
      },
      coupon: {
        findUnique: async () => ({
          id: 'coup-1',
          code: 'SAVE10',
          description: '10% off',
          discountType: 'PERCENTAGE',
          discountValue: 10,
          minOrderAmount: 100,
          maxDiscountAmount: 100,
          usageLimit,
          usedCount,
          startsAt: null,
          expiresAt: null,
          isActive: true,
        }),
        updateMany: async ({ where }: any) => {
          if (where.usedCount?.lt !== undefined && usedCount >= where.usedCount.lt) {
            return { count: 0 };
          }
          usedCount += 1;
          return { count: 1 };
        },
      },
      order: {
        findUnique: async () => null,
        create: async ({ data }: any) => ({ id: 'ord-new', ...data }),
      },
      $transaction: async (fn: any) => fn(mockPrisma),
    };

    const mockDelivery: any = {
      calculateShippingQuote: async () => ({
        serviceable: true,
        shippingZoneId: 'zone-1',
        zoneCode: 'KA_STD',
        zoneName: 'Karnataka Express',
        shippingFee: 50,
        freeShippingThreshold: 500,
        isFreeShipping: false,
        estimatedDaysMin: 2,
        estimatedDaysMax: 3,
      }),
    };

    const mockInventory: any = {
      reserveOrderInventory: async () => {
        if (simulateStockShortage) {
          throw new Error('Insufficient stock for Natural Apple Cider Vinegar');
        }
        return { success: true };
      },
    };

    const ordersSvc = new OrdersService(
      mockPrisma,
      mockDelivery,
      mockInventory,
    );

    const first = await ordersSvc.createOrder('cust-1', {
      customerName: 'Aarav',
      customerPhone: '9876543210',
      customerAddress: '12 MG Road',
      pincode: '560038',
      paymentMethod: 'PAYMENT_PENDING',
      couponCode: 'SAVE10',
      items: [{ productId: 'prod-1', name: 'Natural Apple Cider Vinegar', quantity: 1 }],
    } as any);
    assert.equal(first.success, true);
    assert.equal(first.order.paymentMethod, 'PAYMENT_PENDING');
    assert.equal(first.order.paymentStatus, 'PENDING');
    assert.equal(Number(first.order.totalAmount), 320); // 300 - 30 + 50
    assert.equal(usedCount, 1);

    // Second checkout when usageLimit is reached must fail cleanly
    await assert.rejects(
      () =>
        ordersSvc.createOrder('cust-1', {
          customerName: 'Aarav',
          customerPhone: '9876543210',
          customerAddress: '12 MG Road',
          pincode: '560038',
          paymentMethod: 'COD',
          couponCode: 'SAVE10',
          items: [{ productId: 'prod-1', name: 'Natural Apple Cider Vinegar', quantity: 1 }],
        } as any),
      /maximum usage limit/,
    );
    assert.equal(usedCount, 1);

    // Insufficient stock aborts checkout
    simulateStockShortage = true;
    await assert.rejects(
      () =>
        ordersSvc.createOrder('cust-1', {
          customerName: 'Aarav',
          customerPhone: '9876543210',
          customerAddress: '12 MG Road',
          pincode: '560038',
          paymentMethod: 'COD',
          items: [{ productId: 'prod-1', name: 'Natural Apple Cider Vinegar', quantity: 1 }],
        } as any),
      /Insufficient stock/,
    );
    console.log('  ✓ PAYMENT_PENDING checkout, atomic coupon usage limit guard, and stock-shortage rejection verified');
  }

  console.log('\nAll E-commerce flow tests passed!');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
