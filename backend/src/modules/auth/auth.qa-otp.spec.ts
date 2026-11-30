import * as assert from 'node:assert/strict';
import * as crypto from 'node:crypto';
import { HttpException, ServiceUnavailableException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AuthService } from './auth.service';
import { OtpSmsProvider } from './sms.provider';

interface StoredChallenge {
  id: string;
  adminUserId: string;
  phone: string;
  otpHash: string;
  attempts: number;
  maxAttempts: number;
  resendCount: number;
  lastSentAt: Date;
  expiresAt: Date;
  consumedAt: Date | null;
  createdAt: Date;
  requestIp: string | null;
}

function createHarness(options: {
  fast2SmsConfigured?: boolean;
  adminUsers?: Array<{ id: string; phone: string; roleName: string; isActive?: boolean }>;
} = {}) {
  const challenges: StoredChallenge[] = [];
  const sessions: any[] = [];
  const auditLogs: any[] = [];
  const smsCalls: Array<{ phone: string; otp: string }> = [];

  const adminUsers = (options.adminUsers ?? [
    { id: 'admin-owner-1', phone: '+919876540000', roleName: 'Owner/Admin', isActive: true },
    { id: 'admin-staff-1', phone: '+919876540099', roleName: 'Staff', isActive: true },
  ]).map((u) => ({
    id: u.id,
    phone: u.phone,
    email: null,
    fullName: 'Test Admin',
    isActive: u.isActive ?? true,
    role: { name: u.roleName },
  }));

  const prismaMock: any = {
    adminUser: {
      findUnique: async ({ where }: any) =>
        adminUsers.find((u) => u.phone === where.phone || u.id === where.id) ?? null,
    },
    adminOtpChallenge: {
      findFirst: async ({ where }: any) => {
        const filtered = challenges
          .filter(
            (c) =>
              c.adminUserId === where.adminUserId &&
              (where.consumedAt === null ? c.consumedAt === null : true),
          )
          .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
        return filtered[0] ?? null;
      },
      count: async ({ where }: any) =>
        challenges.filter(
          (c) =>
            c.phone === where.phone &&
            c.createdAt.getTime() >= where.createdAt.gte.getTime(),
        ).length,
      updateMany: async ({ where, data }: any) => {
        let count = 0;
        for (const c of challenges) {
          const matchId = !where.id || c.id === where.id;
          const matchAdmin = !where.adminUserId || c.adminUserId === where.adminUserId;
          const matchConsumed = where.consumedAt === null ? c.consumedAt === null : true;
          if (matchId && matchAdmin && matchConsumed) {
            if (data.consumedAt !== undefined) c.consumedAt = data.consumedAt;
            count++;
          }
        }
        return { count };
      },
      create: async ({ data }: any) => {
        const row: StoredChallenge = {
          ...data,
          consumedAt: null,
          createdAt: new Date(),
        };
        challenges.push(row);
        return row;
      },
      update: async ({ where, data }: any) => {
        const row = challenges.find((c) => c.id === where.id);
        if (!row) throw new Error('Challenge not found');
        Object.assign(row, data);
        return row;
      },
    },
    adminSession: {
      create: async ({ data }: any) => {
        sessions.push(data);
        return data;
      },
    },
    auditLog: {
      create: async ({ data }: any) => {
        auditLogs.push(data);
        return data;
      },
    },
    $transaction: async (input: any) => {
      if (Array.isArray(input)) {
        return Promise.all(input);
      }
      return input(prismaMock);
    },
  };

  const jwtService = new JwtService({});
  const smsProvider = new OtpSmsProvider();
  smsProvider.sendAdminOtpSms = async (phone: string, otp: string) => {
    smsCalls.push({ phone, otp });
    if (options.fast2SmsConfigured === false && process.env.VERCEL_ENV === 'production') {
      throw new ServiceUnavailableException('Fast2SMS not configured');
    }
    return {
      delivered: Boolean(options.fast2SmsConfigured),
      provider: options.fast2SmsConfigured ? 'FAST2SMS' : 'UNCONFIGURED',
      notice: options.fast2SmsConfigured ? 'OTP sent via Fast2SMS.' : 'Unconfigured dev',
    };
  };

  const authService = new AuthService(prismaMock, jwtService, smsProvider);
  return { authService, challenges, sessions, auditLogs, smsCalls };
}

