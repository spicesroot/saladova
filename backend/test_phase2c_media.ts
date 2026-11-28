import assert from 'node:assert/strict';

const BASE = 'http://localhost:3000/api/v1';

// Minimal valid 1x1 PNG bytes
const VALID_PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  'base64',
);

async function apiJson(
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
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

async function loginAdmin(phone: string): Promise<string> {
  const send = await apiJson('/auth/admin/send-otp', {
    method: 'POST',
    body: { phone },
  });
  assert.equal(send.status, 200);
  const otp = send.json?.devOtp ?? send.json?.data?.devOtp ?? '123456';
  const verify = await apiJson('/auth/admin/verify-otp', {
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

async function uploadMultipart(
  token: string,
  folder: string,
  bytes: Buffer,
  filename: string,
  mimeType: string,
  replaceUrl?: string,
) {
  const form = new FormData();
  form.append('folder', folder);
  if (replaceUrl) form.append('replaceUrl', replaceUrl);
  form.append('file', new Blob([new Uint8Array(bytes)], { type: mimeType }), filename);

  const res = await fetch(`${BASE}/admin/media/upload`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}` },
    body: form,
  });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null };
}

async function main() {
  console.log('1. Authenticating Owner/Admin & Staff...');
  const ownerToken = await loginAdmin('+919876540000');
  const staffToken = await loginAdmin('+919876540099');

  console.log('2. Checking storage status & Staff 403 RBAC...');
  const staffStatus = await apiJson('/admin/media/status', { token: staffToken });
  assert.equal(staffStatus.status, 403);

  const ownerStatus = await apiJson('/admin/media/status', { token: ownerToken });
  assert.equal(ownerStatus.status, 200);
  assert.equal(ownerStatus.json.data.bucket, 'saladova-media');
  assert.deepEqual(
    ownerStatus.json.data.folders.sort(),
    ['byos', 'categories', 'products', 'website'],
  );

  console.log('3. Verifying folder & magic-byte validation rejects unsafe uploads...');
  const badFolder = await uploadMultipart(
    ownerToken,
    '../secrets',
    VALID_PNG,
    'test.png',
    'image/png',
  );
  assert.equal(badFolder.status, 400);

  const spoofedPng = await uploadMultipart(
    ownerToken,
    'products',
    Buffer.from('not-an-image'),
    'evil.png',
    'image/png',
  );
  assert.equal(spoofedPng.status, 400);

  console.log('4. Testing valid upload -> public read -> safe replace -> delete...');
  const up1 = await uploadMultipart(
    ownerToken,
    'products',
    VALID_PNG,
    'phase2c-salad.png',
    'image/png',
  );
  assert.equal(up1.status, 201, `Upload 1 failed: ${JSON.stringify(up1.json)}`);
  const url1 = up1.json.data.url as string;
  assert.ok(url1.includes('/saladova-media/products/'), `Unexpected URL: ${url1}`);

  const read1 = await fetch(url1);
  assert.equal(read1.status, 200, 'Public image read failed');

  // Replace image: uploads new image, then removes old image
  const up2 = await uploadMultipart(
    ownerToken,
    'products',
    VALID_PNG,
    'phase2c-salad-v2.png',
    'image/png',
    url1,
  );
  assert.equal(up2.status, 201, `Replace upload failed: ${JSON.stringify(up2.json)}`);
  const url2 = up2.json.data.url as string;
  assert.notEqual(url2, url1);

  const read1AfterReplace = await fetch(url1);
  assert.equal(read1AfterReplace.status, 404, 'Old image was not removed after replacement');

  const read2 = await fetch(url2);
  assert.equal(read2.status, 200);

  // Delete image
  const delRes = await apiJson('/admin/media/object', {
    method: 'DELETE',
    token: ownerToken,
    body: { urlOrPath: url2 },
  });
  assert.equal(delRes.status, 200);

  const read2AfterDelete = await fetch(url2);
  assert.equal(read2AfterDelete.status, 404);

  console.log('5. Verifying Website Banners API...');
  const bannersRes = await apiJson('/media/website-banners');
  assert.equal(bannersRes.status, 200);
  assert.ok('heroBannerUrl' in bannersRes.json.data);

  console.log('ALL PHASE 2C MEDIA VERIFICATION CHECKS PASSED!');
}

main().catch((err) => {
  console.error('VERIFICATION FAILED:', err);
  process.exit(1);
});
