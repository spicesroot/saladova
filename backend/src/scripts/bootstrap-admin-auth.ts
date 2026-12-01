import * as bcrypt from 'bcryptjs';
import * as readline from 'node:readline';
import { PrismaClient } from '@prisma/client';
import { normalizeIndianMobile } from '../modules/auth/sms.provider';

function promptHidden(question: string): Promise<string> {
  return new Promise((resolve) => {
    const rl = readline.createInterface({
      input: process.stdin,
      output: process.stdout,
      terminal: true,
    });
    const stdin = process.stdin;
    const onData = (char: Buffer) => {
      const str = char.toString('utf8');
      if (str === '\r' || str === '\n' || str === '\u0004') {
        stdin.removeListener('data', onData);
      } else {
        process.stdout.write('\x1B[2K\x1B[200D' + question);
      }
    };
    process.stdout.write(question);
    stdin.on('data', onData);
    rl.question('', (answer) => {
      rl.close();
      process.stdout.write('\n');
      resolve(answer);
    });
  });
}

function promptVisible(question: string): Promise<string> {
  return new Promise((resolve) => {
    const rl = readline.createInterface({
      input: process.stdin,
      output: process.stdout,
    });
    rl.question(question, (answer) => {
      rl.close();
      resolve(answer.trim());
    });
  });
}

async function main() {
  const args = process.argv.slice(2);
  const identifierArgIdx = args.indexOf('--identifier');
  const resetMfa = args.includes('--reset-mfa');

  const identifier =
    identifierArgIdx >= 0 && args[identifierArgIdx + 1]
      ? args[identifierArgIdx + 1].trim()
      : await promptVisible('Enter existing Admin email or mobile number: ');

  if (!identifier) {
    throw new Error('Admin identifier is required.');
  }

  const password = await promptHidden('Enter new Admin password (min 12 chars): ');
  if (password.length < 12) {
    throw new Error('Password must be at least 12 characters.');
  }
  const confirm = await promptHidden('Confirm Admin password: ');
  if (password !== confirm) {
    throw new Error('Passwords do not match.');
  }

  const prisma = new PrismaClient();
  try {
    const where = identifier.includes('@')
      ? { email: identifier.toLowerCase() }
      : { phone: normalizeIndianMobile(identifier) };

    const admin = await prisma.adminUser.findUnique({ where });
    if (!admin) {
      throw new Error(
        'No existing AdminUser found for that identifier. Refusing to create duplicate records.',
      );
    }

    const passwordHash = await bcrypt.hash(password, 12);
    await prisma.adminUser.update({
      where: { id: admin.id },
      data: {
        passwordHash,
        ...(resetMfa ? { mfaEnabled: false, mfaSecret: null } : {}),
      },
    });

    await prisma.auditLog.create({
      data: {
        adminUserId: admin.id,
        action: 'ADMIN_PASSWORD_BOOTSTRAPPED',
        resourceType: 'ADMIN_USER',
        resourceId: admin.id,
        diffJson: { resetMfa },
      },
    });

    console.log(
      `[SALADOVA] Updated password for existing AdminUser (${admin.fullName}).` +
        (resetMfa
          ? ' MFA reset: next login will prompt TOTP QR enrollment.'
          : ''),
    );
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((err) => {
  console.error('[SALADOVA] Bootstrap failed:', err.message);
  process.exit(1);
});
