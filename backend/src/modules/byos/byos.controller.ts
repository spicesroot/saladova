import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';
import { ByosService } from './byos.service';
import {
  CalculateByosDto,
  CreateByosCategoryDto,
  CreateByosIngredientDto,
  ReorderByosCategoriesDto,
  UpdateByosActiveDto,
  UpdateByosCategoryDto,
  UpdateByosIngredientDto,
  UpdateByosSettingsDto,
  UpdateByosStockDto,
} from './byos.dto';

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

  @Get('categories')
  async getCategories(
    @Query('search') search?: string,
    @Query('isActive') isActive?: string,
  ) {
    const data = await this.byosService.getAdminCategories({ search, isActive });
    return { success: true, data };
  }

  @Post('categories')
  async createCategory(@Body() dto: CreateByosCategoryDto, @Req() req: any) {
    const data = await this.byosService.createCategory(dto, req.adminUser.sub);
    return { success: true, data };
  }

  @Patch('categories/reorder')
  async reorderCategories(
    @Body() dto: ReorderByosCategoriesDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.reorderCategories(
      dto.items,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Patch('categories/:id')
  async updateCategory(
    @Param('id') id: string,
    @Body() dto: UpdateByosCategoryDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.updateCategory(
      id,
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Patch('categories/:id/status')
  async updateCategoryStatus(
    @Param('id') id: string,
    @Body() dto: UpdateByosActiveDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.updateCategoryStatus(
      id,
      dto.isActive,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('ingredients')
  async getIngredients(
    @Query('search') search?: string,
    @Query('categoryId') categoryId?: string,
    @Query('isActive') isActive?: string,
    @Query('isInStock') isInStock?: string,
  ) {
    const data = await this.byosService.getAdminIngredients({
      search,
      categoryId,
      isActive,
      isInStock,
    });
    return { success: true, data };
  }

  @Get('inventory-items')
  async getInventoryItems() {
    const data = await this.byosService.getInventoryItemsForLinking();
    return { success: true, data };
  }

  @Post('ingredients')
  async createIngredient(
    @Body() dto: CreateByosIngredientDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.createIngredient(
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Patch('ingredients/:id')
  async updateIngredient(
    @Param('id') id: string,
    @Body() dto: UpdateByosIngredientDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.updateIngredient(
      id,
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Patch('ingredients/:id/status')
  async updateIngredientStatus(
    @Param('id') id: string,
    @Body() dto: UpdateByosActiveDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.updateIngredientStatus(
      id,
      dto.isActive,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Patch('ingredients/:id/stock')
  async updateIngredientStock(
    @Param('id') id: string,
    @Body() dto: UpdateByosStockDto,
    @Req() req: any,
  ) {
    const data = await this.byosService.updateIngredientStock(
      id,
      dto.isInStock,
      req.adminUser.sub,
    );
    return { success: true, data };
  }
}
