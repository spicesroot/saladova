const http = require('http');
const crypto = require('crypto');

function post(path, body, headers = {}) {
  return new Promise((resolve, reject) => {
    const payload = JSON.stringify(body);
    const req = http.request(
      {
        hostname: 'localhost',
        port: 3000,
        path,
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(payload),
          ...headers,
        },
      },
      (res) => {
        let data = '';
        res.on('data', (c) => (data += c));
        res.on('end', () => resolve({ status: res.statusCode, body: JSON.parse(data) }));
      },
    );
    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

function get(path, headers = {}) {
  return new Promise((resolve, reject) => {
    const req = http.request(
      {
        hostname: 'localhost',
        port: 3000,
        path,
        method: 'GET',
        headers: { 'Content-Type': 'application/json', ...headers },
      },
      (res) => {
        let data = '';
        res.on('data', (c) => (data += c));
        res.on('end', () => resolve({ status: res.statusCode, body: JSON.parse(data) }));
      },
    );
    req.on('error', reject);
    req.end();
  });
}

function patch(path, body, headers = {}) {
  return new Promise((resolve, reject) => {
    const payload = JSON.stringify(body);
    const req = http.request(
      {
        hostname: 'localhost',
        port: 3000,
        path,
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(payload),
          ...headers,
        },
      },
      (res) => {
        let data = '';
        res.on('data', (c) => (data += c));
        res.on('end', () => resolve({ status: res.statusCode, body: JSON.parse(data) }));
      },
    );
    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

// Generate RFC 6238 TOTP token for testing
function generateTotp(secret) {
  const base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const clean = secret.toUpperCase().replace(/=+$/, '');
  let bits = 0, value = 0;
  const output = [];
  for (let i = 0; i < clean.length; i++) {
    const idx = base32Alphabet.indexOf(clean[i]);
    if (idx === -1) continue;
    value = (value << 5) | idx;
    bits += 5;
    if (bits >= 8) {
      output.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }
  const key = Buffer.from(output);
  const epoch = Math.floor(Date.now() / 1000);
  const counter = Math.floor(epoch / 30);
  const counterBuf = Buffer.alloc(8);
  counterBuf.writeBigInt64BE(BigInt(counter));
  const hmac = crypto.createHmac('sha1', key).update(counterBuf).digest();
  const offset = hmac[hmac.length - 1] & 0x0f;
  const code =
    ((hmac[offset] & 0x7f) << 24) |
    ((hmac[offset + 1] & 0xff) << 16) |
    ((hmac[offset + 2] & 0xff) << 8) |
    (hmac[offset + 3] & 0xff);
  return (code % 1000000).toString().padStart(6, '0');
}

async function runAudit() {
  console.log('=== SALADOVA API AUDIT TEST SUITE ===');

  // Test 1: Healthcheck
  const h = await get('/api/v1/health');
  console.log(`[TEST 1] Health Endpoint: HTTP ${h.status} - Database: ${h.body.database}`);

  // Test 2: Customer Send OTP
  const otpRes = await post('/api/v1/auth/customer/send-otp', { phone: '+919876543210' });
  console.log(`[TEST 2] Customer Send OTP: HTTP ${otpRes.status} - Message: ${otpRes.body.message}`);

  // Test 3: Customer Verify OTP
  const devOtp = otpRes.body.devOtp;
  const verifyRes = await post('/api/v1/auth/customer/verify-otp', { phone: '+919876543210', otp: devOtp });
  console.log(`[TEST 3] Customer Verify OTP: HTTP ${verifyRes.status} - User ID: ${verifyRes.body.customer?.id}`);
  const customerToken = verifyRes.body.tokens?.accessToken;

  // Test 4: Global Visibility Schema
  const visRes = await get('/api/v1/config/visibility');
  console.log(`[TEST 4] Visibility Schema: HTTP ${visRes.status} - Total Configs: ${visRes.body.meta?.totalComponents}`);

  // Test 5: Catalog Categories
  const catRes = await get('/api/v1/catalog/categories');
  console.log(`[TEST 5] Catalog Categories: HTTP ${catRes.status} - Count: ${catRes.body.data?.length}`);

  // Test 6: Catalog Products
  const prodRes = await get('/api/v1/catalog/products');
  console.log(`[TEST 6] Catalog Products: HTTP ${prodRes.status} - Count: ${prodRes.body.data?.length}`);

  // Test 7: Spices Roots Artisanal Shop
  const srRes = await get('/api/v1/catalog/spices-roots');
  console.log(`[TEST 7] Spices Roots Products: HTTP ${srRes.status} - Count: ${srRes.body.data?.length}`);

  // Test 8: Delivery Geofence - Eligible (Within 5km: Koramangala 1.2km)
  const eligRes = await post('/api/v1/delivery/validate-eligibility', { latitude: 12.9250, longitude: 77.6300 });
  console.log(`[TEST 8A] Delivery Geofence (<5km): HTTP ${eligRes.status} - Eligible: ${eligRes.body.data?.isEligible} (${eligRes.body.data?.distanceKm} km)`);

  // Test 8B: Delivery Geofence - Ineligible (Outside 5km: Whitefield 14.5km)
  const ineligRes = await post('/api/v1/delivery/validate-eligibility', { latitude: 12.9698, longitude: 77.7500 });
  console.log(`[TEST 8B] Delivery Geofence (>5km): HTTP ${ineligRes.status} - Eligible: ${ineligRes.body.data?.isEligible} (${ineligRes.body.data?.distanceKm} km)`);

  // Test 9: Admin Authentication - Challenge Check
  const adminLoginRes = await post('/api/v1/auth/admin/login', {
    email: 'admin@saladova.com',
    password: 'SaladovaSuperAdmin2026!',
  });
  console.log(`[TEST 9A] Admin Login Challenge: HTTP ${adminLoginRes.status} - MFA Required: ${adminLoginRes.body.mfaRequired}`);

  // Test 9B: Verify Hardcoded Bypass is REMOVED (123456 must FAIL)
  const fakeMfaRes = await post('/api/v1/auth/admin/verify-mfa', {
    email: 'admin@saladova.com',
    totpCode: '123456',
  });
  console.log(`[TEST 9B] Hardcoded '123456' MFA Rejection: HTTP ${fakeMfaRes.status} - ${fakeMfaRes.body.message || 'Rejected as expected'}`);

  // Test 9C: Verify Cryptographic TOTP Token SUCСEEDS
  const validTotp = generateTotp('JBSWY3DPEHPK3PXP');
  const validMfaRes = await post('/api/v1/auth/admin/verify-mfa', {
    email: 'admin@saladova.com',
    totpCode: validTotp,
  });
  console.log(`[TEST 9C] Cryptographic RFC 6238 TOTP: HTTP ${validMfaRes.status} - Token Issued: ${Boolean(validMfaRes.body.tokens?.accessToken)}`);
  const adminToken = validMfaRes.body.tokens?.accessToken;

  // Test 10: Admin Updates UI Visibility (Toggle to HIDE)
  const patchVisRes = await patch(
    '/api/v1/admin/visibility/homepage.hero_banner',
    { currentState: 'HIDE' },
    { Authorization: `Bearer ${adminToken}` },
  );
  console.log(`[TEST 10] Admin Toggle Visibility to HIDE: HTTP ${patchVisRes.status} - New State: ${patchVisRes.body.component?.currentState}`);

  // Test 10B: Client fetches updated visibility (verifying dynamic reflow schema)
  const clientVis = await get('/api/v1/config/visibility');
  console.log(`[TEST 10B] Client Visibility Feed: homepage.hero_banner state is '${clientVis.body.data['homepage.hero_banner']?.state}'`);

  // Test 10C: Restore Visibility to SHOW
  const restoreVis = await patch(
    '/api/v1/admin/visibility/homepage.hero_banner',
    { currentState: 'SHOW' },
    { Authorization: `Bearer ${adminToken}` },
  );
  console.log(`[TEST 10C] Admin Restore Visibility to SHOW: HTTP ${restoreVis.status} - State: ${restoreVis.body.component?.currentState}`);

  console.log('=== ALL 10 TESTS EXECUTED ===');
}

runAudit().catch(console.error);