function withEnv(vars: Record<string, string | undefined>, fn: () => Promise<void>) {
  const prev: Record<string, string | undefined> = {};
  for (const k of Object.keys(vars)) {
    prev[k] = process.env[k];
    if (vars[k] === undefined) delete process.env[k];
    else process.env[k] = vars[k];
  }
  return fn().finally(() => {
    for (const k of Object.keys(prev)) {
      if (prev[k] === undefined) delete process.env[k];
      else process.env[k] = prev[k];
    }
  });
}

async function runTests() {
  const QA_PHONE = '+919876540000';
  const OTHER_PHONE = '+919876540099';
  const QA_CODE = '482913';

  // 1. QA mode activates ONLY on Preview for exact allow-listed phone, no SMS, no devOtp, valid verify & replay blocked
  await withEnv(
    {
      VERCEL_ENV: 'preview',
      NODE_ENV: 'production',
      JWT_ACCESS_SECRET: 'test-access-secret-32-chars-minimum-1234',
      JWT_REFRESH_SECRET: 'test-refresh-secret-32-chars-minimum-123',
      ADMIN_OTP_QA_MODE: 'true',
      ADMIN_OTP_QA_PHONE: '9876540000', // tests normalization match
      ADMIN_OTP_QA_CODE: QA_CODE,
    },
    async () => {
      const { authService, challenges, smsCalls } = createHarness();
      const res = await authService.adminSendOtp({ phone: QA_PHONE }, '127.0.0.1');

      assert.equal(res.success, true);
      assert.equal(res.smsDelivered, false);
      assert.equal(res.smsProvider, 'QA_PREVIEW');
      assert.equal(res.devOtp, undefined, 'QA OTP must never be returned in API response');
      assert.equal(smsCalls.length, 0, 'Fast2SMS must NOT be called in QA mode');
      assert.equal(challenges.length, 1);
      assert.notEqual(challenges[0].otpHash, QA_CODE, 'Only hash may be stored');

      // Resend cooldown still enforced in QA mode
      await assert.rejects(
        () => authService.adminSendOtp({ phone: QA_PHONE }, '127.0.0.1'),
        (err: any) => err instanceof HttpException && err.getStatus() === 429,
      );

      // Verify succeeds with configured QA code and preserves RBAC
      const verified = await authService.adminVerifyOtp({ phone: QA_PHONE, otp: QA_CODE });
      assert.equal(verified.success, true);
      assert.equal(verified.admin.role, 'Owner/Admin');
      assert.ok(verified.tokens.accessToken);

      // Replay prevention: reusing same QA code fails
      await assert.rejects(() =>
        authService.adminVerifyOtp({ phone: QA_PHONE, otp: QA_CODE }),
      );
    },
  );

  // 2. Wrong phone on Preview cannot use QA mode
  await withEnv(
    {
      VERCEL_ENV: 'preview',
      NODE_ENV: 'production',
      JWT_ACCESS_SECRET: 'test-access-secret-32-chars-minimum-1234',
      JWT_REFRESH_SECRET: 'test-refresh-secret-32-chars-minimum-123',
      ADMIN_OTP_QA_MODE: 'true',
      ADMIN_OTP_QA_PHONE: QA_PHONE,
      ADMIN_OTP_QA_CODE: QA_CODE,
    },
    async () => {
      const { authService, smsCalls } = createHarness({ fast2SmsConfigured: true });
      const res = await authService.adminSendOtp({ phone: OTHER_PHONE });
      assert.equal(smsCalls.length, 1, 'Non-QA phone must go through SMS provider');
      assert.notEqual(smsCalls[0].otp, QA_CODE, 'Non-QA phone must not receive QA code');
      assert.equal(res.smsProvider, 'FAST2SMS');
      assert.equal(res.devOtp, undefined);
    },
  );

  // 3. Missing / invalid QA configuration disables QA mode
  await withEnv(
    {
      VERCEL_ENV: 'preview',
      NODE_ENV: 'production',
      JWT_ACCESS_SECRET: 'test-access-secret-32-chars-minimum-1234',
      JWT_REFRESH_SECRET: 'test-refresh-secret-32-chars-minimum-123',
      ADMIN_OTP_QA_MODE: 'true',
      ADMIN_OTP_QA_PHONE: QA_PHONE,
      ADMIN_OTP_QA_CODE: '12345', // invalid 5-digit code
    },
    async () => {
      const { authService, smsCalls } = createHarness({ fast2SmsConfigured: true });
      const res = await authService.adminSendOtp({ phone: QA_PHONE });
      assert.equal(smsCalls.length, 1);
      assert.equal(res.smsProvider, 'FAST2SMS');
    },
  );

  // 4. Production NEVER activates QA mode even if ADMIN_OTP_QA_MODE=true
  await withEnv(
    {
      VERCEL_ENV: 'production',
      NODE_ENV: 'development', // Proves VERCEL_ENV=production blocks QA even if NODE_ENV !== production
      JWT_ACCESS_SECRET: 'test-access-secret-32-chars-minimum-1234',
      JWT_REFRESH_SECRET: 'test-refresh-secret-32-chars-minimum-123',
      ADMIN_OTP_QA_MODE: 'true',
      ADMIN_OTP_QA_PHONE: QA_PHONE,
      ADMIN_OTP_QA_CODE: QA_CODE,
    },
    async () => {
      const { authService, smsCalls } = createHarness({ fast2SmsConfigured: false });
      await assert.rejects(
        () => authService.adminSendOtp({ phone: QA_PHONE }),
        (err: any) => err instanceof ServiceUnavailableException,
      );
      assert.equal(smsCalls.length, 1, 'Production must attempt Fast2SMS and fail safely when unconfigured');
    },
  );

  // 5. Production with Fast2SMS configured never exposes devOtp and uses random OTP
  await withEnv(
    {
      VERCEL_ENV: 'production',
      NODE_ENV: 'production',
      JWT_ACCESS_SECRET: 'test-access-secret-32-chars-minimum-1234',
      JWT_REFRESH_SECRET: 'test-refresh-secret-32-chars-minimum-123',
      ADMIN_OTP_QA_MODE: 'true',
      ADMIN_OTP_QA_PHONE: QA_PHONE,
      ADMIN_OTP_QA_CODE: QA_CODE,
    },
    async () => {
      const { authService, smsCalls } = createHarness({ fast2SmsConfigured: true });
      const res = await authService.adminSendOtp({ phone: QA_PHONE });
      assert.equal(smsCalls.length, 1);
      assert.equal(res.devOtp, undefined);
      assert.equal(res.smsProvider, 'FAST2SMS');
      assert.notEqual(smsCalls[0].otp, QA_CODE);
    },
  );

  // 6. Attempt limit & expiry enforcement still apply in Preview QA mode
  await withEnv(
    {
      VERCEL_ENV: 'preview',
      NODE_ENV: 'production',
      JWT_ACCESS_SECRET: 'test-access-secret-32-chars-minimum-1234',
      JWT_REFRESH_SECRET: 'test-refresh-secret-32-chars-minimum-123',
      ADMIN_OTP_QA_MODE: 'true',
      ADMIN_OTP_QA_PHONE: QA_PHONE,
      ADMIN_OTP_QA_CODE: QA_CODE,
    },
    async () => {
      const { authService, challenges } = createHarness();
      await authService.adminSendOtp({ phone: QA_PHONE });

      // 5 wrong attempts lock out the challenge
      for (let i = 0; i < 4; i++) {
        await assert.rejects(() =>
          authService.adminVerifyOtp({ phone: QA_PHONE, otp: '000000' }),
        );
      }
      await assert.rejects(
        () => authService.adminVerifyOtp({ phone: QA_PHONE, otp: '000000' }),
        (err: any) => err instanceof HttpException && err.getStatus() === 429,
      );

      // Expired challenge rejected
      challenges[0].consumedAt = null;
      challenges[0].attempts = 0;
      challenges[0].expiresAt = new Date(Date.now() - 1000);
      await assert.rejects(() =>
        authService.adminVerifyOtp({ phone: QA_PHONE, otp: QA_CODE }),
      );
    },
  );

  // Unused import guard
  assert.ok(crypto.randomUUID().length > 0);
  console.log('ALL ADMIN QA OTP UNIT TESTS PASSED (6/6 SUITES)!');
}

runTests().catch((err) => {
  console.error('QA OTP UNIT TESTS FAILED:', err);
  process.exit(1);
});
