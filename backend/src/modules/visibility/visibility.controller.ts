import { Controller, Get, Patch, Post, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
import { VisibilityService } from './visibility.service';
import { UpdateVisibilityDto, RegisterComponentDto } from './visibility.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1')
export class VisibilityController {
  constructor(private readonly visibilityService: VisibilityService) {}

  @Get('config/visibility')
  async getVisibilitySchema(@Query('platform') platform?: string) {
    return this.visibilityService.getAllConfigs(platform);
  }

  @Patch('admin/visibility/:componentKey')
  @UseGuards(AdminRbacGuard)
  @Roles('Owner/Admin')
  async updateVisibility(
    @Param('componentKey') componentKey: string,
    @Body() dto: UpdateVisibilityDto,
    @Req() req: any,
  ) {
    const adminId = req.adminUser?.sub;
    return this.visibilityService.updateComponentState(componentKey, dto, adminId);
  }

  @Post('admin/visibility/register')
  @UseGuards(AdminRbacGuard)
  @Roles('Owner/Admin')
  async registerComponent(@Body() dto: RegisterComponentDto) {
    return this.visibilityService.registerComponent(dto);
  }
}
