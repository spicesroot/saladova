import * as assert from 'node:assert/strict';
import * as bcrypt from 'bcryptjs';
import {
  HttpException,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AuthService } from './auth.service';
import { OtpSmsProvider } from './sms.provider';
import { computeTotpAtStep } from './totp.helper';

function createMfaHarness() {
  const adminUsers: any[] = [];
  const platformSettings = new Map<string, { key: string; value: string; description?: string }>();
  const sessions: any[] = [];
  const auditLogs: any[] = [];
  const challenges: any[] = [];

  const prismaMock: any = {
    adminUser: {
      findUnique: async ({ where }: any) => {
        const user = adminUsers.find((u) => {
          if (where.id) return u.id === where.id;
          if (where.phone) return u.phone === where.phone;
          if (where.email) return u.email === where.email;
          return false;
        });
        return user ? { ...user } : null;
      },
      update: async ({ where, data }: any) => {
        const user = adminUsers.find((u) => u.id === where.id);
        if (!user) throw new Error('AdminUser not found');
        Object.assign(user, data);
        return { ...user };
      },
    },
    platformSetting: {
      findUnique: async ({ where }: any) => {
        return platformSettings.get(where.key) ?? null;
      },
      upsert: async ({ where, update, create }: any) => {
        const existing = platformSettings.get(where.key);
        if (existing) {
          Object.assign(existing, update);
          return existing;
        }
        const row = { key: create.key, value: create.value, description: create.description };
        platformSettings.set(where.key, row);
        return row;
      },
      delete: async ({ where }: any) => {
        const existing = platformSettings.get(where.key);
        platformSettings.delete(where.key);
        return existing ?? null;
      },
    },
    adminSession: {
      create: async ({ data }: any) => {
        const row = { ...data, revokedAt: null };
        sessions.push(row);
        return row;
      },
      findUnique: async ({ where }: any) => {
        const s = sessions.find((row) => row.id === where.id);
        if (!s) return null;
        const u = adminUsers.find((usr) => usr.id === s.adminUserId);
        return { ...s, adminUser: u ? { ...u } : null };
      },
      update: async ({ where, data }: any) => {
        const s = sessions.find((row) => row.id === where.id);
        if (!s) throw new Error('Session not found');
        Object.assign(s, data);
        return s;
      },
      updateMany: async ({ where, data }: any) => {
        let count = 0;
        for (const s of sessions) {
          if (
            (!where.id || s.id === where.id) &&
            (!where.adminUserId || s.adminUserId === where.adminUserId) &&
            (where.revokedAt === undefined || s.revokedAt === where.revokedAt)
          ) {
            Object.assign(s, data);
            count++;
          }
        }
        return { count };
      },
    },
    adminOtpChallenge: {
      findFirst: async () => null,
      count: async () => 0,
      updateMany: async () => ({ count: 0 }),
      create: async ({ data }: any) => {
        challenges.push(data);
        return data;
      },
    },
    auditLog: {
      create: async ({ data }: any) => {
        auditLogs.push(data);
        return data;
      },
    },
    $transaction: async (ops: any) => {
      if (typeof ops === 'function') {
        return ops(prismaMock);
      }
      return Promise.all(ops);
    },
  };

  const jwtService = new JwtService();
  const smsProvider = new OtpSmsProvider();
  const authService = new AuthService(prismaMock, jwtService, smsProvider);

  return { authService, adminUsers, sessions, auditLogs, platformSettings };
}

