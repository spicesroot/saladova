const { execSync } = require('child_process');

if (process.env.VERCEL === '1' && process.env.VERCEL_ENV === 'production') {
  console.log('[Vercel Migrate] Checking Production Prisma migration status...');
  try {
    execSync('npx prisma migrate status --schema=prisma/schema.prisma', {
      stdio: 'inherit',
    });
  } catch (_) {
    // prisma migrate status exits non-zero when pending migrations exist; continue to deploy
  }
  console.log('[Vercel Migrate] Applying pending Production migrations...');
  execSync('npx prisma migrate deploy --schema=prisma/schema.prisma', {
    stdio: 'inherit',
  });
  console.log('[Vercel Migrate] Verifying post-deploy migration status...');
  execSync('npx prisma migrate status --schema=prisma/schema.prisma', {
    stdio: 'inherit',
  });
} else {
  console.log('[Vercel Migrate] Skipping migrate deploy outside Vercel production.');
}
