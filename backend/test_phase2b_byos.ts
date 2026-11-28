import assert from 'node:assert/strict';

const BASE = 'http://localhost:3000/api/v1';

async function api(
  path: string,
  opts: { method?: string; token?: string; body?: unknown } = {},
) {
  const res = await fetch(`${BASE}${path}`, {
    method: opts.method ?? 'GET',
    headers: {
      'Content-Type': 'application/json',
      ...(opts.token ? { Authorization: `Bearer ${opts.token}` } : {}),
    },
    body: opts.body !== undefined ? JSON.stringify(opts.body) : undefined,
  });
  const text = await res.text();
  let json: any = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = text;
  }
  return { status: res.status, json };
}

async function loginAdmin(phone: string): Promise<string> {
  const send = await api('/auth/admin/send-otp', {
    method: 'POST',
    body: { phone },
  });
  assert.equal(send.status, 200);
  const otp = send.json?.devOtp ?? send.json?.data?.devOtp ?? '123456';
  const verify = await api('/auth/admin/verify-otp', {
    method: 'POST',
    body: { phone, otp },
  });
  assert.equal(verify.status, 200);
  const token =
    verify.json?.tokens?.accessToken ??
    verify.json?.data?.tokens?.accessToken ??
    verify.json?.accessToken;
  assert.ok(token);
  return token;
}

async function loginCustomer(phone: string): Promise<string> {
  const send = await api('/auth/customer/send-otp', {
    method: 'POST',
    body: { phone },
  });
  assert.equal(send.status, 200, `customer send-otp failed: ${JSON.stringify(send.json)}`);
  const otp = send.json?.devOtp ?? send.json?.data?.devOtp ?? '123456';
  const verify = await api('/auth/customer/verify-otp', {
    method: 'POST',
    body: { phone, otp },
  });
  assert.equal(verify.status, 200, `customer verify-otp failed: ${JSON.stringify(verify.json)}`);
  const token =
    verify.json?.tokens?.accessToken ??
    verify.json?.data?.tokens?.accessToken ??
    verify.json?.accessToken;
  assert.ok(token);
  return token;
}

