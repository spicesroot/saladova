import * as crypto from 'crypto';

export class TotpUtil {
  private static base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  /**
   * Generates a random Base32 encoded TOTP secret (160-bit key)
   */
  static generateSecret(length = 20): string {
    const randomBytes = crypto.randomBytes(length);
    let secret = '';
    for (let i = 0; i < randomBytes.length; i++) {
      secret += this.base32Alphabet[randomBytes[i] % 32];
    }
    return secret;
  }

  /**
   * Generates a 6-digit TOTP token for a given Base32 secret at a specific counter step
   */
  static generateToken(secret: string, timeStepWindow = 0, periodSeconds = 30): string {
    const epoch = Math.floor(Date.now() / 1000);
    const counter = Math.floor(epoch / periodSeconds) + timeStepWindow;

    const counterBuffer = Buffer.alloc(8);
    counterBuffer.writeBigInt64BE(BigInt(counter));

    const key = this.base32Decode(secret);
    const hmac = crypto.createHmac('sha1', key).update(counterBuffer).digest();

    const offset = hmac[hmac.length - 1] & 0x0f;
    const code =
      ((hmac[offset] & 0x7f) << 24) |
      ((hmac[offset + 1] & 0xff) << 16) |
      ((hmac[offset + 2] & 0xff) << 8) |
      (hmac[offset + 3] & 0xff);

    const otp = (code % 1000000).toString().padStart(6, '0');
    return otp;
  }

  /**
   * Cryptographically verifies a TOTP token against a Base32 secret with a 1-step window tolerance
   */
  static verifyToken(secret: string, token: string, window = 1): boolean {
    if (!token || token.length !== 6 || !/^\d{6}$/.test(token)) {
      return false;
    }

    const trimmedSecret = secret.replace(/\s+/g, '').toUpperCase();
    if (trimmedSecret.length < 8) {
      return false;
    }

    try {
      for (let i = -window; i <= window; i++) {
        const generated = this.generateToken(trimmedSecret, i);
        if (crypto.timingSafeEqual(Buffer.from(token), Buffer.from(generated))) {
          return true;
        }
      }
    } catch {
      return false;
    }

    return false;
  }

  private static base32Decode(input: string): Buffer {
    const cleanInput = input.toUpperCase().replace(/=+$/, '');
    let bits = 0;
    let value = 0;
    const output: number[] = [];

    for (let i = 0; i < cleanInput.length; i++) {
      const idx = this.base32Alphabet.indexOf(cleanInput[i]);
      if (idx === -1) continue;

      value = (value << 5) | idx;
      bits += 5;

      if (bits >= 8) {
        output.push((value >>> (bits - 8)) & 0xff);
        bits -= 8;
      }
    }

    return Buffer.from(output);
  }
}
