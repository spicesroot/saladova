import { Controller, Get, Patch, Post, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
import { NotificationsService } from './notifications.service';
import { UpdateNotificationTemplateDto, QueryNotificationLogsDto } from './notifications.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/admin/notifications')
@UseGuards(AdminRbacGuard)
@Roles('Owner/Admin')
export class NotificationsController {
  constructor(private readonly notificationsService: NotificationsService) {}

  @Get('templates')
  async getTemplates() {
    const templates = await this.notificationsService.getTemplates();
    return { success: true, data: templates };
  }

  @Patch('templates/:eventCode')
  async updateTemplate(
    @Param('eventCode') eventCode: string,
    @Body() dto: UpdateNotificationTemplateDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.notificationsService.updateTemplate(eventCode, dto, adminUserId);
    return { success: true, message: 'Notification template updated.', data: updated };
  }

  @Get('logs')
  async getLogs(@Query() query: QueryNotificationLogsDto) {
    const logs = await this.notificationsService.getLogs(query);
    return { success: true, data: logs };
  }

  @Post('logs/:id/retry')
  async retryNotification(@Param('id') id: string, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const retried = await this.notificationsService.retryNotification(id, adminUserId);
    return { success: true, message: 'Notification retry processed.', data: retried };
  }
}
