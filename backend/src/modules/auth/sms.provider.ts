import {
  BadRequestException,
  Injectable,
  Logger,
  ServiceUnavailableException,
} from '@nestjs/common';

/**
 * Normalizes an Indian mobile number input into canonical E.164 format (`+91XXXXXXXXXX`).
 * Accepts `9876543210`, `09876543210`, `919876543210`, or `+919876543210` (with spaces/hyphens).
 */
export function normalizeIndianMobile(rawPhone: string): string {
  const digitsOnly = (rawPhone || '').replace(/\D/g, '');
  let local10 = digitsOnly;
  if (local10.length === 12 && local10.startsWith('91')) {
    local10 = local10.slice(2);
  } else if (local10.length === 11 && local10.startsWith('0')) {
    local10 = local10.slice(1);
  }

  if (!/^[6-9]\d{9}$/.test(local10)) {
    throw new BadRequestException(
      'Enter a valid 10-digit registered Indian mobile number.',
    );
  }

  return `+91${local10}`;
}

export function extractLocal10Digits(e164Phone: string): string {
  return e164Phone.replace(/^\+91/, '');
}

export interface SmsDeliveryResult {
  delivered: boolean;
  provider: 'FAST2SMS' | 'UNCONFIGURED';
  notice: string;
}

/**
 * Transactional OTP SMS provider backed by Fast2SMS when configured.
 * Never fabricates successful SMS delivery when credentials are absent.
 */
@Injectable()
export class OtpSmsProvider {
  private readonly logger = new Logger(OtpSmsProvider.name);

  private get apiKey(): string {
    const raw = (process.env.FAST2SMS_API_KEY || '').trim();
    if (!raw || raw.startsWith('your-fast2sms')) return '';
    return raw;
  }

  private get senderId(): string {
    return (process.env.FAST2SMS_SENDER_ID || 'SLDOVA').trim();
  }

  isConfigured(): boolean {
    return this.apiKey.length > 0;
  }

  async sendAdminOtpSms(
    normalizedE164Phone: string,
    otp: string,
  ): Promise<SmsDeliveryResult> {
    if (!this.isConfigured()) {
      const isProduction =
        process.env.NODE_ENV === 'production' ||
        process.env.VERCEL_ENV === 'production';
      if (isProduction) {
        this.logger.error(
          'FAST2SMS_API_KEY is missing in production; refusing to simulate Admin OTP SMS delivery.',
        );
        throw new ServiceUnavailableException(
          'SMS provider (Fast2SMS) is not configured. Configure FAST2SMS_API_KEY before signing in.',
        );
      }

      this.logger.warn(
        `[DEV ONLY - FAST2SMS UNCONFIGURED] Admin OTP challenge for ${normalizedE164Phone}: ${otp} (valid 300s)`,
      );
      return {
        delivered: false,
        provider: 'UNCONFIGURED',
        notice:
          'Fast2SMS credentials are not configured (FAST2SMS_API_KEY missing). Cryptographic dev challenge logged on local backend only.',
      };
    }

    const numbers = extractLocal10Digits(normalizedE164Phone);
    const response = await fetch('https://www.fast2sms.com/dev/bulkV2', {
      method: 'POST',
      headers: {
        authorization: this.apiKey,
        'Content-Type': 'application/json',
        accept: 'application/json',
      },
      body: JSON.stringify({
        route: 'otp',
        sender_id: this.senderId,
        variables_values: otp,
        flash: 0,
        numbers,
      }),
    });

    if (!response.ok) {
      const errBody = await response.text().catch(() => '');
      this.logger.error(
        `Fast2SMS HTTP ${response.status} delivering Admin OTP: ${errBody}`,
      );
      throw new ServiceUnavailableException(
        `Failed to dispatch OTP via Fast2SMS (HTTP ${response.status}).`,
      );
    }

    const data = (await response.json().catch(() => null)) as {
      return?: boolean;
      message?: unknown;
    } | null;

    if (!data || data.return !== true) {
      this.logger.error(
        `Fast2SMS rejected Admin OTP dispatch: ${JSON.stringify(data)}`,
      );
      throw new ServiceUnavailableException(
        'SMS gateway rejected OTP delivery. Verify FAST2SMS_API_KEY and DLT configuration.',
      );
    }

    return {
      delivered: true,
      provider: 'FAST2SMS',
      notice: 'OTP sent via Fast2SMS.',
    };
  }
}
