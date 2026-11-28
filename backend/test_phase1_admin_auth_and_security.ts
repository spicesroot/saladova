import * as dotenv from 'dotenv';
dotenv.config();

import { PrismaClient } from '@prisma/client';
import * as jwt from 'jsonwebtoken';

const prisma = new PrismaClient();
const BASE_URL = 'http://localhost:3000/api/v1';
const JWT_ACCESS_SECRET =
  process.env.JWT_ACCESS_SECRET || 'saladova-access-secret-2026';

function assert(condition: boolean, message: string) {
  if (!condition) {
    console.error(`FAIL: ${message}`);
    throw new Error(`Assertion failed: ${message}`);
  }
  console.log(`PASS: ${message}`);
}

async function runPhase1Verification() {
  console.log('=== SALADOVA PHASE 1: ADMIN OTP, RBAC & SUBSCRIPTION SECURITY ===');

  const ownerPhone = '+919876540000';
  const staffPhone = '+919876540099';
  const inactivePhone = '+919876540088';
  const tempStaffPhone = '+919876540077';
  const unknownPhone = '+919999999999';

  const ownerRole = await prisma.adminRole.findUnique({
    where: { name: 'Owner/Admin' },
  });
  const staffRole = await prisma.adminRole.findUnique({
    where: { name: 'Staff' },
  });
  assert(!!ownerRole && !!staffRole, 'Owner/Admin and Staff roles exist in DB');

  // Ensure clean OTP challenge state for test numbers
  await prisma.adminOtpChallenge.deleteMany({
    where: {
      phone: { in: [ownerPhone, staffPhone, inactivePhone, tempStaffPhone] },
    },
  });

  // Ensure inactive admin user exists for negative test
  await prisma.adminUser.upsert({
    where: { phone: inactivePhone },
    update: { isActive: false, roleId: staffRole!.id },
    create: {
      phone: inactivePhone,
      fullName: 'Inactive Staff User',
      roleId: staffRole!.id,
      isActive: false,
    },
  });

  // 1. Unknown phone cannot request OTP or enter Admin
  const unknownRes = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: unknownPhone }),
  });
  assert(
    unknownRes.status === 403,
    `Unknown phone blocked from Admin OTP request (HTTP ${unknownRes.status})`,
  );

  // 2. Customer account (phone exists in customers, NOT admin_users) blocked from Admin
  const custPhone = '9876500001';
  const cust = await prisma.customer.upsert({
    where: { phone: custPhone },
    update: {},
    create: { phone: custPhone, fullName: 'Alpha Customer', wellnessGoal: 'EVERYDAY_WELLNESS' },
  });
  const custAdminAttempt = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: custPhone }),
  });
  assert(
    custAdminAttempt.status === 403,
    `Normal customer phone blocked from Admin OTP (HTTP ${custAdminAttempt.status})`,
  );

  // 3. Inactive Admin cannot request OTP
  const inactiveRes = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: inactivePhone }),
  });
  assert(
    inactiveRes.status === 403,
    `Inactive Admin blocked from OTP request (HTTP ${inactiveRes.status})`,
  );

  // 4. Customer JWT cannot access Admin routes
  const customerJwt = jwt.sign(
    { sub: cust.id, phone: cust.phone, role: 'CUSTOMER', type: 'customer_access' },
    JWT_ACCESS_SECRET,
    { expiresIn: '15m' },
  );
  const custAsAdmin = await fetch(`${BASE_URL}/admin/dashboard/metrics`, {
    headers: { Authorization: `Bearer ${customerJwt}` },
  });
  assert(
    custAsAdmin.status === 403,
    `Customer JWT rejected on Admin endpoint (HTTP ${custAsAdmin.status})`,
  );

  // 5. Active Owner requests OTP -> cooldown -> invalid OTP lockout -> expiry check -> valid login
  const ownerSendRes = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: '9876540000' }), // test normalization without +91
  });
  const ownerSendData = await ownerSendRes.json();
  assert(
    ownerSendRes.status === 200 && ownerSendData.success === true,
    'Active Owner/Admin requests OTP successfully',
  );
  assert(
    !!ownerSendData.devOtp && ownerSendData.devOtp !== '123456',
    'Local dev generates random 6-digit OTP (no hardcoded 123456)',
  );

  const challengeRow = await prisma.adminOtpChallenge.findFirst({
    where: { phone: ownerPhone, consumedAt: null },
    orderBy: { createdAt: 'desc' },
  });
  assert(
    !!challengeRow && challengeRow.otpHash !== ownerSendData.devOtp,
    'OTP is stored hashed in DB, never plaintext',
  );

  // 5a. Cooldown check (immediate resend must return 429)
  const cooldownRes = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone }),
  });
  assert(
    cooldownRes.status === 429,
    `Resend cooldown blocks rapid retry (HTTP ${cooldownRes.status})`,
  );

  // 5b. Hardcoded '123456' / invalid OTP rejected
  const wrongOtpRes = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone, otp: '000000' }),
  });
  assert(
    wrongOtpRes.status === 401,
    `Incorrect OTP rejected with 401 (got ${wrongOtpRes.status})`,
  );

  // Exhaust remaining 4 attempts -> 5th attempt returns 429 and locks challenge
  for (let i = 0; i < 4; i++) {
    await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ phone: ownerPhone, otp: '000000' }),
    });
  }
  const lockedOtpVerify = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone, otp: ownerSendData.devOtp }),
  });
  assert(
    lockedOtpVerify.status === 401 || lockedOtpVerify.status === 429,
    `Locked OTP challenge rejects even the prior valid code (HTTP ${lockedOtpVerify.status})`,
  );

  // 5c. Expired OTP test: create expired challenge directly & verify rejection
  await prisma.adminOtpChallenge.deleteMany({ where: { phone: ownerPhone } });
  const sendFreshForExpiry = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone }),
  });
  const expiryOtpData = await sendFreshForExpiry.json();
  await prisma.adminOtpChallenge.updateMany({
    where: { phone: ownerPhone, consumedAt: null },
    data: { expiresAt: new Date(Date.now() - 10_000) },
  });
  const expiredRes = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone, otp: expiryOtpData.devOtp }),
  });
  assert(
    expiredRes.status === 401,
    `Expired OTP challenge rejected with 401 (got ${expiredRes.status})`,
  );

  // 6. Complete Owner/Admin OTP verification & verify replay prevention + refresh + logout
  await prisma.adminOtpChallenge.deleteMany({ where: { phone: ownerPhone } });
  const ownerSend2 = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone }),
  });
  const ownerOtp2 = (await ownerSend2.json()).devOtp;
  const ownerVerify = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone, otp: ownerOtp2 }),
  });
  const ownerSession = await ownerVerify.json();
  assert(
    ownerVerify.status === 200 && !!ownerSession.tokens?.accessToken,
    'Owner/Admin signs in with Phone OTP and receives session tokens',
  );

  // Replay check
  const replayRes = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: ownerPhone, otp: ownerOtp2 }),
  });
  assert(
    replayRes.status === 401,
    `OTP replay prevented with 401 (got ${replayRes.status})`,
  );

  const ownerToken = ownerSession.tokens.accessToken;
  const ownerRefresh = ownerSession.tokens.refreshToken;

  // Owner full access verification
  for (const path of [
    '/admin/users',
    '/admin/roles',
    '/admin/audit-logs',
    '/admin/reports/sales?range=today',
    '/admin/subscriptions/dashboard',
    '/admin/operations/kitchen/dashboard',
    '/admin/dashboard/metrics',
  ]) {
    const r = await fetch(`${BASE_URL}${path}`, {
      headers: { Authorization: `Bearer ${ownerToken}` },
    });
    assert(r.status === 200, `Owner/Admin permitted on GET ${path} (HTTP ${r.status})`);
  }

  // Refresh rotation works
  const refRes = await fetch(`${BASE_URL}/auth/admin/refresh-token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refreshToken: ownerRefresh }),
  });
  const refData = await refRes.json();
  assert(
    refRes.status === 200 && !!refData.tokens?.accessToken,
    'Admin refresh token rotates cleanly',
  );
  const rotatedAccess = refData.tokens.accessToken;

  // Logout invalidates session immediately
  const logoutRes = await fetch(`${BASE_URL}/auth/admin/logout`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${rotatedAccess}` },
  });
  assert(logoutRes.status === 200, 'Admin logout succeeds');
  const postLogoutRes = await fetch(`${BASE_URL}/admin/dashboard/metrics`, {
    headers: { Authorization: `Bearer ${rotatedAccess}` },
  });
  assert(
    postLogoutRes.status === 401,
    `Logged-out Admin JWT rejected immediately (HTTP ${postLogoutRes.status})`,
  );

  // 7. Staff RBAC restrictions & live deactivation checks
  const staffSend = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: staffPhone }),
  });
  const staffOtp = (await staffSend.json()).devOtp;
  const staffVerify = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: staffPhone, otp: staffOtp }),
  });
  const staffToken = (await staffVerify.json()).tokens.accessToken;

  for (const allowedPath of [
    '/admin/dashboard/metrics',
    '/admin/operations/kitchen/dashboard',
    '/admin/orders',
    '/admin/customers',
    '/admin/inventory/valuation',
    '/admin/operations/delivery/dashboard',
  ]) {
    const r = await fetch(`${BASE_URL}${allowedPath}`, {
      headers: { Authorization: `Bearer ${staffToken}` },
    });
    assert(r.status === 200, `Staff permitted on GET ${allowedPath} (HTTP ${r.status})`);
  }

  for (const forbiddenPath of [
    '/admin/users',
    '/admin/roles',
    '/admin/audit-logs',
    '/admin/reports/sales',
    '/admin/subscriptions/dashboard',
    '/admin/notifications/templates',
    '/admin/operations/suppliers',
  ]) {
    const r = await fetch(`${BASE_URL}${forbiddenPath}`, {
      headers: { Authorization: `Bearer ${staffToken}` },
    });
    assert(
      r.status === 403,
      `Staff blocked on Owner-only GET ${forbiddenPath} (HTTP ${r.status})`,
    );
  }

  // Staff blocked from modifying customer status
  const staffBlockCust = await fetch(
    `${BASE_URL}/admin/customers/${cust.id}/status`,
    {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${staffToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ status: 'SUSPENDED', reason: 'test' }),
    },
  );
  assert(
    staffBlockCust.status === 403,
    `Staff blocked from customer status mutation (HTTP ${staffBlockCust.status})`,
  );

  // Deactivated Admin cannot continue using active session
  await prisma.adminUser.upsert({
    where: { phone: tempStaffPhone },
    update: { isActive: true, roleId: staffRole!.id },
    create: {
      phone: tempStaffPhone,
      fullName: 'Temp Staff',
      roleId: staffRole!.id,
      isActive: true,
    },
  });
  const tSend = await fetch(`${BASE_URL}/auth/admin/send-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: tempStaffPhone }),
  });
  const tOtp = (await tSend.json()).devOtp;
  const tVerify = await fetch(`${BASE_URL}/auth/admin/verify-otp`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ phone: tempStaffPhone, otp: tOtp }),
  });
  const tToken = (await tVerify.json()).tokens.accessToken;
  await prisma.adminUser.update({
    where: { phone: tempStaffPhone },
    data: { isActive: false },
  });
  const afterDeactRes = await fetch(`${BASE_URL}/admin/dashboard/metrics`, {
    headers: { Authorization: `Bearer ${tToken}` },
  });
  assert(
    afterDeactRes.status === 403,
    `Deactivated Admin token immediately rejected (HTTP ${afterDeactRes.status})`,
  );

  // 8. Subscription authorization security correction
  const subRecord = await prisma.subscription.findFirst({
    include: { deliveries: true },
  });
  if (subRecord) {
    // Unauthenticated call -> 401
    const unauthSub = await fetch(
      `${BASE_URL}/subscriptions/${subRecord.id}/schedule`,
    );
    assert(
      unauthSub.status === 401,
      `Unauthenticated GET /subscriptions/:id/schedule blocked with 401 (got ${unauthSub.status})`,
    );

    const unauthPause = await fetch(
      `${BASE_URL}/subscriptions/${subRecord.id}/pause`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ startDate: '2026-12-01', endDate: '2026-12-02' }),
      },
    );
    assert(
      unauthPause.status === 401,
      `Unauthenticated POST /subscriptions/:id/pause blocked with 401 (got ${unauthPause.status})`,
    );

    // Cross-customer call -> 403
    const otherCust = await prisma.customer.upsert({
      where: { phone: '9876500002' },
      update: {},
      create: { phone: '9876500002', fullName: 'Beta Customer', wellnessGoal: 'PROTEIN_FOCUS' },
    });
    const wrongOwnerId =
      otherCust.id === subRecord.customerId ? cust.id : otherCust.id;
    const wrongCustJwt = jwt.sign(
      { sub: wrongOwnerId, phone: '9876500002', role: 'CUSTOMER', type: 'customer_access' },
      JWT_ACCESS_SECRET,
      { expiresIn: '15m' },
    );
    const crossSubRes = await fetch(
      `${BASE_URL}/subscriptions/${subRecord.id}/schedule`,
      {
        headers: { Authorization: `Bearer ${wrongCustJwt}` },
      },
    );
    assert(
      crossSubRes.status === 403,
      `Other customer blocked from foreign subscription (HTTP ${crossSubRes.status})`,
    );

    // Owner customer call -> 200
    const subOwner = await prisma.customer.findUnique({
      where: { id: subRecord.customerId },
    });
    const realOwnerJwt = jwt.sign(
      { sub: subOwner!.id, phone: subOwner!.phone, role: 'CUSTOMER', type: 'customer_access' },
      JWT_ACCESS_SECRET,
      { expiresIn: '15m' },
    );
    const ownerSubRes = await fetch(
      `${BASE_URL}/subscriptions/${subRecord.id}/schedule`,
      {
        headers: { Authorization: `Bearer ${realOwnerJwt}` },
      },
    );
    assert(
      ownerSubRes.status === 200,
      `Subscription owner can access own schedule (HTTP ${ownerSubRes.status})`,
    );
  } else {
    console.log('INFO: No subscription record seeded in DB; verified guard on synthetic ID -> 401');
    const unauthSynth = await fetch(
      `${BASE_URL}/subscriptions/00000000-0000-0000-0000-000000000001/schedule`,
    );
    assert(
      unauthSynth.status === 401,
      `Unauthenticated GET /subscriptions/:id/schedule blocked with 401 (got ${unauthSynth.status})`,
    );
  }

  console.log('ALL PHASE 1 BACKEND VERIFICATION CHECKS PASSED!');
}

runPhase1Verification()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
