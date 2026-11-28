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

async function runAudit() {
  console.log('================================================================');
  console.log('SALADOVA DAY 3 FINAL ACCEPTANCE AUDIT — RUNTIME VERIFICATION');
  console.log('================================================================\n');

  // ------------------------------------------------------------------
  // 1. DELIVERY CUTOFF CONSISTENCY & ASIA/KOLKATA TIMEZONE
  // ------------------------------------------------------------------
  console.log('--- 1. Delivery Cutoff Consistency & Asia/Kolkata Timezone ---');
  const slots = await prisma.deliverySlot.findMany({ where: { isActive: true } });
  assert(slots.length >= 3, `Found ${slots.length} configured active delivery slots in database`);
  for (const s of slots) {
    console.log(`   Slot: ${s.name} | Cutoff: ${s.cutoffHour.toString().padStart(2, '0')}:${s.cutoffMinute.toString().padStart(2, '0')} | SameDay: ${s.cutoffSameDay}`);
  }

  // Create a test subscription
  const testSlot = slots[0];
  const subRes = await fetch(`${BASE_URL}/subscriptions/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      planId: 'PLAN_CALENDAR_7D',
      startDate: '2026-11-28',
      deliverySlotId: testSlot.id,
      mealSelectionModel: 'REPEAT_PATTERN',
      wellnessGoal: 'EVERYDAY_WELLNESS',
      customerName: 'Audit Customer',
      customerPhone: '9876540001',
      customerAddress: '124, Horamavu Main Rd, Horamavu, Bengaluru',
      pincode: '560043',
      latitude: 13.0298,
      longitude: 77.6599,
      paymentMethod: 'UPI',
    }),
  });
  const subJson = await subRes.json();
  if (subRes.status !== 201) {
    console.error('subRes Error:', subRes.status, subJson);
  }
  assert(subRes.status === 201, 'Created test subscription for cutoff validation');
  const subId = subJson.subscription.id;

  // Simulate past cutoff by setting one delivery to a past date
  await prisma.subscriptionDelivery.updateMany({
    where: { subscriptionId: subId, deliveryDate: new Date('2026-11-28') },
    data: { deliveryDate: new Date('2026-11-20') },
  });

  // Attempt to swap meal after cutoff has passed
  const mutateRes = await fetch(`${BASE_URL}/subscriptions/${subId}/deliveries/2026-11-20`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      action: 'SWAP_MEAL',
      newMealSnapshot: { name: 'Late Swapped Salad', calories: 400 },
    }),
  });
  const mutateJson = await mutateRes.json();
  assert(mutateRes.status === 403, `Mutation after cutoff rejected with 403 Forbidden: "${mutateJson.message}"`);

  // Attempt normal order placement with past date
  const orderRes = await fetch(`${BASE_URL}/orders/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      items: [{ productId: 'prod-001', quantity: 1 }],
      deliveryAddressId: subJson.subscription.deliveryAddressId,
      deliverySlotId: testSlot.id,
      deliveryDate: '2026-11-20',
      customerPhone: '9876540001',
    }),
  });
  const orderJson = await orderRes.json();
  assert(orderRes.status === 400, `Normal order placement after cutoff rejected with 400 Bad Request: "${orderJson.message}"`);

  // ------------------------------------------------------------------
  // 2. SUBSCRIPTION DURATION AND PAUSE BEHAVIOUR
  // ------------------------------------------------------------------
  console.log('\n--- 2. Subscription Duration, Pause Policy & Entitlement ---');
  // Check CALENDAR_DAYS model initial duration
  const calSub = await prisma.subscription.findUnique({ where: { id: subId } });
  const startMs = new Date(calSub!.startDate).getTime();
  const endMs = new Date(calSub!.expiryDate).getTime();
  const diffDays = Math.round((endMs - startMs) / (1000 * 60 * 60 * 24));
  assert(diffDays === 7, `CALENDAR_DAYS initial validity is exactly 7 days (diffDays=${diffDays})`);

  // Reject excessive pause (> 14 days)
  const excessivePauseRes = await fetch(`${BASE_URL}/subscriptions/${subId}/pause`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      startDate: '2026-11-29',
      endDate: '2026-12-20',
      reason: 'Too long pause',
    }),
  });
  assert(excessivePauseRes.status === 400, 'Pause > 14 days rejected by backend');

  // Valid 4-day pause
  const pauseRes = await fetch(`${BASE_URL}/subscriptions/${subId}/pause`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      startDate: '2026-11-29',
      endDate: '2026-12-02',
      reason: 'Business trip pause',
    }),
  });
  const pauseJson = await pauseRes.json();
  assert(pauseRes.status === 201, `Pause of 4 days accepted: "${pauseJson.message}"`);

  const pausedSub = await prisma.subscription.findUnique({ where: { id: subId } });
  assert(pausedSub!.status === 'PAUSED', 'Subscription status shifted to PAUSED');
  assert(pausedSub!.pauseCount === 1, 'Pause count incremented to 1');
  const shiftedDays = Math.round((new Date(pausedSub!.expiryDate).getTime() - endMs) / (1000 * 60 * 60 * 24));
  assert(shiftedDays === 4, `Expiry shifted forward by exactly 4 pause days (shiftedDays=${shiftedDays})`);

  // Resume subscription
  const resumeRes = await fetch(`${BASE_URL}/subscriptions/${subId}/resume`, { method: 'POST' });
  assert(resumeRes.status === 201, 'Subscription resumed successfully');
  const resumedSub = await prisma.subscription.findUnique({ where: { id: subId } });
  assert(resumedSub!.status === 'ACTIVE', 'Subscription status restored to ACTIVE');

  // Test DELIVERY_COUNT model (Flexi 20-Meals Quota)
  const flexiRes = await fetch(`${BASE_URL}/subscriptions/create`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      planId: 'PLAN_DELIVERY_20M',
      startDate: '2026-11-28',
      deliverySlotId: testSlot.id,
      mealSelectionModel: 'REPEAT_PATTERN',
      wellnessGoal: 'PROTEIN_FOCUS',
      customerName: 'Flexi User',
      customerPhone: '9876540002',
      customerAddress: '124, Horamavu Main Rd, Bengaluru',
      pincode: '560043',
      latitude: 13.0298,
      longitude: 77.6599,
    }),
  });
  const flexiJson = await flexiRes.json();
  const flexiId = flexiJson.subscription.id;
  const initialScheduledCount = await prisma.subscriptionDelivery.count({
    where: { subscriptionId: flexiId, status: 'SCHEDULED' },
  });
  assert(initialScheduledCount === 20, `DELIVERY_COUNT has exactly 20 initial scheduled meals`);

  // Skip 1 delivery in DELIVERY_COUNT
  const firstDel = await prisma.subscriptionDelivery.findFirst({
    where: { subscriptionId: flexiId },
    orderBy: { deliveryDate: 'asc' },
  });
  const firstDelDateStr = firstDel!.deliveryDate.toISOString().split('T')[0];

  const skipRes = await fetch(`${BASE_URL}/subscriptions/${flexiId}/deliveries/${firstDelDateStr}`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ action: 'SKIP' }),
  });
  assert(skipRes.status === 200, `Skipped delivery for date ${firstDelDateStr}`);

  const skippedInDb = await prisma.subscriptionDelivery.count({
    where: { subscriptionId: flexiId, status: 'SKIPPED' },
  });
  const scheduledInDb = await prisma.subscriptionDelivery.count({
    where: { subscriptionId: flexiId, status: 'SCHEDULED' },
  });
  assert(skippedInDb === 1, 'Delivery marked SKIPPED');
  assert(scheduledInDb === 20, 'Compensatory delivery scheduled so customer still receives all 20 entitled meals');

  // Renewal eligibility check
  const renewEligRes = await fetch(`${BASE_URL}/subscriptions/${flexiId}/renewal-eligibility`);
  const renewEligJson = await renewEligRes.json();
  assert(renewEligJson.data.isEligibleForRenewal === true, 'Customer eligible for renewal');
  assert(renewEligJson.data.remainingDeliveries === 20, 'Remaining deliveries accurately evaluated');

  // ------------------------------------------------------------------
  // 3. REPEAT PATTERN & MEAL SNAPSHOT INTEGRITY
  // ------------------------------------------------------------------
  console.log('\n--- 3. Repeat Pattern & Meal Snapshot Integrity ---');
  const previewRes = await fetch(`${BASE_URL}/subscriptions/preview-schedule`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      planId: 'PLAN_CALENDAR_7D',
      startDate: '2026-11-30',
      mealSelectionModel: 'REPEAT_PATTERN',
      repeatPatternConfig: {
        meals: {
          '1': { name: 'Monday Avocado Crunch', calories: 395 },
          '2': { name: 'Tuesday Paneer Feast', calories: 440 },
          '3': { name: 'Wednesday Tofu Teriyaki', calories: 465 },
        },
      },
    }),
  });
  const previewJson = await previewRes.json();
  const sched = previewJson.data.schedule;
  assert(sched[0].dayName === 'Monday' && sched[0].mealSnapshot.name === 'Monday Avocado Crunch', 'Monday repeat pattern meal correctly applied');
  assert(sched[1].dayName === 'Tuesday' && sched[1].mealSnapshot.name === 'Tuesday Paneer Feast', 'Tuesday repeat pattern meal correctly applied');

  // Historical completed delivery immutability
  const delivToComplete = await prisma.subscriptionDelivery.findFirst({
    where: { subscriptionId: subId },
  });
  await prisma.subscriptionDelivery.update({
    where: { id: delivToComplete!.id },
    data: { status: 'DELIVERED' },
  });
  const delivDateStr = delivToComplete!.deliveryDate.toISOString().split('T')[0];

  const mutateDeliveredRes = await fetch(`${BASE_URL}/subscriptions/${subId}/deliveries/${delivDateStr}`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      action: 'SWAP_MEAL',
      newMealSnapshot: { name: 'Tampered Meal', calories: 999 },
    }),
  });
  const mutateDeliveredJson = await mutateDeliveredRes.json();
  assert(mutateDeliveredRes.status === 400, `Mutation of DELIVERED delivery rejected: "${mutateDeliveredJson.message}"`);

  // ------------------------------------------------------------------
  // 4. ADMIN PAYMENT VERIFICATION SECURITY
  // ------------------------------------------------------------------
  console.log('\n--- 4. Admin Payment Verification Security ---');
  const beforeActSub = await prisma.subscription.findUnique({ where: { id: flexiId } });
  assert(beforeActSub!.status === 'PENDING_PAYMENT' && beforeActSub!.paymentStatus === 'PENDING', 'New subscription is in PENDING_PAYMENT / PENDING');

  // Read-only GET inspection by Admin does NOT activate
  await fetch(`${BASE_URL}/admin/subscriptions/${flexiId}`);
  const afterGetSub = await prisma.subscription.findUnique({ where: { id: flexiId } });
  assert(afterGetSub!.status === 'PENDING_PAYMENT', 'Opening admin detail page does NOT mutate or activate subscription');

  // Admin explicit payment activation
  const activateRes = await fetch(`${BASE_URL}/admin/subscriptions/${flexiId}/activate`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      paymentMethod: 'UPI',
      paymentReference: 'UPI-TXN-20261121-8849',
      adminNotes: 'Verified against Razorpay Merchant Portal at 22:20 IST',
    }),
  });
  const activateJson = await activateRes.json();
  assert(activateRes.status === 200, `Admin successfully activated subscription: "${activateJson.message}"`);

  const activeSubInDb = await prisma.subscription.findUnique({ where: { id: flexiId } });
  assert(activeSubInDb!.status === 'ACTIVE' && activeSubInDb!.paymentStatus === 'PAID', 'Subscription status updated to ACTIVE, paymentStatus to PAID');

  // Audit log verification
  const auditLog = await prisma.auditLog.findFirst({
    where: { resourceId: flexiId },
    orderBy: { createdAt: 'desc' },
  });
  assert(auditLog !== null, 'Immutable AuditLog entry created in database');
  assert(auditLog!.action === 'CONFIRM_SUBSCRIPTION_PAYMENT', 'Audit action recorded as CONFIRM_SUBSCRIPTION_PAYMENT');
  const diffJson = auditLog!.diffJson as any;
  assert(diffJson.paymentReference === 'UPI-TXN-20261121-8849', 'Audit log records exact payment reference');

  // Duplicate activation rejection
  const dupActRes = await fetch(`${BASE_URL}/admin/subscriptions/${flexiId}/activate`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ paymentMethod: 'UPI' }),
  });
  const dupActJson = await dupActRes.json();
  assert(dupActRes.status === 400, `Duplicate activation rejected: "${dupActJson.message}"`);

  // ------------------------------------------------------------------
  // 5. GST AND PRICING CONFIGURATION
  // ------------------------------------------------------------------
  console.log('\n--- 5. GST and Pricing Configuration ---');
  // Check default rate
  const gstRes1 = await fetch(`${BASE_URL}/admin/subscriptions/settings/gst`);
  const gstJson1 = await gstRes1.json();
  assert(gstJson1.gstRatePercent === 5.0, `Default GST rate is 5.0%`);

  // Price calculation at 5.0%
  const priceRes1 = await fetch(`${BASE_URL}/subscriptions/calculate-price`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ planId: 'PLAN_CALENDAR_7D' }),
  });
  const priceJson1 = await priceRes1.json();
  assert(priceJson1.data.gstRate === 5.0, 'Calculation uses active 5.0% GST');
  const expectedGst1 = parseFloat((((priceJson1.data.basePrice - priceJson1.data.totalDiscount) * 0.05)).toFixed(2));
  assert(priceJson1.data.gst === expectedGst1, `GST calculated correctly on taxable value: ₹${priceJson1.data.gst} (expected ₹${expectedGst1})`);

  // Dynamic GST rate change to 12.0%
  await fetch(`${BASE_URL}/admin/subscriptions/settings/gst`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ratePercent: 12.0 }),
  });

  const priceRes2 = await fetch(`${BASE_URL}/subscriptions/calculate-price`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ planId: 'PLAN_CALENDAR_7D' }),
  });
  const priceJson2 = await priceRes2.json();
  assert(priceJson2.data.gstRate === 12.0, 'Calculation dynamically updated to 12.0% GST');
  const expectedGst2 = parseFloat((((priceJson2.data.basePrice - priceJson2.data.totalDiscount) * 0.12)).toFixed(2));
  assert(priceJson2.data.gst === expectedGst2, `GST recalculated correctly on taxable value: ₹${priceJson2.data.gst} (expected ₹${expectedGst2})`);

  // Restore GST to 5.0%
  await fetch(`${BASE_URL}/admin/subscriptions/settings/gst`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ratePercent: 5.0 }),
  });
  console.log('   Restored GST rate back to 5.0%');

  // ------------------------------------------------------------------
  // 6. SECURITY AND CUSTOMER ISOLATION
  // ------------------------------------------------------------------
  console.log('\n--- 6. Security and Customer Isolation ---');
  const custA = await prisma.customer.create({
    data: { phone: '9900011111', fullName: 'Customer Alpha' },
  });
  const custB = await prisma.customer.create({
    data: { phone: '9900022222', fullName: 'Customer Beta' },
  });

  const tokenA = jwt.sign({ sub: custA.id, phone: custA.phone, type: 'customer_access' }, JWT_SECRET, { expiresIn: '15m' });
  const tokenB = jwt.sign({ sub: custB.id, phone: custB.phone, type: 'customer_access' }, JWT_SECRET, { expiresIn: '15m' });

  // Customer A places subscription
  const subARes = await fetch(`${BASE_URL}/subscriptions/create`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${tokenA}`,
    },
    body: JSON.stringify({
      planId: 'PLAN_CALENDAR_7D',
      startDate: '2026-11-28',
      deliverySlotId: testSlot.id,
      mealSelectionModel: 'REPEAT_PATTERN',
      customerPhone: custA.phone,
      customerName: custA.fullName,
      customerAddress: '124, Horamavu Main Rd, Bengaluru',
      pincode: '560043',
      latitude: 13.0298,
      longitude: 77.6599,
    }),
  });
  const subAJson = await subARes.json();
  const subAId = subAJson.subscription.id;

  // Customer A can view their own schedule
  const getSubARes = await fetch(`${BASE_URL}/subscriptions/${subAId}/schedule`, {
    headers: { 'Authorization': `Bearer ${tokenA}` },
  });
  assert(getSubARes.status === 200, 'Customer A authorized to view own subscription');

  // Customer B attempts to view Customer A's subscription -> MUST BE REJECTED 403
  const getSubBRes = await fetch(`${BASE_URL}/subscriptions/${subAId}/schedule`, {
    headers: { 'Authorization': `Bearer ${tokenB}` },
  });
  const getSubBJson = await getSubBRes.json();
  assert(getSubBRes.status === 403, `Customer B unauthorized access rejected with 403 Forbidden: "${getSubBJson.message}"`);

  // Customer B attempts to pause Customer A's subscription -> MUST BE REJECTED 403
  const pauseBRes = await fetch(`${BASE_URL}/subscriptions/${subAId}/pause`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${tokenB}`,
    },
    body: JSON.stringify({
      startDate: '2026-11-29',
      endDate: '2026-12-01',
      reason: 'Malicious pause attempt',
    }),
  });
  const pauseBJson = await pauseBRes.json();
  assert(pauseBRes.status === 403, `Customer B mutation attempt rejected with 403 Forbidden: "${pauseBJson.message}"`);

  console.log('\n================================================================');
  console.log('ALL 6 BACKEND RUNTIME ACCEPTANCE TESTS PASSED WITH 100% SUCCESS!');
  console.log('================================================================');

  await prisma.$disconnect();
}

runAudit().catch(async (e) => {
  console.error(e);
  await prisma.$disconnect();
  process.exit(1);
});
