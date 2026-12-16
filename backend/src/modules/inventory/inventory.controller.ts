import { Controller, Get, Post, Patch, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
import { InventoryService } from './inventory.service';
import {
  CreateInventoryItemDto,
  UpdateInventoryItemDto,
  ManualStockAdjustmentDto,
  CreateRecipeDto,
} from './inventory.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/admin/inventory')
@UseGuards(AdminRbacGuard)
export class InventoryController {
  constructor(private readonly inventoryService: InventoryService) {}

  @Get('items')
  @Roles('Owner/Admin', 'Staff')
  async getItems(
    @Query('category') category?: string,
    @Query('division') division?: string,
    @Query('search') search?: string,
    @Query('lowStockOnly') lowStockOnly?: string,
  ) {
    const items = await this.inventoryService.getItems({
      category,
      division,
      search,
      lowStockOnly: lowStockOnly === 'true',
    });
    return { success: true, data: items };
  }

  @Get('items/:id')
  @Roles('Owner/Admin', 'Staff')
  async getItemById(@Param('id') id: string) {
    const item = await this.inventoryService.getItemById(id);
    return { success: true, data: item };
  }

  @Post('items')
  @Roles('Owner/Admin')
  async createItem(@Body() dto: CreateInventoryItemDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const item = await this.inventoryService.createItem(dto, adminUserId);
    return { success: true, message: 'Inventory item created successfully.', data: item };
  }

  @Patch('items/:id')
  @Roles('Owner/Admin')
  async updateItem(
    @Param('id') id: string,
    @Body() dto: UpdateInventoryItemDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.inventoryService.updateItem(id, dto, adminUserId);
    return { success: true, message: 'Inventory item updated successfully.', data: updated };
  }

  @Post('adjust')
  @Roles('Owner/Admin', 'Staff')
  async manualStockAdjustment(@Body() dto: ManualStockAdjustmentDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    return this.inventoryService.manualStockAdjustment(dto, adminUserId);
  }

  @Get('movements')
  @Roles('Owner/Admin', 'Staff')
  async getMovements(
    @Query('itemId') itemId?: string,
    @Query('type') type?: string,
    @Query('limit') limit?: number,
  ) {
    const movements = await this.inventoryService.getMovements({ itemId, type, limit });
    return { success: true, data: movements };
  }

  @Get('alerts/low-stock')
  @Roles('Owner/Admin', 'Staff')
  async getLowStockAlerts(@Query('division') division?: string) {
    const alerts = await this.inventoryService.getLowStockAlerts(division);
    return { success: true, count: alerts.length, data: alerts };
  }

  @Get('valuation')
  @Roles('Owner/Admin', 'Staff')
  async getValuationSummary(@Query('division') division?: string) {
    const valuation = await this.inventoryService.getValuationSummary(division);
    return { success: true, data: valuation };
  }

  @Get('recipes')
  @Roles('Owner/Admin', 'Staff')
  async getRecipes(@Query('productId') productId?: string) {
    const recipes = await this.inventoryService.getRecipes(productId);
    return { success: true, data: recipes };
  }

  @Post('recipes')
  @Roles('Owner/Admin')
  async createOrUpdateRecipe(@Body() dto: CreateRecipeDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const recipe = await this.inventoryService.createOrUpdateRecipe(dto, adminUserId);
    return { success: true, message: 'Product recipe version saved successfully.', data: recipe };
  }
}
