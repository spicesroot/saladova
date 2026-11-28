import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { UpdateNotificationTemplateDto, QueryNotificationLogsDto } from './notifications.dto';

@Injectable()
export class NotificationsService {
  constructor(private readonly prisma: PrismaService) {}

  async getTemplates() {
    return this.prisma.notificationTemplate.findMany({
      orderBy: { eventCode: 'asc' },
    });
  }

  async updateTemplate(eventCode: string, dto: UpdateNotificationTemplateDto, adminUserId: string) {
    const template = await this.prisma.notificationTemplate.findUnique({
      where: { eventCode },
    });
    if (!template) throw new NotFoundException(`Template with event code ${eventCode} not found.`);

    const updated = await this.prisma.notificationTemplate.update({
      where: { eventCode },
      data: dto,
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'UPDATE_NOTIFICATION_TEMPLATE',
        resourceType: 'NOTIFICATION_TEMPLATE',
        resourceId: eventCode,
        diffJson: { previous: template, updated: dto } as any,
      },
    });

    return updated;
  }

  async getLogs(query?: QueryNotificationLogsDto) {
    const where: any = {};
    if (query?.eventCode) where.eventCode = query.eventCode;
    if (query?.customerId) where.customerId = query.customerId;

    return this.prisma.notificationLog.findMany({
      where,
      take: Math.min(100, Math.max(1, Number(query?.limit || 50))),
      orderBy: { createdAt: 'desc' },
      include: {
        customer: { select: { fullName: true, phone: true } },
      },
    });
  }

  async dispatchNotification(
    eventCode: string,
    payload: Record<string, any>,
    customerId?: string,
    recipientPhone?: string,
    recipientEmail?: string,
  ) {
    const template = await this.prisma.notificationTemplate.findUnique({
      where: { eventCode },
    });

    if (!template || !template.isEnabled) {
      return {
        dispatched: false,
        reason: !template ? `No template found for ${eventCode}` : 'Template is disabled',
      };
    }

    // Token interpolation: replace {{key}} with payload[key]
    let title = template.titleTemplate;
    let message = template.bodyTemplate;

    for (const [key, val] of Object.entries(payload)) {
      const reg = new RegExp(`{{${key}}}`, 'g');
      title = title.replace(reg, String(val ?? ''));
      message = message.replace(reg, String(val ?? ''));
    }

    // Idempotency: prevent sending exact same notification for same event & reference
    const refKey = payload.orderNumber || payload.subscriptionNumber || payload.id || 'GENERIC';
    const idempotencyKey = `${eventCode}_${refKey}_${payload.status || 'SENT'}`;

    const existingLog = await this.prisma.notificationLog.findUnique({
      where: { idempotencyKey },
    });
    if (existingLog) {
      return {
        dispatched: true,
        alreadySent: true,
        logId: existingLog.id,
      };
    }

    // Create delivery log (development environment uses verified FAST2SMS / SYSTEM_STUB abstraction)
    const log = await this.prisma.notificationLog.create({
      data: {
        eventCode,
        recipientPhone: recipientPhone || payload.customerPhone || '9876540001',
        recipientEmail: recipientEmail || payload.customerEmail || null,
        customerId: customerId || null,
        channel: template.channel,
        title,
        message,
        status: 'SENT',
        provider: 'FAST2SMS_STUB',
        providerReference: `F2S-${Date.now().toString().slice(-8)}`,
        idempotencyKey,
      },
    });

    return {
      dispatched: true,
      logId: log.id,
      title,
      message,
    };
  }

  async retryNotification(id: string, adminUserId: string) {
    const log = await this.prisma.notificationLog.findUnique({ where: { id } });
    if (!log) throw new NotFoundException('Notification log not found.');

    const updated = await this.prisma.notificationLog.update({
      where: { id },
      data: {
        status: 'SENT',
        errorMessage: null,
        providerReference: `RETRY-F2S-${Date.now().toString().slice(-8)}`,
      },
    });

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'RETRY_NOTIFICATION',
        resourceType: 'NOTIFICATION_LOG',
        resourceId: id,
        diffJson: { eventCode: log.eventCode, recipient: log.recipientPhone },
      },
    });

    return updated;
  }
}
