import * as dotenv from 'dotenv';
dotenv.config();

import { PrismaClient } from '@prisma/client';
import * as jwt from 'jsonwebtoken';

const prisma = new PrismaClient();
const BASE_URL = 'http://localhost:3000/api/v1';
const JWT_SECRET = process.env.JWT_ACCESS_SECRET || 'saladova-access-secret-2026';

function assert(condition: boolean, message: string) {
  if (!condition) {
    console.error(`❌ FAIL: ${message}`);
    throw new Error(`Assertion failed: ${message}`);
  } else {
    console.log(`✅ PASS: ${message}`);
  }
}

async function runDay4OperationsTest() {
  console.log('================================================================');
  console.log('SALADOVA DAY 4 BUSINESS OPERATIONS & READINESS E2E TEST SUITE');
  console.log('================================================================\n');

  // Super Admin Auth Token for Admin endpoints
  const adminUser = await prisma.adminUser.findFirst({
    include: { role: true },
  });
  assert(!!adminUser, 'Admin user exists in database');
  console.log(`   Authenticated as: ${adminUser?.fullName} (${adminUser?.role?.name})`);

  const adminToken = jwt.sign(
    {
      sub: adminUser!.id,
      email: adminUser!.email,
      role: adminUser!.role.name,
      permissions: adminUser!.role.permissions,
      type: 'admin_access',
    },
    JWT_SECRET,
    { expiresIn: '2h' }
  );

  const authHeaders = {
    'Content-Type': 'application/json',
    Authorization: `Bearer ${adminToken}`,
  };

  // ------------------------------------------------------------------
  // 1. CUSTOMER MANAGEMENT & POLICY ENFORCEMENT
  // ------------------------------------------------------------------
  console.log('\n--- 1. Customer Management & Policy Enforcement ---');
  let customer = await prisma.customer.findFirst({
    where: { phone: '9876543210' },
  });
  if (!customer) {
    customer = await prisma.customer.create({
      data: {
        phone: '9876543210',
        fullName: 'Aarav Sharma',
        email: 'aarav@saladova.local',
        status: 'ACTIVE',
      },
    });
  } else {
    customer = await prisma.customer.update({
      where: { id: customer.id },
      data: { status: 'ACTIVE' },
    });
  }
  assert(!!customer, 'Target customer found/created: ' + customer.phone);

  // Search customers via Admin API
  const searchRes = await fetch(`${BASE_URL}/admin/customers?search=Aarav`, {
    headers: authHeaders,
  });
  const searchJson = await searchRes.json();
  assert(searchRes.status === 200, 'Admin customer search succeeded');
  assert(searchJson.data && searchJson.data.customers.length >= 1, `Found matching customer(s)`);

  // Update customer status to BLOCKED with audit reason
  const blockRes = await fetch(`${BASE_URL}/admin/customers/${customer.id}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({
      status: 'BLOCKED',
      reason: 'Repeated payment abuse and fraudulent refund claims',
    }),
  });
  const blockJson = await blockRes.json();
  assert(blockRes.status === 200, 'Customer status changed to BLOCKED');
  assert(blockJson.data.status === 'BLOCKED', 'Customer DB status is BLOCKED');

  // Verify Audit Log was recorded
  const auditLogs = await prisma.auditLog.findMany({
    where: { resourceId: customer.id, action: 'UPDATE_CUSTOMER_STATUS' },
    orderBy: { createdAt: 'desc' },
  });
  assert(auditLogs.length >= 1, 'Audit log recorded for customer status change to BLOCKED');

  // Verify Order creation is rejected for BLOCKED customer
  const deliverySlot = await prisma.deliverySlot.findFirst({ where: { isActive: true } });
  const product = await prisma.product.findFirst({ where: { isActive: true } });
  const kitchen = await prisma.kitchen.findFirst({ where: { isActive: true } });

  const blockedOrderRes = await fetch(`${BASE_URL}/orders/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      customerPhone: customer.phone,
      customerName: customer.fullName,
      items: [{ productId: product!.id, quantity: 1 }],
      deliverySlotId: deliverySlot!.id,
      deliveryDate: '2026-11-25',
      customerAddress: '124, Horamavu Main Rd, Horamavu, Bengaluru',
      pincode: '560043',
      latitude: 13.0298,
      longitude: 77.6599,
      paymentMethod: 'UPI',
    }),
  });
  assert(blockedOrderRes.status === 403, 'Order rejected with 403 Forbidden for BLOCKED customer');
  const blockedOrderJson = await blockedOrderRes.json();
  console.log(`   Rejection message: "${blockedOrderJson.message}"`);

  // Verify Subscription creation is rejected for BLOCKED customer
  const blockedSubRes = await fetch(`${BASE_URL}/subscriptions/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      planId: 'PLAN_CALENDAR_7D',
      startDate: '2026-11-28',
      deliverySlotId: deliverySlot!.id,
      mealSelectionModel: 'REPEAT_PATTERN',
      wellnessGoal: 'EVERYDAY_WELLNESS',
      customerName: 'Aarav Sharma',
      customerPhone: '9876543210',
      customerAddress: '124, Horamavu Main Rd, Horamavu, Bengaluru',
      pincode: '560043',
      latitude: 13.0298,
      longitude: 77.6599,
      paymentMethod: 'UPI',
    }),
  });
  assert(blockedSubRes.status === 403, 'Subscription rejected with 403 Forbidden for BLOCKED customer');

  // Restore customer status to ACTIVE
  const restoreRes = await fetch(`${BASE_URL}/admin/customers/${customer.id}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({
      status: 'ACTIVE',
      reason: 'Audit verification complete; account restored',
    }),
  });
  assert(restoreRes.status === 200, 'Customer restored to ACTIVE status');

  // ------------------------------------------------------------------
  // 2. KITCHEN OPERATIONS & BATCH FOOD PREPARATION
  // ------------------------------------------------------------------
  console.log('\n--- 2. Kitchen Operations & Food Preparation ---');
  console.log(`   Kitchen: ${kitchen?.name} (${kitchen?.latitude}° N, ${kitchen?.longitude}° E) | Radius: ${kitchen?.serviceRadiusKm} km`);
  assert(kitchen?.name.includes('Horamavu') === true, 'Kitchen is Horamavu Bengaluru launch hub');
  assert(Number(kitchen?.serviceRadiusKm) === 5, 'Kitchen delivery radius is exactly 5.0 km');

  // Create an active order first so the batch has work to aggregate
  const testOrderRes = await fetch(`${BASE_URL}/orders/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      customerPhone: customer.phone,
      customerName: customer.fullName,
      items: [{ productId: product!.id, quantity: 2 }],
      deliverySlotId: deliverySlot!.id,
      deliveryDate: '2026-11-25',
      customerAddress: '124, Horamavu Main Rd, Horamavu, Bengaluru',
      pincode: '560043',
      latitude: 13.0298,
      longitude: 77.6599,
      paymentMethod: 'UPI',
    }),
  });
  const testOrderJson = await testOrderRes.json();
  assert(testOrderRes.status === 201, 'Created order for batch preparation testing: ' + testOrderJson.order.orderNumber);
  const testOrderId = testOrderJson.order.id;

  // Generate batch
  const batchRes = await fetch(`${BASE_URL}/admin/operations/kitchen/batches/generate`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({
      deliveryDate: '2026-11-25',
      deliverySlotId: deliverySlot!.id,
    }),
  });
  const batchResJson = await batchRes.json();
  assert(batchRes.status === 201, 'Generated kitchen preparation batch: ' + batchResJson.message);
  const batch = batchResJson.batch;
  const batchId = batch.id;

  // Verify batch details and ingredient aggregations
  assert(batch.totalPortions >= 1, `Aggregated total portions: ${batch.totalPortions}`);
  const summary = batch.summaryJson;
  assert(Array.isArray(summary.productBreakdown), 'Batch includes product portion items');
  console.log(`   Product breakdown items in batch: ${summary.productBreakdown.length}`);
  console.log(`   Ingredients required: ${summary.ingredientRequirements.length}`);
  for (const ing of summary.ingredientRequirements.slice(0, 3)) {
    console.log(`     - ${ing.name}: ${ing.requiredQty} ${ing.unit}`);
  }

  // Batch status transitions: PLANNED -> IN_PREPARATION -> COMPLETED
  const updateBatch1 = await fetch(`${BASE_URL}/admin/operations/kitchen/batches/${batchId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'IN_PREPARATION', notes: 'Vegetable washing and dicing started' }),
  });
  assert(updateBatch1.status === 200, 'Batch status transitioned to IN_PREPARATION');

  const updateBatch2 = await fetch(`${BASE_URL}/admin/operations/kitchen/batches/${batchId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'COMPLETED', notes: 'Portioning finished, bowls chill-packed' }),
  });
  assert(updateBatch2.status === 200, 'Batch status transitioned to COMPLETED');

  // Fetch kitchen prep sheet
  const prepSheetRes = await fetch(`${BASE_URL}/admin/operations/kitchen/prep-sheet?date=2026-11-25`, {
    headers: authHeaders,
  });
  const prepSheetJson = await prepSheetRes.json();
  const prepSheet = prepSheetJson.data;
  assert(prepSheetRes.status === 200, 'Fetched batch prep sheet for date: ' + prepSheet.date);
  assert(prepSheet.batchesCount >= 1, `Found ${prepSheet.batchesCount} batch(es) for date`);

  // ------------------------------------------------------------------
  // 3. INVENTORY MANAGEMENT & AUTOMATIC CONSUMPTION
  // ------------------------------------------------------------------
  console.log('\n--- 3. Inventory Management & Automatic Consumption ---');
  // List inventory items
  const invListRes = await fetch(`${BASE_URL}/admin/inventory/items`, {
    headers: authHeaders,
  });
  const invListJson = await invListRes.json();
  assert(invListRes.status === 200, 'Fetched inventory items list');
  const items = invListJson.data;
  assert(items.length >= 8, `Found ${items.length} inventory items`);

  const lettuce = items.find((i: any) => i.sku === 'INV-GREENS-ROMAINE');
  assert(!!lettuce, 'Found target inventory item INV-GREENS-ROMAINE');
  const initialLettuceQty = Number(lettuce.currentStock);
  const initialReservedQty = Number(lettuce.reservedStock);
  console.log(`   INV-GREENS-ROMAINE initial: ${initialLettuceQty} ${lettuce.unitOfMeasure} (Reserved: ${initialReservedQty})`);

  // Stock Adjustment (+5000g)
  const adjustRes = await fetch(`${BASE_URL}/admin/inventory/adjust`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({
      inventoryItemId: lettuce.id,
      movementType: 'STOCK_ADJUSTMENT',
      quantityDelta: 5000,
      reason: 'Physical cycle count adjustment',
    }),
  });
  const adjustJson = await adjustRes.json();
  const adjustedItem = adjustJson.item || adjustJson.data;
  assert(adjustRes.status === 201, 'Manual stock adjustment (+5000) recorded');
  assert(Number(adjustedItem.currentStock) === initialLettuceQty + 5000, 'Lettuce currentStock updated accurately');

  // Test Negative Stock Prevention
  const negativeAdjustRes = await fetch(`${BASE_URL}/admin/inventory/adjust`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({
      inventoryItemId: lettuce.id,
      movementType: 'STOCK_ADJUSTMENT',
      quantityDelta: -9999999, // Exceeds stock
      reason: 'Attempt invalid negative stock deduction',
    }),
  });
  assert(negativeAdjustRes.status === 400, 'Negative stock deduction rejected with 400 Bad Request');
  console.log('   Negative stock prevention verified: cannot adjust below zero');

  // Verify Automatic Inventory Reservation on Order Confirmation
  const preConfirmItem = await prisma.inventoryItem.findUnique({ where: { id: lettuce.id } });
  const preConfirmReserved = Number(preConfirmItem?.reservedStock || 0);

  const confirmRes = await fetch(`${BASE_URL}/admin/orders/${testOrderId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'CONFIRMED' }),
  });
  assert(confirmRes.status === 200, 'Order status updated to CONFIRMED');

  const postConfirmItem = await prisma.inventoryItem.findUnique({ where: { id: lettuce.id } });
  const postConfirmReserved = Number(postConfirmItem?.reservedStock || 0);
  assert(postConfirmReserved > preConfirmReserved, `Automatic inventory reservation verified: reserved ${postConfirmReserved - preConfirmReserved} ${lettuce.unitOfMeasure}`);

  // Transition Order through lifecycle to DELIVERED
  await fetch(`${BASE_URL}/admin/orders/${testOrderId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'PREPARING' }),
  });
  await fetch(`${BASE_URL}/admin/orders/${testOrderId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'READY_FOR_DISPATCH' }),
  });
  await fetch(`${BASE_URL}/admin/orders/${testOrderId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'OUT_FOR_DELIVERY' }),
  });

  const deliverRes = await fetch(`${BASE_URL}/admin/orders/${testOrderId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'DELIVERED' }),
  });
  assert(deliverRes.status === 200, 'Order status updated to DELIVERED');

  // Verify Automatic Inventory Consumption on Order Delivery
  const postDeliverItem = await prisma.inventoryItem.findUnique({ where: { id: lettuce.id } });
  const postDeliverReserved = Number(postDeliverItem?.reservedStock || 0);
  const postDeliverQty = Number(postDeliverItem?.currentStock || 0);

  assert(postDeliverReserved === preConfirmReserved, 'Reserved inventory released upon delivery');
  assert(postDeliverQty < Number(postConfirmItem?.currentStock || 0), 'Physical inventory consumed upon delivery');
  console.log(`   Inventory consumed successfully. New quantity: ${postDeliverQty} ${lettuce.unitOfMeasure}`);

  // ------------------------------------------------------------------
  // 4. SUPPLIERS & PURCHASE ORDERS
  // ------------------------------------------------------------------
  console.log('\n--- 4. Suppliers & Purchase Orders Lifecycle ---');
  const suppliersRes = await fetch(`${BASE_URL}/admin/operations/suppliers`, {
    headers: authHeaders,
  });
  const suppliersJson = await suppliersRes.json();
  const suppliers = suppliersJson.data;
  assert(suppliersRes.status === 200, 'Fetched suppliers list');
  assert(suppliers.length >= 4, `Found ${suppliers.length} active suppliers`);
  const organicSupplier = suppliers[0];

  // Create Purchase Order (PENDING_APPROVAL)
  const poCreateRes = await fetch(`${BASE_URL}/admin/operations/purchase-orders`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({
      supplierId: organicSupplier.id,
      notes: 'Weekly farm fresh procurement batch for Horamavu Hub',
      items: [
        {
          inventoryItemId: lettuce.id,
          orderedQuantity: 20000, // 20 kg
          unitOfMeasure: 'g',
          unitCost: 0.15, // ₹150/kg
        },
      ],
    }),
  });
  const poJson = await poCreateRes.json();
  const po = poJson.data;
  assert(poCreateRes.status === 201, 'Created PO: ' + po.poNumber);
  const poId = po.id;
  const poItemId = po.items[0].id;

  // PO status transition to APPROVED
  const poApproveRes = await fetch(`${BASE_URL}/admin/operations/purchase-orders/${poId}/approve`, {
    method: 'PATCH',
    headers: authHeaders,
  });
  assert(poApproveRes.status === 200, 'PO transitioned to APPROVED');

  // PO status transition to ORDERED
  const poOrderedRes = await fetch(`${BASE_URL}/admin/operations/purchase-orders/${poId}/order`, {
    method: 'PATCH',
    headers: authHeaders,
  });
  assert(poOrderedRes.status === 200, 'PO transitioned to ORDERED');

  // Receive Stock on Purchase Order (10 kg received)
  const prePOItem = await prisma.inventoryItem.findUnique({ where: { id: lettuce.id } });
  const prePOQty = Number(prePOItem?.currentStock || 0);

  const poReceiveRes = await fetch(`${BASE_URL}/admin/operations/purchase-orders/${poId}/receive`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({
      receivedItems: [
        {
          purchaseOrderItemId: poItemId,
          receivedQuantity: 10000,
        },
      ],
      notes: 'Partial shipment received in fresh cold storage container',
    }),
  });
  const poReceiveJson = await poReceiveRes.json();
  const updatedPo = poReceiveJson.data;
  assert(poReceiveRes.status === 201, 'Stock received against PO (10,000g)');
  assert(updatedPo.status === 'PARTIALLY_RECEIVED', 'PO status updated to PARTIALLY_RECEIVED');

  const postPOItem = await prisma.inventoryItem.findUnique({ where: { id: lettuce.id } });
  assert(Number(postPOItem?.currentStock) === prePOQty + 10000, 'Inventory item quantity incremented by received PO quantity');
  console.log(`   PO receiving verified: stock incremented to ${postPOItem?.currentStock} ${lettuce.unitOfMeasure}`);

  // ------------------------------------------------------------------
  // 5. DELIVERY FLEET & DISPATCH ASSIGNMENT
  // ------------------------------------------------------------------
  console.log('\n--- 5. Delivery Fleet & Dispatch Assignment ---');
  const personnelRes = await fetch(`${BASE_URL}/admin/operations/delivery/personnel`, {
    headers: authHeaders,
  });
  const personnelJson = await personnelRes.json();
  const personnel = personnelJson.data;
  assert(personnelRes.status === 200, 'Fetched delivery personnel');
  assert(personnel.length >= 3, `Found ${personnel.length} active delivery agents`);
  const agent = personnel[0];
  console.log(`   Assigned agent: ${agent.name} (${agent.agentId}) | Vehicle: ${agent.vehicleType} (${agent.vehicleNumber})`);

  // Create new order to test delivery assignment
  const fleetOrderRes = await fetch(`${BASE_URL}/orders/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      customerPhone: customer.phone,
      customerName: customer.fullName,
      items: [{ productId: product!.id, quantity: 1 }],
      deliverySlotId: deliverySlot!.id,
      deliveryDate: '2026-11-26',
      customerAddress: 'Horamavu Agara Road, Horamavu, Bengaluru',
      pincode: '560043',
      latitude: 13.0310,
      longitude: 77.6620,
      paymentMethod: 'UPI',
    }),
  });
  const fleetOrderJson = await fleetOrderRes.json();
  const fleetOrderId = fleetOrderJson.order.id;

  // Assign Order to Delivery Personnel
  const assignRes = await fetch(`${BASE_URL}/admin/operations/delivery/assign`, {
    method: 'POST',
    headers: authHeaders,
    body: JSON.stringify({
      orderId: fleetOrderId,
      deliveryPersonnelId: agent.id,
      deliveryNotes: 'Leave with security if customer not available at gate',
    }),
  });
  const assignJson = await assignRes.json();
  const assignment = assignJson.assignment || assignJson.data || assignJson;
  assert(assignRes.status === 201, 'Order assigned to delivery agent: ' + agent.name);
  const assignmentId = assignment.id;

  // Assignment status progression: ASSIGNED -> PICKED_UP -> OUT_FOR_DELIVERY -> DELIVERED
  const step1 = await fetch(`${BASE_URL}/admin/operations/delivery/assignments/${assignmentId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'PICKED_UP' }),
  });
  assert(step1.status === 200, 'Assignment status: PICKED_UP');

  const step2 = await fetch(`${BASE_URL}/admin/operations/delivery/assignments/${assignmentId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'OUT_FOR_DELIVERY' }),
  });
  assert(step2.status === 200, 'Assignment status: OUT_FOR_DELIVERY');

  const step3 = await fetch(`${BASE_URL}/admin/operations/delivery/assignments/${assignmentId}/status`, {
    method: 'PATCH',
    headers: authHeaders,
    body: JSON.stringify({ status: 'DELIVERED' }),
  });
  assert(step3.status === 200, 'Assignment status: DELIVERED');

  // ------------------------------------------------------------------
  // 6. CUSTOMER NOTIFICATIONS & TEMPLATES
  // ------------------------------------------------------------------
  console.log('\n--- 6. Customer Notifications & Templates ---');
  const templatesRes = await fetch(`${BASE_URL}/admin/notifications/templates`, {
    headers: authHeaders,
  });
  const templatesJson = await templatesRes.json();
  const templates = templatesJson.data;
  assert(templatesRes.status === 200, 'Fetched notification templates');
  assert(templates.length >= 11, `Found ${templates.length} active notification templates`);
  console.log(`   Notification templates verified (11 operational triggers configured)`);

  // Verify Notification Logs (automatically triggered by order transitions)
  const logsRes = await fetch(`${BASE_URL}/admin/notifications/logs`, {
    headers: authHeaders,
  });
  const logsJson = await logsRes.json();
  const logs = logsJson.data;
  assert(logsRes.status === 200, 'Notification logs queried successfully');
  console.log(`   Recorded notification logs in DB: ${logs.length}`);

  // ------------------------------------------------------------------
  // 7. REPORTS & ANALYTICS
  // ------------------------------------------------------------------
  console.log('\n--- 7. Reports & Financial Aggregation ---');
  const ranges = ['today', 'yesterday', 'last7d', 'last30d', 'current_month'];
  for (const r of ranges) {
    const rRes = await fetch(`${BASE_URL}/admin/reports/sales?range=${r}`, {
      headers: authHeaders,
    });
    const rJson = await rRes.json();
    assert(rRes.status === 200, `Sales report fetched for range: ${r}`);
    assert(typeof rJson.data.range === 'string' && rJson.data.range.length > 0, `Range label verified: "${rJson.data.range}" for ${r}`);
    assert(typeof rJson.data.summary.totalRevenue === 'number', `Total revenue computed: ₹${rJson.data.summary.totalRevenue}`);
  }

  // Inventory valuation report
  const invRepRes = await fetch(`${BASE_URL}/admin/reports/inventory`, {
    headers: authHeaders,
  });
  const invRepJson = await invRepRes.json();
  assert(invRepRes.status === 200, 'Inventory valuation report fetched');
  assert(invRepJson.data.totalStockValuation >= 0, `Total inventory valuation: ₹${invRepJson.data.totalStockValuation.toFixed(2)}`);

  // Subscriptions report
  const subRepRes = await fetch(`${BASE_URL}/admin/reports/subscriptions?range=last30d`, {
    headers: authHeaders,
  });
  const subRepJson = await subRepRes.json();
  assert(subRepRes.status === 200, 'Subscriptions report fetched');
  assert(typeof subRepJson.data.metrics.totalSubscriptions === 'number', `Total subscriptions tracked: ${subRepJson.data.metrics.totalSubscriptions}`);

  // Customer acquisition report
  const custRepRes = await fetch(`${BASE_URL}/admin/reports/customers?range=last30d`, {
    headers: authHeaders,
  });
  const custRepJson = await custRepRes.json();
  assert(custRepRes.status === 200, 'Customer acquisition report fetched');
  assert(typeof custRepJson.data.totalCustomers === 'number', `Total customers in database: ${custRepJson.data.totalCustomers}`);

  // CSV Export verification
  const csvRes = await fetch(`${BASE_URL}/admin/reports/export?type=sales&range=last30d`, {
    headers: authHeaders,
  });
  assert(csvRes.status === 200, 'CSV export endpoint returned HTTP 200');
  const csvContent = await csvRes.text();
  assert(csvContent.includes('Metric,Value'), 'CSV header formatted properly with Metric,Value');
  assert(csvContent.includes('Reporting Period'), 'CSV contains Reporting Period metadata row');
  console.log('   CSV report export verified successfully');

  // ------------------------------------------------------------------
  // 8. RBAC & PERMISSIONS MATRIX VERIFICATION
  // ------------------------------------------------------------------
  console.log('\n--- 8. RBAC & Permissions Matrix ---');
  const roles = await prisma.adminRole.findMany();
  assert(roles.length >= 8, `Found ${roles.length} admin roles configured in database`);
  console.log('   Configured Admin Roles:');
  for (const r of roles) {
    const perms = Object.keys(r.permissions as any).length;
    console.log(`     - ${r.name.padEnd(24)}: ${perms} permission group(s)`);
  }

  const superAdminRole = roles.find((r) => r.name === 'Super Admin');
  assert(!!superAdminRole, 'Super Admin role verified');
  assert(
    (superAdminRole?.permissions as any).all === true ||
      (superAdminRole?.permissions as any)['*']?.includes('*'),
    'Super Admin has unrestricted wildcard permissions'
  );

  console.log('\n================================================================');
  console.log('🎉 ALL DAY 4 OPERATIONAL E2E VERIFICATION TESTS PASSED!');
  console.log('================================================================\n');
}

runDay4OperationsTest()
  .catch((err) => {
    console.error('Test Suite Failed:', err);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
