import * as assert from 'node:assert/strict';
import { BadRequestException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AuthService } from './auth.service';
import { OtpSmsProvider } from './sms.provider';

function createCustomerTestHarness() {
  const customers = new Map<string, any>();
  const smsCalls: string[] = [];

  const prismaMock: any = {
    customer: {
      findUnique: async ({ where }: any) => customers.get(where.phone) ?? null,
      create: async ({ data }: any) => {
        const created = {
          id: `cust-${customers.size + 1}`,
          phone: data.phone,
          fullName: null,
          email: null,
          wellnessGoal: data.wellnessGoal || 'EVERYDAY_WELLNESS',
          isActive: true,
          status: 'ACTIVE',
          statusReason: null,
        };
        customers.set(created.phone, created);
        return created;
      },
    },
  };

  const smsProviderMock = {
    sendAdminOtpSms: async (phone: string) => {
      smsCalls.push(phone);
      return { delivered: true, provider: 'FAST2SMS', notice: 'sent' };
    },
  } as unknown as OtpSmsProvider;

  const authService = new AuthService(
    prismaMock,
    new JwtService(),
    smsProviderMock,
  );
  return { authService, smsCalls };
}

async function runTests() {
  process.env.JWT_ACCESS_SECRET = 'test-access-secret-minimum-32-chars-ok';
  process.env.JWT_REFRESH_SECRET = 'test-refresh-secret-minimum-32-chars-ok';
  process.env.NODE_ENV = 'production';

  // 1. Test mode enabled: any valid phone & any 6-digit OTP accepted, no SMS called
  process.env.CUSTOMER_AUTH_TEST_MODE = 'true';
  const { authService, smsCalls } = createCustomerTestHarness();

  const sendRes = await authService.sendOtp({ phone: '+919876543210' });
  assert.equal(sendRes.success, true);
  assert.equal(smsCalls.length, 0);

  for (const otp of ['000000', '482910', '999999']) {
    const verifyRes = await authService.verifyOtp({
      phone: '+919876543210',
      otp,
    });
    assert.equal(verifyRes.success, true);
    assert.ok(verifyRes.tokens.accessToken);
    assert.equal(verifyRes.customer.phone, '+919876543210');
  }

  // 2. Invalid-length or non-numeric OTP rejected even in test mode
  for (const badOtp of ['12345', '1234567', '12ab56', '']) {
    await assert.rejects(
      () => authService.verifyOtp({ phone: '+919876543210', otp: badOtp }),
      BadRequestException,
    );
  }

  // 3. Invalid phone rejected
  await assert.rejects(
    () => authService.sendOtp({ phone: 'abc' }),
    BadRequestException,
  );

  // 4. Test mode disabled: normal verification without active OTP is rejected
  process.env.CUSTOMER_AUTH_TEST_MODE = 'false';
  const harnessOff = createCustomerTestHarness();
  await assert.rejects(
    () => harnessOff.authService.verifyOtp({ phone: '+919876543210', otp: '000000' }),
    BadRequestException,
  );

  assert.equal(smsCalls.length, 0);
  console.log('ALL CUSTOMER AUTH TEST MODE UNIT TESTS PASSED (4/4)');
}

runTests().catch((err) => {
  console.error(err);
  process.exit(1);
});
