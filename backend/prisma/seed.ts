import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  console.log('[SALADOVA Seed] Initializing database seed...');

  // 1. Seed Primary Phase 1 Admin Roles (Owner/Admin and Staff) + preserve legacy role rows
  const roles = [
    {
      name: 'Owner/Admin',
      description: 'Full administrative access across operations, settings, CMS, and Admin user management',
      permissions: { all: true },
    },
    {
      name: 'Staff',
      description: 'Restricted operational access (Dashboard, Orders, Customers view, Kitchen, Inventory, Delivery)',
      permissions: {
        all: false,
        modules: ['dashboard', 'customers_read', 'orders', 'kitchen', 'inventory', 'delivery'],
      },
    },
    { name: 'Super Admin', description: 'Legacy Owner/Admin alias', permissions: { all: true } },
  ];

  const roleMap = new Map<string, string>();
  for (const r of roles) {
    const role = await prisma.adminRole.upsert({
      where: { name: r.name },
      update: { description: r.description, permissions: r.permissions as any },
      create: {
        name: r.name,
        description: r.description,
        permissions: r.permissions as any,
      },
    });
    roleMap.set(r.name, role.id);
  }

  // 2. Seed Pre-Authorised OTP-Only Admin Users (Preserve existing Super Admin record, no password/TOTP login dependency)
  const existingDefaultAdmin = await prisma.adminUser.findUnique({
    where: { email: 'admin@saladova.com' },
  });
  if (existingDefaultAdmin) {
    await prisma.adminUser.update({
      where: { id: existingDefaultAdmin.id },
      data: {
        phone: existingDefaultAdmin.phone ?? '+919876540000',
        fullName: existingDefaultAdmin.fullName || 'SALADOVA Owner',
        roleId: roleMap.get('Owner/Admin')!,
        mfaEnabled: false,
      },
    });
  } else {
    await prisma.adminUser.upsert({
      where: { phone: '+919876540000' },
      update: { roleId: roleMap.get('Owner/Admin')!, isActive: true },
      create: {
        phone: '+919876540000',
        email: 'admin@saladova.com',
        fullName: 'SALADOVA Owner',
        roleId: roleMap.get('Owner/Admin')!,
        isActive: true,
        mfaEnabled: false,
      },
    });
  }

  await prisma.adminUser.upsert({
    where: { phone: '+919876540099' },
    update: {},
    create: {
      phone: '+919876540099',
      fullName: 'SALADOVA Kitchen Staff',
      roleId: roleMap.get('Staff')!,
      isActive: true,
      mfaEnabled: false,
    },
  });

  // 3. Seed UI Visibility Configs (Default SHOW)
  const visibilityComponents = [
    { key: 'homepage.hero_banner', type: 'SECTION' },
    { key: 'homepage.spices_roots_shop', type: 'SECTION' },
  ];
  for (const vc of visibilityComponents) {
    await prisma.uiVisibilityConfig.upsert({
      where: { componentKey: vc.key },
      update: {},
      create: {
        componentKey: vc.key,
        componentType: vc.type as any,
        currentState: 'SHOW',
      },
    });
  }

  console.log('[SALADOVA Seed] Database seeded successfully!');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
