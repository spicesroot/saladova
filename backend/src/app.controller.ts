import { Controller, Get } from '@nestjs/common';
import { PrismaService } from './modules/prisma/prisma.service';

@Controller('api/v1')
export class AppController {
  constructor(private readonly prisma: PrismaService) {}

  @Get('health')
  async getHealth() {
    let dbStatus = 'healthy';
    try {
      await this.prisma.$queryRaw`SELECT 1`;
    } catch {
      dbStatus = 'unhealthy';
    }

    return {
      status: 'UP',
      service: 'SALADOVA API Engine',
      environment: process.env.NODE_ENV || 'development',
      database: dbStatus,
      timestamp: new Date().toISOString(),
    };
  }

  @Get('config/public-info')
  async getPublicInfo() {
    const keys = [
      'terms_of_use',
      'privacy_policy',
      'refund_policy',
      'support_phone',
      'support_email',
      'support_whatsapp',
    ];
    const settings = await this.prisma.platformSetting.findMany({
      where: { key: { in: keys } },
    });
    const map = new Map(settings.map((s) => [s.key, s.value?.trim() || null]));

    return {
      success: true,
      data: {
        legal: {
          termsOfUse: map.get('terms_of_use') ?? null,
          privacyPolicy: map.get('privacy_policy') ?? null,
          refundPolicy: map.get('refund_policy') ?? null,
        },
        contact: {
          supportPhone: map.get('support_phone') ?? null,
          supportEmail: map.get('support_email') ?? null,
          supportWhatsapp: map.get('support_whatsapp') ?? null,
        },
      },
    };
  }
}