async function runTests() {
  process.env.JWT_ACCESS_SECRET = 'test-access-secret-minimum-32-chars-ok';
  process.env.JWT_REFRESH_SECRET = 'test-refresh-secret-minimum-32-chars-ok';
  process.env.NODE_ENV = 'production';
  process.env.VERCEL_ENV = 'production';

  const { authService, adminUsers, sessions } = createMfaHarness();
  const passwordHash = await bcrypt.hash('StrongAdminPass#2026', 10);

  adminUsers.push({
    id: 'admin-owner-1',
    phone: '+919876540000',
    email: 'admin@saladova.com',
    fullName: 'SALADOVA Owner',
    passwordHash,
    mfaEnabled: false,
    mfaSecret: null,
    isActive: true,
    role: { name: 'Owner/Admin' },
  });

  // 1. Login before MFA enrollment -> issues direct session (mfaRequired: false, optional MFA)
  const login1 = await authService.adminPasswordLogin({
    email: 'admin@saladova.com',
    password: 'StrongAdminPass#2026',
  });
  assert.equal(login1.mfaRequired, false);
  assert.equal(login1.mfaEnrolled, false);
  assert.ok((login1 as any).tokens?.accessToken);

  // 2. Optional TOTP enrollment via authenticated AdminRbacGuard endpoint
  const setupStart = await authService.adminStartMfaEnrollment(adminUsers[0].id);
  assert.ok(setupStart.secret);
  assert.ok(setupStart.otpauthUri.startsWith('otpauth://totp/'));

  const stepNow = Math.floor(Date.now() / 1000 / 30);
  const firstCode = computeTotpAtStep(setupStart.secret, stepNow);
  const setupConfirm = await authService.adminConfirmMfaEnrollment(
    adminUsers[0].id,
    firstCode,
  );
  assert.equal(setupConfirm.success, true);
  assert.equal(setupConfirm.recoveryCodes.length, 8);
  assert.equal(adminUsers[0].mfaEnabled, true);
  assert.ok(String(adminUsers[0].mfaSecret).startsWith('v1:'));

  // 3. Invalid password rejected
  await assert.rejects(
    () =>
      authService.adminPasswordLogin({
        email: 'admin@saladova.com',
        password: 'WrongPassword!',
      }),
    UnauthorizedException,
  );

  // 4. Valid email login with MFA enrolled -> mfaRequired: true, mfaEnrolled: true
  const login2 = await authService.adminPasswordLogin({
    email: 'admin@saladova.com',
    password: 'StrongAdminPass#2026',
  });
  assert.equal(login2.mfaRequired, true);
  assert.equal(login2.mfaEnrolled, true);
  assert.ok(login2.mfaToken);

  // 5. TOTP replay prevention (reusing same stepNow code must fail)
  await assert.rejects(
    () =>
      authService.adminVerifyMfa({
        mfaToken: login2.mfaToken!,
        code: firstCode,
      }),
    UnauthorizedException,
  );

  // 6. Valid recovery code succeeds
  const nextCode = computeTotpAtStep(setupStart.secret, stepNow + 1);
  const recoveryLogin = await authService.adminVerifyMfa({
    mfaToken: login2.mfaToken!,
    code: setupConfirm.recoveryCodes[0],
  });
  assert.equal(recoveryLogin.success, true);
  assert.ok(recoveryLogin.tokens.refreshToken);

  // 7. Recovery code replay rejected (single-use)
  await assert.rejects(
    () =>
      authService.adminVerifyMfa({
        mfaToken: login2.mfaToken!,
        code: setupConfirm.recoveryCodes[0],
      }),
    UnauthorizedException,
  );

  // 8. Refresh rotation & logout revocation
  const refreshed = await authService.adminRefreshToken(
    recoveryLogin.tokens.refreshToken,
  );
  assert.ok(refreshed.tokens.accessToken);
  const sid = sessions[sessions.length - 1].id;
  await authService.adminLogout(sid, 'admin-owner-1');
  await assert.rejects(
    () => authService.adminRefreshToken(refreshed.tokens.refreshToken),
    UnauthorizedException,
  );

  // 9. Lockout after 5 failed password attempts (1 prior failure from #7 -> 4 more reach 5)
  for (let i = 0; i < 4; i++) {
    await assert.rejects(
      () =>
        authService.adminPasswordLogin({
          identifier: 'admin@saladova.com',
          password: 'BadPasswordAttempt',
        }),
      UnauthorizedException,
    );
  }
  await assert.rejects(
    () =>
      authService.adminPasswordLogin({
        identifier: 'admin@saladova.com',
        password: 'StrongAdminPass#2026',
      }),
    HttpException,
  );

  assert.ok(nextCode.length === 6);
  console.log('ALL ADMIN PASSWORD + TOTP MFA TESTS PASSED (9/9)');
}

runTests().catch((err) => {
  console.error(err);
  process.exit(1);
});
