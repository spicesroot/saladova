import {
  Injectable,
  UnauthorizedException,
  BadRequestException,
  ForbiddenException,
  HttpException,
  HttpStatus,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { AdminRbacGuard } from '../../common/guards/admin-rbac.guard';
import * as bcrypt from 'bcryptjs';
import * as crypto from 'crypto';
import { PrismaService } from '../prisma/prisma.service';
import { OtpSmsProvider, normalizeIndianMobile } from './sms.provider';
import { canonicalizeAdminRole } from '../../common/guards/admin-rbac.guard';
import {
  buildOtpAuthUri,
  decryptTotpSecret,
  encryptTotpSecret,
  generateRecoveryCodes,
  generateTotpSecret,
  hashRecoveryCode,
  normalizeRecoveryCode,
  verifyTotpCode,
} from './totp.helper';
import {
  SendOtpDto,
  VerifyOtpDto,
  CompleteProfileDto,
  UpdateCustomerProfileDto,
  AdminSendOtpDto,
  AdminVerifyOtpDto,
  AdminPasswordLoginDto,
  AdminMfaVerifyDto,
} from './auth.dto';

interface OtpRecord {
  code: string;
  expiresAt: number;
  attempts: number;
  lastSentAt: number;
}

@Injectable()
export class AuthService {
  private otpStore = new Map<string, OtpRecord>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly otpSmsProvider: OtpSmsProvider,
  ) {}

  /**
   * TEMPORARY TESTING ONLY: When CUSTOMER_AUTH_TEST_MODE === 'true',
   * customer sendOtp/verifyOtp accepts any valid mobile number and any 6-digit numeric OTP
   * without SMS delivery or OTP persistence. Remove/unset after Android testing.
   */
  private isCustomerTestMode(): boolean {
    return (process.env.CUSTOMER_AUTH_TEST_MODE || '').trim() === 'true';
  }

  async sendOtp(dto: SendOtpDto) {
    const phone = dto.phone.trim();
    if (!/^\+?[0-9]{7,15}$/.test(phone)) {
      throw new BadRequestException('Enter a valid mobile number.');
    }

    if (this.isCustomerTestMode()) {
      return {
        success: true,
        message: 'OTP sent successfully to registered mobile number.',
        expiresInSeconds: 120,
      };
    }

    const now = Date.now();
    const existing = this.otpStore.get(phone);

    // Cooldown check (30 seconds)
    if (existing && now - existing.lastSentAt < 30 * 1000) {
      const waitSeconds = Math.ceil((30 * 1000 - (now - existing.lastSentAt)) / 1000);
      throw new BadRequestException(`Please wait ${waitSeconds} seconds before requesting a new OTP.`);
    }

    // Generate 6-digit OTP
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = now + 120 * 1000; // 2 minutes

    this.otpStore.set(phone, {
      code: otp,
      expiresAt,
      attempts: 0,
      lastSentAt: now,
    });

    // In local development / test sprint, log OTP to console
    console.log(`[SALADOVA-OTP] Generated OTP for ${phone}: ${otp} (valid for 120s)`);

    return {
      success: true,
      message: 'OTP sent successfully to registered mobile number.',
      expiresInSeconds: 120,
      // For local testing convenience during dev:
      devOtp: process.env.NODE_ENV !== 'production' ? otp : undefined,
    };
  }

  async verifyOtp(dto: VerifyOtpDto) {
    const phone = dto.phone.trim();
    if (!/^\+?[0-9]{7,15}$/.test(phone)) {
      throw new BadRequestException('Enter a valid mobile number.');
    }
    const submittedOtp = dto.otp.trim();
    if (!/^\d{6}$/.test(submittedOtp)) {
      throw new BadRequestException('OTP must be a 6-digit numeric code.');
    }

    const isTestMode = this.isCustomerTestMode();
    if (!isTestMode) {
      const now = Date.now();
      const record = this.otpStore.get(phone);
      const isDevMode = process.env.NODE_ENV !== 'production';
      const isDevOverrideOtp = isDevMode && submittedOtp === '123456';

      if (!record && !isDevOverrideOtp) {
        throw new BadRequestException('No active OTP request found for this number. Please request a new OTP.');
      }

      if (record) {
        if (now > record.expiresAt && !isDevOverrideOtp) {
          this.otpStore.delete(phone);
          throw new BadRequestException('OTP has expired. Please request a new OTP.');
        }

        if (record.attempts >= 5) {
          this.otpStore.delete(phone);
          throw new BadRequestException('Too many invalid attempts. Please request a fresh OTP.');
        }

        if (record.code !== submittedOtp && !isDevOverrideOtp) {
          record.attempts += 1;
          throw new UnauthorizedException('Invalid OTP. Please check and try again.');
        }
      }

      // Verified: clear OTP record
      this.otpStore.delete(phone);
    }

    // Upsert customer in database
    let customer = await this.prisma.customer.findUnique({
      where: { phone },
    });

    let isNewCustomer = false;
    if (!customer) {
      customer = await this.prisma.customer.create({
        data: {
          phone,
          wellnessGoal: 'EVERYDAY_WELLNESS',
        },
      });
      isNewCustomer = true;
    }

    if (!customer.isActive || customer.status === 'BLOCKED' || customer.status === 'SUSPENDED') {
      throw new ForbiddenException(
        customer.statusReason || 'Your account is currently suspended or blocked. Please contact support.',
      );
    }

    const tokens = this.generateCustomerTokens(customer.id, customer.phone);

    return {
      success: true,
      isNewCustomer,
      isProfileComplete: Boolean(customer.fullName && customer.fullName.length > 0),
      tokens,
      customer: {
        id: customer.id,
        phone: customer.phone,
        fullName: customer.fullName,
        email: customer.email,
        wellnessGoal: customer.wellnessGoal,
      },
    };
  }

  async getCustomerProfile(customerId: string) {
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
    });

    if (!customer || !customer.isActive || customer.status === 'BLOCKED' || customer.status === 'SUSPENDED') {
      throw new UnauthorizedException('Customer session is unavailable or inactive.');
    }

    return {
      success: true,
      customer: {
        id: customer.id,
        phone: customer.phone,
        fullName: customer.fullName,
        email: customer.email,
        wellnessGoal: customer.wellnessGoal,
        status: customer.status,
        createdAt: customer.createdAt,
      },
    };
  }

  async completeProfile(customerId: string, dto: CompleteProfileDto) {
    return this.updateCustomerProfile(customerId, dto);
  }

  async updateCustomerProfile(customerId: string, dto: UpdateCustomerProfileDto) {
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
    });

    if (!customer) {
      throw new UnauthorizedException('Customer not found.');
    }

    const nextFullName =
      dto.fullName !== undefined ? dto.fullName.trim() : customer.fullName;
    if (dto.fullName !== undefined && nextFullName.length === 0) {
      throw new BadRequestException('Full name cannot be empty.');
    }

    let nextEmail = customer.email;
    if (dto.email !== undefined) {
      nextEmail = dto.email ? dto.email.trim().toLowerCase() : null;
    }

    const updated = await this.prisma.customer.update({
      where: { id: customerId },
      data: {
        fullName: nextFullName,
        email: nextEmail,
        wellnessGoal: (dto.wellnessGoal as any) || customer.wellnessGoal,
      },
    });

    return {
      success: true,
      message: 'Profile updated successfully.',
      customer: {
        id: updated.id,
        phone: updated.phone,
        fullName: updated.fullName,
        email: updated.email,
        wellnessGoal: updated.wellnessGoal,
        status: updated.status,
        createdAt: updated.createdAt,
      },
    };
  }

  async logoutCustomer(customerId: string) {
    const customer = await this.prisma.customer.findUnique({
      where: { id: customerId },
      select: { id: true },
    });
    if (!customer) {
      throw new UnauthorizedException('Customer session not found.');
    }
    return {
      success: true,
      message: 'Logged out successfully.',
    };
  }

  async refreshCustomerToken(refreshToken: string) {
    try {
      const payload = this.jwtService.verify(refreshToken, {
        secret: process.env.JWT_REFRESH_SECRET || 'saladova-refresh-secret-2026',
      });

      if (payload.type !== 'customer_refresh') {
        throw new UnauthorizedException('Invalid token type.');
      }

      const customer = await this.prisma.customer.findUnique({
        where: { id: payload.sub },
      });

      if (!customer || !customer.isActive) {
        throw new ForbiddenException('Account is inactive or disabled.');
      }

      return this.generateCustomerTokens(customer.id, customer.phone);
    } catch {
      throw new UnauthorizedException('Invalid or expired refresh token.');
    }
  }

  private static readonly ADMIN_OTP_EXPIRY_SECONDS = 300;
  private static readonly ADMIN_OTP_COOLDOWN_SECONDS = 30;
  private static readonly ADMIN_OTP_WINDOW_MINUTES = 15;
  private static readonly ADMIN_OTP_MAX_REQUESTS_IN_WINDOW = 5;
  private static readonly ADMIN_OTP_MAX_ATTEMPTS = 5;
  private static readonly ADMIN_ACCESS_EXPIRES_SECONDS = 900; // 15 minutes
  private static readonly ADMIN_REFRESH_EXPIRES_DAYS = 7;

  private getJwtSecrets(): { accessSecret: string; refreshSecret: string } {
    const accessSecret = process.env.JWT_ACCESS_SECRET;
    const refreshSecret = process.env.JWT_REFRESH_SECRET;
    if ((!accessSecret || !refreshSecret) && process.env.NODE_ENV === 'production') {
      throw new Error(
        'FATAL SECURITY ERROR: JWT secrets must be explicitly provided in production environment.',
      );
    }
    return {
      accessSecret: accessSecret || 'saladova-access-secret-2026',
      refreshSecret: refreshSecret || 'saladova-refresh-secret-2026',
    };
  }

  private hashAdminOtp(challengeId: string, otp: string): string {
    const { accessSecret } = this.getJwtSecrets();
    return crypto
      .createHmac('sha256', accessSecret)
      .update(`${challengeId}:${otp}`)
      .digest('hex');
  }

  private verifyAdminOtpHash(challengeId: string, otp: string, storedHash: string): boolean {
    const computed = this.hashAdminOtp(challengeId, otp);
    const a = Buffer.from(computed, 'hex');
    const b = Buffer.from(storedHash, 'hex');
    return a.length === b.length && crypto.timingSafeEqual(a, b);
  }

  private hashRefreshToken(token: string): string {
    const { refreshSecret } = this.getJwtSecrets();
    return crypto.createHmac('sha256', refreshSecret).update(token).digest('hex');
  }

  private verifyRefreshTokenHash(token: string, storedHash: string): boolean {
    const computed = this.hashRefreshToken(token);
    const a = Buffer.from(computed, 'hex');
    const b = Buffer.from(storedHash, 'hex');
    return a.length === b.length && crypto.timingSafeEqual(a, b);
  }

  /**
   * Resolves the configured Preview-only Admin QA OTP if and only if:
   * - VERCEL_ENV is strictly 'preview' (never 'production' or unset)
   * - ADMIN_OTP_QA_MODE is strictly 'true'
   * - Normalized requested phone matches normalized ADMIN_OTP_QA_PHONE
   * - ADMIN_OTP_QA_CODE is a valid 6-digit numeric string
   */
  private resolveAdminQaOtp(normalizedPhone: string): string | null {
    if (process.env.VERCEL_ENV === 'production') return null;
    if (process.env.VERCEL_ENV !== 'preview') return null;
    if (process.env.ADMIN_OTP_QA_MODE !== 'true') return null;

    const rawQaPhone = (process.env.ADMIN_OTP_QA_PHONE || '').trim();
    if (!rawQaPhone) return null;

    let normalizedQaPhone: string;
    try {
      normalizedQaPhone = normalizeIndianMobile(rawQaPhone);
    } catch {
      return null;
    }

    if (normalizedQaPhone !== normalizedPhone) return null;

    const qaCode = (process.env.ADMIN_OTP_QA_CODE || '').trim();
    if (!/^\d{6}$/.test(qaCode)) return null;

    return qaCode;
  }

  async adminSendOtp(dto: AdminSendOtpDto, ipAddress?: string) {
    const phone = normalizeIndianMobile(dto.phone);

    const admin = await this.prisma.adminUser.findUnique({
      where: { phone },
      include: { role: true },
    });

    if (!admin) {
      throw new ForbiddenException(
        'This mobile number is not registered for SALADOVA Admin access.',
      );
    }

    if (!admin.isActive) {
      throw new ForbiddenException(
        'This Admin account has been deactivated. Contact Owner/Admin.',
      );
    }

    const now = new Date();
    const recentChallenge = await this.prisma.adminOtpChallenge.findFirst({
      where: {
        adminUserId: admin.id,
        consumedAt: null,
      },
      orderBy: { createdAt: 'desc' },
    });

    if (recentChallenge) {
      const elapsedMs = now.getTime() - recentChallenge.lastSentAt.getTime();
      const cooldownMs = AuthService.ADMIN_OTP_COOLDOWN_SECONDS * 1000;
      if (elapsedMs < cooldownMs) {
        const waitSeconds = Math.ceil((cooldownMs - elapsedMs) / 1000);
        throw new HttpException(
          `Please wait ${waitSeconds} seconds before requesting a new OTP.`,
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
    }

    const windowStart = new Date(
      now.getTime() - AuthService.ADMIN_OTP_WINDOW_MINUTES * 60 * 1000,
    );
    const requestCountInWindow = await this.prisma.adminOtpChallenge.count({
      where: {
        phone,
        createdAt: { gte: windowStart },
      },
    });
    if (requestCountInWindow >= AuthService.ADMIN_OTP_MAX_REQUESTS_IN_WINDOW) {
      throw new HttpException(
        `Too many OTP requests for this number. Please try again after ${AuthService.ADMIN_OTP_WINDOW_MINUTES} minutes.`,
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    const qaOtp = this.resolveAdminQaOtp(phone);
    const isQaMode = qaOtp !== null;
    const otp = isQaMode ? qaOtp : crypto.randomInt(100000, 1000000).toString();
    const challengeId = crypto.randomUUID();
    const otpHash = this.hashAdminOtp(challengeId, otp);
    const expiresAt = new Date(
      now.getTime() + AuthService.ADMIN_OTP_EXPIRY_SECONDS * 1000,
    );

    await this.prisma.$transaction([
      this.prisma.adminOtpChallenge.updateMany({
        where: { adminUserId: admin.id, consumedAt: null },
        data: { consumedAt: now },
      }),
      this.prisma.adminOtpChallenge.create({
        data: {
          id: challengeId,
          adminUserId: admin.id,
          phone,
          otpHash,
          attempts: 0,
          maxAttempts: AuthService.ADMIN_OTP_MAX_ATTEMPTS,
          resendCount: requestCountInWindow + 1,
          lastSentAt: now,
          expiresAt,
          requestIp: ipAddress || null,
        },
      }),
    ]);

    if (isQaMode) {
      return {
        success: true,
        phone,
        expiresInSeconds: AuthService.ADMIN_OTP_EXPIRY_SECONDS,
        cooldownSeconds: AuthService.ADMIN_OTP_COOLDOWN_SECONDS,
        smsDelivered: false,
        smsProvider: 'QA_PREVIEW',
        message: 'Preview QA OTP challenge created. Enter the configured QA code.',
        devOtp: undefined,
      };
    }

    try {
      const smsResult = await this.otpSmsProvider.sendAdminOtpSms(phone, otp);
      return {
        success: true,
        phone,
        expiresInSeconds: AuthService.ADMIN_OTP_EXPIRY_SECONDS,
        cooldownSeconds: AuthService.ADMIN_OTP_COOLDOWN_SECONDS,
        smsDelivered: smsResult.delivered,
        smsProvider: smsResult.provider,
        message: smsResult.notice,
        devOtp:
          !smsResult.delivered &&
          process.env.NODE_ENV !== 'production' &&
          process.env.VERCEL_ENV !== 'production'
            ? otp
            : undefined,
      };
    } catch (err) {
      await this.prisma.adminOtpChallenge
        .update({
          where: { id: challengeId },
          data: { consumedAt: new Date() },
        })
        .catch(() => undefined);
      throw err;
    }
  }

  async adminVerifyOtp(dto: AdminVerifyOtpDto, ipAddress?: string, userAgent?: string) {
    const phone = normalizeIndianMobile(dto.phone);
    const submittedOtp = (dto.otp || '').trim();
    if (!/^\d{6}$/.test(submittedOtp)) {
      throw new BadRequestException('OTP must be a valid 6-digit code.');
    }

    const admin = await this.prisma.adminUser.findUnique({
      where: { phone },
      include: { role: true },
    });

    if (!admin) {
      throw new ForbiddenException(
        'This mobile number is not registered for SALADOVA Admin access.',
      );
    }

    if (!admin.isActive) {
      throw new ForbiddenException(
        'This Admin account has been deactivated. Contact Owner/Admin.',
      );
    }

    const now = new Date();
    const challenge = await this.prisma.adminOtpChallenge.findFirst({
      where: {
        adminUserId: admin.id,
        consumedAt: null,
      },
      orderBy: { createdAt: 'desc' },
    });

    if (!challenge) {
      throw new UnauthorizedException(
        'No active OTP challenge found. Please request a fresh OTP.',
      );
    }

    if (challenge.expiresAt.getTime() <= now.getTime()) {
      await this.prisma.adminOtpChallenge.update({
        where: { id: challenge.id },
        data: { consumedAt: now },
      });
      throw new UnauthorizedException('OTP has expired. Please request a new OTP.');
    }

    if (challenge.attempts >= challenge.maxAttempts) {
      await this.prisma.adminOtpChallenge.update({
        where: { id: challenge.id },
        data: { consumedAt: now },
      });
      throw new HttpException(
        'Too many invalid verification attempts. Please request a new OTP.',
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    const isMatch = this.verifyAdminOtpHash(
      challenge.id,
      submittedOtp,
      challenge.otpHash,
    );

    if (!isMatch) {
      const nextAttempts = challenge.attempts + 1;
      const exhausted = nextAttempts >= challenge.maxAttempts;
      await this.prisma.adminOtpChallenge.update({
        where: { id: challenge.id },
        data: {
          attempts: nextAttempts,
          ...(exhausted ? { consumedAt: now } : {}),
        },
      });
      if (exhausted) {
        throw new HttpException(
          'Maximum OTP attempts reached. Request a new OTP to continue.',
          HttpStatus.TOO_MANY_REQUESTS,
        );
      }
      throw new UnauthorizedException(
        `Invalid OTP. ${challenge.maxAttempts - nextAttempts} attempt(s) remaining.`,
      );
    }

    const sessionId = crypto.randomUUID();
    const canonicalRole = canonicalizeAdminRole(admin.role.name);
    const tokens = this.generateAdminTokens(
      admin.id,
      sessionId,
      phone,
      canonicalRole,
    );
    const refreshTokenHash = this.hashRefreshToken(tokens.refreshToken);
    const sessionExpiry = new Date(
      now.getTime() + AuthService.ADMIN_REFRESH_EXPIRES_DAYS * 24 * 60 * 60 * 1000,
    );

    await this.prisma.$transaction(async (tx) => {
      const marked = await tx.adminOtpChallenge.updateMany({
        where: { id: challenge.id, consumedAt: null },
        data: { consumedAt: now },
      });
      if (marked.count !== 1) {
        throw new UnauthorizedException('OTP has already been used. Request a new OTP.');
      }

      await tx.adminSession.create({
        data: {
          id: sessionId,
          adminUserId: admin.id,
          refreshTokenHash,
          userAgent: userAgent?.slice(0, 500) || null,
          ipAddress: ipAddress || null,
          expiresAt: sessionExpiry,
          lastUsedAt: now,
        },
      });

      await tx.auditLog.create({
        data: {
          adminUserId: admin.id,
          action: 'ADMIN_OTP_LOGIN',
          resourceType: 'ADMIN_SESSION',
          resourceId: sessionId,
          diffJson: { phone, role: canonicalRole },
          ipAddress: ipAddress || null,
        },
      });
    });

    return {
      success: true,
      tokens,
      admin: {
        id: admin.id,
        phone,
        email: admin.email,
        fullName: admin.fullName,
        role: canonicalRole,
        rawRole: admin.role.name,
        isActive: admin.isActive,
      },
    };
  }

  async adminRefreshToken(refreshToken: string) {
    const { refreshSecret } = this.getJwtSecrets();
    let payload: any;
    try {
      payload = this.jwtService.verify(refreshToken, {
        secret: refreshSecret,
      });
    } catch {
      throw new UnauthorizedException('Invalid or expired Admin refresh token.');
    }

    if (payload.type !== 'admin_refresh' || !payload.sid || !payload.sub) {
      throw new UnauthorizedException('Invalid Admin refresh token type.');
    }

    const session = await this.prisma.adminSession.findUnique({
      where: { id: String(payload.sid) },
      include: {
        adminUser: {
          include: { role: true },
        },
      },
    });

    const now = new Date();
    if (
      !session ||
      session.revokedAt !== null ||
      session.expiresAt.getTime() <= now.getTime() ||
      session.adminUserId !== String(payload.sub)
    ) {
      throw new UnauthorizedException('Admin session revoked or expired.');
    }

    if (!this.verifyRefreshTokenHash(refreshToken, session.refreshTokenHash)) {
      await this.prisma.adminSession.update({
        where: { id: session.id },
        data: { revokedAt: now },
      });
      throw new UnauthorizedException('Refresh token mismatch. Session revoked.');
    }

    const admin = session.adminUser;
    if (!admin || !admin.isActive || (!admin.phone && !admin.email)) {
      throw new ForbiddenException('Admin account is inactive or disabled.');
    }

    const canonicalRole = canonicalizeAdminRole(admin.role.name);
    const tokens = this.generateAdminTokens(
      admin.id,
      session.id,
      admin.phone ?? admin.email ?? admin.id,
      canonicalRole,
    );

    await this.prisma.adminSession.update({
      where: { id: session.id },
      data: {
        refreshTokenHash: this.hashRefreshToken(tokens.refreshToken),
        lastUsedAt: now,
      },
    });

    return {
      success: true,
      tokens,
      admin: {
        id: admin.id,
        phone: admin.phone,
        email: admin.email,
        fullName: admin.fullName,
        role: canonicalRole,
        rawRole: admin.role.name,
        isActive: admin.isActive,
        mfaEnabled: admin.mfaEnabled,
      },
    };
  }

  async adminLogout(sessionId: string, adminUserId: string, ipAddress?: string) {
    const now = new Date();
    AdminRbacGuard.invalidateSession(sessionId);
    await this.prisma.$transaction([
      this.prisma.adminSession.updateMany({
        where: { id: sessionId, adminUserId, revokedAt: null },
        data: { revokedAt: now },
      }),
      this.prisma.auditLog.create({
        data: {
          adminUserId,
          action: 'ADMIN_LOGOUT',
          resourceType: 'ADMIN_SESSION',
          resourceId: sessionId,
          ipAddress: ipAddress || null,
        },
      }),
    ]);

    return {
      success: true,
      message: 'Admin session logged out successfully.',
    };
  }

  async getAdminProfile(adminUserId: string) {
    const admin = await this.prisma.adminUser.findUnique({
      where: { id: adminUserId },
      include: { role: true },
    });
    if (!admin || !admin.isActive) {
      throw new ForbiddenException('Admin account is inactive or unavailable.');
    }
    const canonicalRole = canonicalizeAdminRole(admin.role.name);
    return {
      success: true,
      admin: {
        id: admin.id,
        phone: admin.phone,
        email: admin.email,
        fullName: admin.fullName,
        role: canonicalRole,
        rawRole: admin.role.name,
        isActive: admin.isActive,
        mfaEnabled: admin.mfaEnabled,
      },
    };
  }

  // ---------------------------------------------------------------------------
  // ADMIN PASSWORD + TOTP MFA AUTHENTICATION
  // ---------------------------------------------------------------------------

  private static readonly ADMIN_MAX_FAILED_LOGINS = 5;
  private static readonly ADMIN_LOCKOUT_MINUTES = 15;

  private adminSecuritySettingKey(adminUserId: string): string {
    return `admin_mfa_security:${adminUserId}`;
  }

  private adminPendingMfaKey(adminUserId: string): string {
    return `admin_mfa_pending:${adminUserId}`;
  }

  private async getAdminMfaSecurityState(adminUserId: string): Promise<{
    failedAttempts: number;
    lockedUntil: string | null;
    lastTotpStep: number;
    recoveryHashes: string[];
  }> {
    const row = await this.prisma.platformSetting.findUnique({
      where: { key: this.adminSecuritySettingKey(adminUserId) },
    });
    if (!row) {
      return {
        failedAttempts: 0,
        lockedUntil: null,
        lastTotpStep: -1,
        recoveryHashes: [],
      };
    }
    try {
      const parsed = JSON.parse(row.value);
      return {
        failedAttempts: Number(parsed.failedAttempts ?? 0),
        lockedUntil: parsed.lockedUntil ?? null,
        lastTotpStep: Number(parsed.lastTotpStep ?? -1),
        recoveryHashes: Array.isArray(parsed.recoveryHashes)
          ? parsed.recoveryHashes.map(String)
          : [],
      };
    } catch {
      return {
        failedAttempts: 0,
        lockedUntil: null,
        lastTotpStep: -1,
        recoveryHashes: [],
      };
    }
  }

  private async saveAdminMfaSecurityState(
    adminUserId: string,
    state: {
      failedAttempts: number;
      lockedUntil: string | null;
      lastTotpStep: number;
      recoveryHashes: string[];
    },
  ): Promise<void> {
    await this.prisma.platformSetting.upsert({
      where: { key: this.adminSecuritySettingKey(adminUserId) },
      update: { value: JSON.stringify(state) },
      create: {
        key: this.adminSecuritySettingKey(adminUserId),
        value: JSON.stringify(state),
        description: 'Admin MFA security state (lockout, replay step, hashed recovery codes)',
      },
    });
  }

  private assertNotLockedOut(state: {
    lockedUntil: string | null;
  }): void {
    if (!state.lockedUntil) return;
    const untilMs = new Date(state.lockedUntil).getTime();
    const nowMs = Date.now();
    if (Number.isFinite(untilMs) && untilMs > nowMs) {
      const waitMins = Math.max(1, Math.ceil((untilMs - nowMs) / 60000));
      throw new HttpException(
        `Account temporarily locked due to repeated failed attempts. Try again in ${waitMins} minute(s).`,
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
  }

  private async recordAdminLoginFailure(
    adminUserId: string,
    action: string,
    ipAddress?: string,
  ): Promise<void> {
    const state = await this.getAdminMfaSecurityState(adminUserId);
    const nextAttempts = state.failedAttempts + 1;
    const lockedUntil =
      nextAttempts >= AuthService.ADMIN_MAX_FAILED_LOGINS
        ? new Date(
            Date.now() + AuthService.ADMIN_LOCKOUT_MINUTES * 60 * 1000,
          ).toISOString()
        : null;
    await this.saveAdminMfaSecurityState(adminUserId, {
      ...state,
      failedAttempts: lockedUntil ? 0 : nextAttempts,
      lockedUntil,
    });
    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action,
        resourceType: 'ADMIN_USER',
        resourceId: adminUserId,
        diffJson: { failedAttempts: nextAttempts, locked: Boolean(lockedUntil) },
        ipAddress: ipAddress || null,
      },
    });
  }

  private async findAdminByIdentifier(identifier: string) {
    const trimmed = (identifier || '').trim();
    if (!trimmed) {
      throw new BadRequestException('Enter your registered Admin email or mobile number.');
    }
    if (trimmed.includes('@')) {
      return this.prisma.adminUser.findUnique({
        where: { email: trimmed.toLowerCase() },
        include: { role: true },
      });
    }
    const normalizedPhone = normalizeIndianMobile(trimmed);
    return this.prisma.adminUser.findUnique({
      where: { phone: normalizedPhone },
      include: { role: true },
    });
  }

  private async issueAdminSessionForUser(params: {
    admin: any;
    action: string;
    ipAddress?: string;
    userAgent?: string;
  }) {
    const { admin, action, ipAddress, userAgent } = params;
    const now = new Date();
    const sessionId = crypto.randomUUID();
    const canonicalRole = canonicalizeAdminRole(admin.role.name);
    const subjectIdentity = admin.phone ?? admin.email ?? admin.id;
    const tokens = this.generateAdminTokens(
      admin.id,
      sessionId,
      subjectIdentity,
      canonicalRole,
    );
    const refreshTokenHash = this.hashRefreshToken(tokens.refreshToken);
    const sessionExpiry = new Date(
      now.getTime() +
        AuthService.ADMIN_REFRESH_EXPIRES_DAYS * 24 * 60 * 60 * 1000,
    );

    await Promise.all([
      this.prisma.adminSession.create({
        data: {
          id: sessionId,
          adminUserId: admin.id,
          refreshTokenHash,
          userAgent: userAgent?.slice(0, 500) || null,
          ipAddress: ipAddress || null,
          expiresAt: sessionExpiry,
          lastUsedAt: now,
        },
      }),
      this.prisma.auditLog.create({
        data: {
          adminUserId: admin.id,
          action,
          resourceType: 'ADMIN_SESSION',
          resourceId: sessionId,
          diffJson: { role: canonicalRole },
          ipAddress: ipAddress || null,
        },
      }),
    ]);

    return {
      success: true,
      tokens,
      admin: {
        id: admin.id,
        phone: admin.phone,
        email: admin.email,
        fullName: admin.fullName,
        role: canonicalRole,
        rawRole: admin.role.name,
        isActive: admin.isActive,
        mfaEnabled: admin.mfaEnabled,
      },
    };
  }

  async adminPasswordLogin(
    dto: AdminPasswordLoginDto,
    ipAddress?: string,
    userAgent?: string,
  ) {
    const rawIdentifier = (dto.email || dto.identifier || '').trim();
    if (!rawIdentifier || !rawIdentifier.includes('@')) {
      throw new BadRequestException('Enter your registered Admin email address.');
    }
    const admin = await this.findAdminByIdentifier(rawIdentifier);
    if (!admin) {
      throw new UnauthorizedException('Invalid Admin credentials.');
    }
    if (!admin.isActive) {
      throw new ForbiddenException(
        'This Admin account has been deactivated. Contact Owner/Admin.',
      );
    }

    const security = await this.getAdminMfaSecurityState(admin.id);
    this.assertNotLockedOut(security);

    if (!admin.passwordHash) {
      throw new ForbiddenException(
        'Password login is not yet configured for this Admin account.',
      );
    }

    const passwordValid = await bcrypt.compare(dto.password, admin.passwordHash);
    if (!passwordValid) {
      await this.recordAdminLoginFailure(
        admin.id,
        'ADMIN_PASSWORD_LOGIN_FAILED',
        ipAddress,
      );
      throw new UnauthorizedException('Invalid Admin credentials.');
    }

    const resetLockoutPromise =
      security.failedAttempts > 0 || security.lockedUntil !== null
        ? this.saveAdminMfaSecurityState(admin.id, {
            ...security,
            failedAttempts: 0,
            lockedUntil: null,
          })
        : Promise.resolve();

    const isMfaReady = Boolean(admin.mfaEnabled && admin.mfaSecret);
    if (!isMfaReady) {
      const [, session] = await Promise.all([
        resetLockoutPromise,
        this.issueAdminSessionForUser({
          admin,
          action: 'ADMIN_EMAIL_PASSWORD_LOGIN',
          ipAddress,
          userAgent,
        }),
      ]);
      return {
        ...session,
        mfaRequired: false,
        mfaEnrolled: false,
      };
    }

    await resetLockoutPromise;

    const { accessSecret } = this.getJwtSecrets();
    const mfaToken = this.jwtService.sign(
      { sub: admin.id, type: 'admin_mfa_challenge', jti: crypto.randomUUID() },
      { secret: accessSecret, expiresIn: '5m' },
    );

    return {
      success: true,
      mfaRequired: true,
      mfaEnrolled: true,
      mfaToken,
      expiresInSeconds: 300,
      admin: {
        id: admin.id,
        phone: admin.phone,
        email: admin.email,
        fullName: admin.fullName,
        mfaEnabled: true,
      },
    };
  }

  private verifyMfaJwt(
    mfaToken: string,
    expectedType: 'admin_mfa_challenge' | 'admin_mfa_setup',
  ): string {
    const { accessSecret } = this.getJwtSecrets();
    let payload: any;
    try {
      payload = this.jwtService.verify(mfaToken, { secret: accessSecret });
    } catch {
      throw new UnauthorizedException('MFA session expired. Please sign in again.');
    }
    if (payload?.type !== expectedType || !payload?.sub) {
      throw new UnauthorizedException('Invalid MFA token.');
    }
    return String(payload.sub);
  }

  async adminVerifyMfa(
    dto: AdminMfaVerifyDto,
    ipAddress?: string,
    userAgent?: string,
  ) {
    const adminId = this.verifyMfaJwt(dto.mfaToken, 'admin_mfa_challenge');
    const admin = await this.prisma.adminUser.findUnique({
      where: { id: adminId },
      include: { role: true },
    });
    if (!admin || !admin.isActive || !admin.mfaEnabled || !admin.mfaSecret) {
      throw new ForbiddenException('Admin MFA is not enabled or account is inactive.');
    }

    const security = await this.getAdminMfaSecurityState(admin.id);
    this.assertNotLockedOut(security);

    const { accessSecret } = this.getJwtSecrets();
    const trimmedCode = (dto.code || '').trim();
    const isSixDigit = /^\d{6}$/.test(trimmedCode);

    if (isSixDigit) {
      const secretBase32 = decryptTotpSecret(admin.mfaSecret, accessSecret);
      const totpResult = verifyTotpCode(secretBase32, trimmedCode, 1);
      if (!totpResult.valid || totpResult.step === null) {
        await this.recordAdminLoginFailure(
          admin.id,
          'ADMIN_MFA_VERIFY_FAILED',
          ipAddress,
        );
        throw new UnauthorizedException('Invalid authenticator code.');
      }
      if (totpResult.step <= security.lastTotpStep) {
        throw new UnauthorizedException(
          'This authenticator code has already been used. Wait for the next 30-second code.',
        );
      }
      await this.saveAdminMfaSecurityState(admin.id, {
        ...security,
        failedAttempts: 0,
        lockedUntil: null,
        lastTotpStep: totpResult.step,
      });
      return this.issueAdminSessionForUser({
        admin,
        action: 'ADMIN_PASSWORD_TOTP_LOGIN',
        ipAddress,
        userAgent,
      });
    }

    const normalizedRec = normalizeRecoveryCode(trimmedCode);
    if (normalizedRec.length < 8) {
      await this.recordAdminLoginFailure(
        admin.id,
        'ADMIN_MFA_VERIFY_FAILED',
        ipAddress,
      );
      throw new UnauthorizedException('Enter a valid 6-digit TOTP or recovery code.');
    }

    const candidateHash = hashRecoveryCode(normalizedRec, accessSecret);
    const matchIndex = security.recoveryHashes.indexOf(candidateHash);
    if (matchIndex === -1) {
      await this.recordAdminLoginFailure(
        admin.id,
        'ADMIN_RECOVERY_CODE_FAILED',
        ipAddress,
      );
      throw new UnauthorizedException('Invalid recovery code.');
    }

    const remainingHashes = [...security.recoveryHashes];
    remainingHashes.splice(matchIndex, 1);
    await this.saveAdminMfaSecurityState(admin.id, {
      ...security,
      failedAttempts: 0,
      lockedUntil: null,
      recoveryHashes: remainingHashes,
    });

    return this.issueAdminSessionForUser({
      admin,
      action: 'ADMIN_RECOVERY_CODE_LOGIN',
      ipAddress,
      userAgent,
    });
  }

  async adminStartMfaSetup(mfaToken: string) {
    const adminId = this.verifyMfaJwt(mfaToken, 'admin_mfa_setup');
    return this.adminStartMfaEnrollment(adminId);
  }

  async adminStartMfaEnrollment(adminUserId: string) {
    const admin = await this.prisma.adminUser.findUnique({
      where: { id: adminUserId },
    });
    if (!admin || !admin.isActive) {
      throw new ForbiddenException('Admin account is inactive or unavailable.');
    }

    const { accessSecret } = this.getJwtSecrets();
    const secretBase32 = generateTotpSecret(20);
    const encryptedPending = encryptTotpSecret(secretBase32, accessSecret);
    const accountName = admin.email || admin.phone || admin.fullName;
    const otpauthUri = buildOtpAuthUri({
      secret: secretBase32,
      issuer: 'SALADOVA Admin',
      accountName,
    });

    await this.prisma.platformSetting.upsert({
      where: { key: this.adminPendingMfaKey(admin.id) },
      update: { value: encryptedPending },
      create: {
        key: this.adminPendingMfaKey(admin.id),
        value: encryptedPending,
        description: 'Encrypted pending TOTP secret prior to enrollment confirmation',
      },
    });

    return {
      success: true,
      secret: secretBase32,
      otpauthUri,
      issuer: 'SALADOVA Admin',
      accountName,
    };
  }

  async adminConfirmMfaSetup(
    mfaToken: string,
    code: string,
    ipAddress?: string,
    userAgent?: string,
  ) {
    const adminId = this.verifyMfaJwt(mfaToken, 'admin_mfa_setup');
    const enrollResult = await this.adminConfirmMfaEnrollment(
      adminId,
      code,
      ipAddress,
    );
    const admin = await this.prisma.adminUser.findUnique({
      where: { id: adminId },
      include: { role: true },
    });
    const sessionResult = await this.issueAdminSessionForUser({
      admin,
      action: 'ADMIN_MFA_SETUP_AND_LOGIN',
      ipAddress,
      userAgent,
    });
    return {
      ...sessionResult,
      recoveryCodes: enrollResult.recoveryCodes,
    };
  }

  async adminConfirmMfaEnrollment(
    adminUserId: string,
    code: string,
    ipAddress?: string,
  ) {
    const admin = await this.prisma.adminUser.findUnique({
      where: { id: adminUserId },
    });
    if (!admin || !admin.isActive) {
      throw new ForbiddenException('Admin account is inactive or unavailable.');
    }

    const pendingRow = await this.prisma.platformSetting.findUnique({
      where: { key: this.adminPendingMfaKey(admin.id) },
    });
    if (!pendingRow) {
      throw new BadRequestException(
        'No pending MFA enrollment found. Start enrollment first.',
      );
    }

    const { accessSecret } = this.getJwtSecrets();
    const secretBase32 = decryptTotpSecret(pendingRow.value, accessSecret);
    const totpResult = verifyTotpCode(secretBase32, code, 1);
    if (!totpResult.valid || totpResult.step === null) {
      throw new UnauthorizedException(
        'Invalid authenticator code. Check your device time and try again.',
      );
    }

    const encryptedSecret = encryptTotpSecret(secretBase32, accessSecret);
    const recoveryCodes = generateRecoveryCodes(8);
    const recoveryHashes = recoveryCodes.map((rc) =>
      hashRecoveryCode(rc, accessSecret),
    );
    const currentState = await this.getAdminMfaSecurityState(admin.id);

    await this.prisma.$transaction([
      this.prisma.adminUser.update({
        where: { id: admin.id },
        data: {
          mfaEnabled: true,
          mfaSecret: encryptedSecret,
        },
      }),
      this.prisma.platformSetting.upsert({
        where: { key: this.adminSecuritySettingKey(admin.id) },
        update: {
          value: JSON.stringify({
            ...currentState,
            failedAttempts: 0,
            lockedUntil: null,
            lastTotpStep: totpResult.step,
            recoveryHashes,
          }),
        },
        create: {
          key: this.adminSecuritySettingKey(admin.id),
          value: JSON.stringify({
            failedAttempts: 0,
            lockedUntil: null,
            lastTotpStep: totpResult.step,
            recoveryHashes,
          }),
          description: 'Admin MFA security state',
        },
      }),
      this.prisma.platformSetting.delete({
        where: { key: this.adminPendingMfaKey(admin.id) },
      }),
      this.prisma.auditLog.create({
        data: {
          adminUserId: admin.id,
          action: 'ADMIN_MFA_ENROLLED',
          resourceType: 'ADMIN_USER',
          resourceId: admin.id,
          ipAddress: ipAddress || null,
        },
      }),
    ]);

    return {
      success: true,
      mfaEnabled: true,
      recoveryCodes,
    };
  }

  private generateCustomerTokens(customerId: string, phone: string) {
    const { accessSecret, refreshSecret } = this.getJwtSecrets();

    const accessToken = this.jwtService.sign(
      { sub: customerId, phone, role: 'CUSTOMER', type: 'customer_access' },
      { secret: accessSecret, expiresIn: '15m' },
    );

    const refreshToken = this.jwtService.sign(
      { sub: customerId, phone, type: 'customer_refresh' },
      { secret: refreshSecret, expiresIn: '30d' },
    );

    return { accessToken, refreshToken, expiresIn: 900 };
  }

  private generateAdminTokens(
    adminId: string,
    sessionId: string,
    phone: string,
    roleName: string,
  ) {
    const { accessSecret, refreshSecret } = this.getJwtSecrets();

    const accessToken = this.jwtService.sign(
      {
        sub: adminId,
        sid: sessionId,
        phone,
        role: roleName,
        type: 'admin_access',
      },
      { secret: accessSecret, expiresIn: '15m' },
    );

    const refreshToken = this.jwtService.sign(
      {
        sub: adminId,
        sid: sessionId,
        phone,
        type: 'admin_refresh',
      },
      { secret: refreshSecret, expiresIn: `${AuthService.ADMIN_REFRESH_EXPIRES_DAYS}d` },
    );

    return {
      accessToken,
      refreshToken,
      expiresIn: AuthService.ADMIN_ACCESS_EXPIRES_SECONDS,
    };
  }
}
