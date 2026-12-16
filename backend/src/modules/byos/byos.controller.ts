import {
  Body,
  Controller,
  Get,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';
import { ByosService } from './byos.service';
import { CalculateByosDto, UpdateByosSettingsDto } from './byos.dto';

@Controller('api/v1/byos')
export class ByosController {
  constructor(private readonly byosService: ByosService) {}

  @Get('config')
  async getByosConfig(@Query('platform') platform?: string) {
    const config = await this.byosService.getByosConfig(platform);
    return {
      success: true,
      baseSaladPrice: config.baseSaladPrice,
      data: config.categories,
    };
  }

  @Post('calculate')
  async calculate(@Body() dto: CalculateByosDto) {
    return this.byosService.calculateCustomSalad(dto);
  }
}

@Controller('api/v1/admin/byos')
@UseGuards(AdminRbacGuard)
@Roles('Owner/Admin')
export class AdminByosController {
  constructor(private readonly byosService: ByosService) {}

  @Get('overview')
  async getOverview() {
    const data = await this.byosService.getAdminOverview();
    return { success: true, data };
  }

  @Get('settings')
  async getSettings() {
    const data = await this.byosService.getAdminSettings();
    return { success: true, data };
  }

  @Patch('settings')
  async updateSettings(@Body() dto: UpdateByosSettingsDto, @Req() req: any) {
    const data = await this.byosService.updateAdminSettings(
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }
}
