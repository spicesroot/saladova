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
  assert.equal(send.status, 200, `send-otp failed for ${phone}: ${JSON.stringify(send.json)}`);
  const otp = send.json?.devOtp ?? send.json?.data?.devOtp ?? '123456';

  const verify = await api('/auth/admin/verify-otp', {
    method: 'POST',
    body: { phone, otp },
  });
  assert.equal(verify.status, 200, `verify-otp failed for ${phone}: ${JSON.stringify(verify.json)}`);
  const token =
    verify.json?.tokens?.accessToken ??
    verify.json?.data?.tokens?.accessToken ??
    verify.json?.data?.accessToken ??
    verify.json?.accessToken;
  assert.ok(token, `accessToken missing in ${JSON.stringify(verify.json)}`);
  return token;
}

async function main() {
  console.log('1. Authenticating Owner/Admin (+919876540000) and Staff (+919876540099)...');
  const ownerToken = await loginAdmin('+919876540000');
  const staffToken = await loginAdmin('+919876540099');

  console.log('2. Verifying Staff RBAC denies Admin catalog endpoints (403)...');
  const staffCats = await api('/admin/catalog/categories', { token: staffToken });
  assert.equal(staffCats.status, 403, `Expected 403 for Staff categories, got ${staffCats.status}`);
  const staffProds = await api('/admin/catalog/products', { token: staffToken });
  assert.equal(staffProds.status, 403, `Expected 403 for Staff products, got ${staffProds.status}`);

  const suffix = Date.now().toString().slice(-6);
  const catCode = `PHASE2A_CAT_${suffix}`;
  const sku = `PHASE2A-SKU-${suffix}`;

  console.log('3. Testing Category CRUD, Reorder, and Deactivate/Activate...');
  const createCat = await api('/admin/catalog/categories', {
    method: 'POST',
    token: ownerToken,
    body: {
      code: catCode,
      name: `Test Bowl ${suffix}`,
      description: 'Phase 2A verification category',
      imageUrl: 'assets/images/test_cat.png',
      isActive: true,
    },
  });
  assert.equal(createCat.status, 201, `Create category failed: ${JSON.stringify(createCat.json)}`);
  const catId = createCat.json.data.id;
  assert.ok(catId, 'Category id missing');

  const updateCat = await api(`/admin/catalog/categories/${catId}`, {
    method: 'PATCH',
    token: ownerToken,
    body: { name: `Test Bowl Updated ${suffix}` },
  });
  assert.equal(updateCat.status, 200);
  assert.equal(updateCat.json.data.name, `Test Bowl Updated ${suffix}`);

  const deactCat = await api(`/admin/catalog/categories/${catId}/status`, {
    method: 'PATCH',
    token: ownerToken,
    body: { isActive: false },
  });
  assert.equal(deactCat.status, 200);
  assert.equal(deactCat.json.data.isActive, false);

  // Public categories must exclude inactive category & preserve subcategories field
  const publicCats = await api('/catalog/categories');
  assert.equal(publicCats.status, 200);
  assert.ok(Array.isArray(publicCats.json.data));
  assert.ok(!publicCats.json.data.some((c: any) => c.id === catId), 'Inactive category leaked into public GET');
  if (publicCats.json.data.length > 0) {
    assert.ok(Array.isArray(publicCats.json.data[0].subcategories), 'subcategories compatibility field missing');
  }

  // Re-activate category for product test
  const reactCat = await api(`/admin/catalog/categories/${catId}/status`, {
    method: 'PATCH',
    token: ownerToken,
    body: { isActive: true },
  });
  assert.equal(reactCat.status, 200);

  console.log('4. Testing Product CRUD, Search, Status Toggle, and Public Contract...');
  const createProd = await api('/admin/catalog/products', {
    method: 'POST',
    token: ownerToken,
    body: {
      categoryId: catId,
      sku,
      name: `Phase 2A Salad ${suffix}`,
      description: 'Verification product',
      imageUrl: 'assets/images/test_prod.png',
      productType: 'READY_SALAD',
      measurementType: 'FIXED_VARIANT',
      basePrice: 249,
      baseQuantity: 1,
      unitOfMeasure: 'BOWL',
      minQuantity: 1,
      maxQuantity: 10,
      quantityStep: 1,
      isActive: true,
    },
  });
  assert.equal(createProd.status, 201, `Create product failed: ${JSON.stringify(createProd.json)}`);
  const prodId = createProd.json.data.id;

  const searchRes = await api(`/admin/catalog/products?search=${encodeURIComponent(sku)}`, {
    token: ownerToken,
  });
  assert.equal(searchRes.status, 200);
  assert.equal(searchRes.json.data.items.length, 1);

  const updateProd = await api(`/admin/catalog/products/${prodId}`, {
    method: 'PATCH',
    token: ownerToken,
    body: { basePrice: 279, name: `Phase 2A Salad Pro ${suffix}` },
  });
  assert.equal(updateProd.status, 200);
  assert.equal(Number(updateProd.json.data.basePrice), 279);

  // Public products should contain active product
  const publicProdsBefore = await api('/catalog/products');
  assert.equal(publicProdsBefore.status, 200);
  assert.ok(publicProdsBefore.json.data.some((p: any) => p.id === prodId));

  console.log('5. Testing PricingTier CRUD & Overlap Validation...');
  const tier1 = await api(`/admin/catalog/products/${prodId}/pricing-tiers`, {
    method: 'POST',
    token: ownerToken,
    body: { minQty: 2, maxQty: 5, unitPrice: 259 },
  });
  assert.equal(tier1.status, 201, `Create tier1 failed: ${JSON.stringify(tier1.json)}`);
  const tier1Id = tier1.json.data.id;

  // Overlapping tier (4..8 overlaps 2..5) must fail with 400
  const overlapTier = await api(`/admin/catalog/products/${prodId}/pricing-tiers`, {
    method: 'POST',
    token: ownerToken,
    body: { minQty: 4, maxQty: 8, unitPrice: 239 },
  });
  assert.equal(overlapTier.status, 400, `Expected 400 for overlapping tier, got ${overlapTier.status}`);

  // Non-overlapping tier (6..null) succeeds
  const tier2 = await api(`/admin/catalog/products/${prodId}/pricing-tiers`, {
    method: 'POST',
    token: ownerToken,
    body: { minQty: 6, maxQty: null, unitPrice: 229 },
  });
  assert.equal(tier2.status, 201);
  const tier2Id = tier2.json.data.id;

  const updTier1 = await api(`/admin/catalog/pricing-tiers/${tier1Id}`, {
    method: 'PATCH',
    token: ownerToken,
    body: { unitPrice: 255 },
  });
  assert.equal(updTier1.status, 200);
  assert.equal(Number(updTier1.json.data.unitPrice), 255);

  const delTier1 = await api(`/admin/catalog/pricing-tiers/${tier1Id}`, {
    method: 'DELETE',
    token: ownerToken,
  });
  assert.equal(delTier1.status, 200);

  const delTier2 = await api(`/admin/catalog/pricing-tiers/${tier2Id}`, {
    method: 'DELETE',
    token: ownerToken,
  });
  assert.equal(delTier2.status, 200);

  console.log('6. Deactivating test product & category cleanly...');
  const archProd = await api(`/admin/catalog/products/${prodId}/status`, {
    method: 'PATCH',
    token: ownerToken,
    body: { isActive: false },
  });
  assert.equal(archProd.status, 200);

  const publicProdsAfter = await api('/catalog/products');
  assert.ok(!publicProdsAfter.json.data.some((p: any) => p.id === prodId), 'Deactivated product still visible in public GET');

  await api(`/admin/catalog/categories/${catId}/status`, {
    method: 'PATCH',
    token: ownerToken,
    body: { isActive: false },
  });

  console.log('ALL PHASE 2A BACKEND VERIFICATION CHECKS PASSED!');
}

main().catch((err) => {
  console.error('VERIFICATION FAILED:', err);
  process.exit(1);
});