async function main() {
  console.log('1. Authenticating Owner/Admin & Staff...');
  const ownerToken = await loginAdmin('+919876540000');
  const staffToken = await loginAdmin('+919876540099');

  console.log('2. Verifying Staff RBAC denies /admin/byos/* (403)...');
  const staffByos = await api('/admin/byos/overview', { token: staffToken });
  assert.equal(staffByos.status, 403);

  console.log('3. Verifying shared /byos/config baseSaladPrice === 249 across WEB, ANDROID, IOS...');
  for (const platform of ['WEB', 'ANDROID', 'IOS']) {
    const cfg = await api(`/byos/config?platform=${platform}`);
    assert.equal(cfg.status, 200);
    assert.equal(cfg.json.baseSaladPrice, 249, `${platform} baseSaladPrice mismatch`);
    assert.ok(Array.isArray(cfg.json.data) && cfg.json.data.length > 0);
  }

  console.log('4. Testing Admin BYOS Category & Ingredient CRUD + Stock Enforcement...');
  const catsRes = await api('/admin/byos/categories', { token: ownerToken });
  assert.equal(catsRes.status, 200);
  const categories = catsRes.json.data as any[];
  const baseCat = categories.find((c) => c.code === 'BASE_GREENS') ?? categories[0];
  const proteinCat = categories.find((c) => c.code === 'PROTEIN') ?? categories[1];
  const dressingCat = categories.find((c) => c.code === 'DRESSING') ?? categories[categories.length - 1];

  const baseIng = baseCat.ingredients.find((i: any) => i.isActive && i.isInStock);
  const proteinIng = proteinCat.ingredients.find((i: any) => i.isActive && i.isInStock);
  const dressingIng = dressingCat.ingredients.find((i: any) => i.isActive && i.isInStock);
  assert.ok(baseIng && proteinIng && dressingIng, 'Seeded mandatory BYOS ingredients missing');

  // Create a temporary out-of-stock test ingredient and verify /byos/calculate rejects it
  const tempIngRes = await api('/admin/byos/ingredients', {
    method: 'POST',
    token: ownerToken,
    body: {
      byosCategoryId: baseCat.id,
      name: `Phase2B Temp Green ${Date.now().toString().slice(-4)}`,
      unitOfMeasure: 'g',
      standardPortionQty: 50,
      extraPortionPrice: 25,
      calories: 15,
      proteinGrams: 1.5,
      carbsGrams: 2.0,
      fatsGrams: 0.2,
      isInStock: false,
      isActive: true,
    },
  });
  assert.equal(tempIngRes.status, 201, `Create ingredient failed: ${JSON.stringify(tempIngRes.json)}`);
  const tempIngId = tempIngRes.json.data.id;

  const oosCalc = await api('/byos/calculate', {
    method: 'POST',
    body: {
      selections: [
        { ingredientId: tempIngId, portions: 1 },
        { ingredientId: proteinIng.id, portions: 1 },
        { ingredientId: dressingIng.id, portions: 1 },
      ],
    },
  });
  assert.equal(oosCalc.status, 400, 'Expected 400 when selecting out-of-stock ingredient');

  // Deactivate temp ingredient cleanly
  await api(`/admin/byos/ingredients/${tempIngId}/status`, {
    method: 'PATCH',
    token: ownerToken,
    body: { isActive: false },
  });

  console.log('5. Testing /byos/calculate authoritative pricing...');
  const validSelections = [
    { ingredientId: baseIng.id, portions: 1 },
    { ingredientId: proteinIng.id, portions: 1 },
    { ingredientId: dressingIng.id, portions: 1 },
  ];
  const calcRes = await api('/byos/calculate', {
    method: 'POST',
    body: { selections: validSelections },
  });
  assert.equal(calcRes.status, 201, `Calculate failed: ${JSON.stringify(calcRes.json)}`);
  assert.equal(calcRes.json.data.baseSaladPrice, 249);
  const expectedUnitPrice = calcRes.json.data.totalPrice;

  console.log('6. Testing BYOS Order Creation, Tampered-Price Rejection & Snapshot Persistence...');
  const customerToken = await loginCustomer('+919876543210');
  const tomorrow = new Date(Date.now() + 2 * 86400000).toISOString().slice(0, 10);
  const slotsRes = await api('/delivery/slots');
  const slotId = slotsRes.json?.data?.[0]?.id;
  const orderCreate = await api('/orders/create', {
    method: 'POST',
    token: customerToken,
    body: {
      customerAddress: '12, 3rd Cross, Horamavu Main Road, Bengaluru',
      customerPhone: '+919876543210',
      customerName: 'Phase 2B Verifier',
      latitude: 13.0298,
      longitude: 77.6599,
      deliveryPreference: 'SCHEDULED',
      deliveryDate: tomorrow,
      ...(slotId ? { deliverySlotId: slotId } : {}),
      idempotencyKey: `PHASE2B-${Date.now()}`,
      items: [
        {
          name: 'Phase 2B Power Bowl',
          quantity: 1,
          unitPrice: 1.0, // Tampered client price MUST be ignored by backend!
          customConfiguration: {
            type: 'BYOS',
            saladName: 'Phase 2B Power Bowl',
            selections: validSelections,
          },
        },
      ],
    },
  });
  assert.equal(orderCreate.status, 201, `Order create failed: ${JSON.stringify(orderCreate.json)}`);
  const order = orderCreate.json.order;
  assert.ok(order?.id, 'Order ID missing');
  assert.equal(Number(order.items[0].unitPriceSnapshot), expectedUnitPrice, 'Server did not enforce authoritative BYOS price!');
  assert.equal(order.items[0].customConfiguration.type, 'BYOS');
  assert.equal(order.items[0].customConfiguration.itemizedSummary.length, 3);

  console.log('7. Verifying Admin Order Details returns full BYOS customConfiguration...');
  const adminOrder = await api(`/admin/orders/${order.id}`, { token: ownerToken });
  assert.equal(adminOrder.status, 200);
  const adminItem = adminOrder.json.data.items[0];
  assert.equal(adminItem.itemNameSnapshot, 'Phase 2B Power Bowl');
  assert.equal(adminItem.customConfiguration.baseSaladPrice, 249);
  assert.equal(adminItem.customConfiguration.itemizedSummary.length, 3);

  console.log('ALL PHASE 2B BYOS BACKEND VERIFICATION CHECKS PASSED!');
}

main().catch((err) => {
  console.error('VERIFICATION FAILED:', err);
  process.exit(1);
});
