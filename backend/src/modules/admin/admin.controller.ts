import { Controller, Get, Post, Patch, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
import { AdminService } from './admin.service';
import {
  UpdateOrderStatusDto,
  CreateAdminUserDto,
  UpdateAdminUserStatusDto,
  UpdateRolePermissionsDto,
  QueryAdminOrdersDto,
} from './admin.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/admin')
@UseGuards(AdminRbacGuard)
export class AdminController {
  constructor(private readonly adminService: AdminService) {}

  @Get('dashboard/metrics')
  @Roles('Owner/Admin', 'Staff')
  async getMetrics() {
    return this.adminService.getDashboardMetrics();
  }

  @Get('dashboard/summary')
  @Roles('Owner/Admin', 'Staff')
  async getDashboardSummary(@Req() req: any) {
    const isOwnerAdmin = req.adminUser?.role === 'Owner/Admin';
    return this.adminService.getDashboardSummary(isOwnerAdmin);
  }

  @Get('kitchen/manifest')
  @Roles('Owner/Admin', 'Staff')
  async getKitchenManifest(
    @Query('date') dateStr: string,
    @Query('slotId') slotId?: string,
  ) {
    const targetDate = dateStr || new Date().toISOString().split('T')[0];
    return this.adminService.getKitchenManifest(targetDate, slotId);
  }

  // -------------------------------------------------------------
  // ORDERS MANAGEMENT
  // -------------------------------------------------------------

  @Get('orders')
  @Roles('Owner/Admin', 'Staff')
  async getAllOrders(@Query() query: QueryAdminOrdersDto) {
    return this.adminService.getAllOrders(query);
  }

  @Get('orders/:id')
  @Roles('Owner/Admin', 'Staff')
  async getOrderById(@Param('id') id: string) {
    return this.adminService.getOrderById(id);
  }

  @Patch('orders/:id/status')
  @Roles('Owner/Admin', 'Staff')
  async updateOrderStatus(
    @Param('id') orderId: string,
    @Body() dto: UpdateOrderStatusDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    return this.adminService.updateOrderStatus(orderId, dto, adminUserId);
  }

  // -------------------------------------------------------------
  // RBAC & ADMIN USERS (Owner/Admin ONLY)
  // -------------------------------------------------------------

  @Get('roles')
  @Roles('Owner/Admin')
  async getRoles() {
    const roles = await this.adminService.getRoles();
    return { success: true, data: roles };
  }

  @Patch('roles/:id/permissions')
  @Roles('Owner/Admin')
  async updateRolePermissions(
    @Param('id') id: string,
    @Body() dto: UpdateRolePermissionsDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.adminService.updateRolePermissions(id, dto, adminUserId);
    return { success: true, message: 'Role permissions updated.', data: updated };
  }

  @Get('users')
  @Roles('Owner/Admin')
  async getAdminUsers() {
    const users = await this.adminService.getAdminUsers();
    return { success: true, data: users };
  }

  @Post('users')
  @Roles('Owner/Admin')
  async createAdminUser(@Body() dto: CreateAdminUserDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const user = await this.adminService.createAdminUser(dto, adminUserId);
    return { success: true, message: 'Admin user created successfully.', data: user };
  }

  @Patch('users/:id/status')
  @Roles('Owner/Admin')
  async updateAdminUserStatus(
    @Param('id') targetUserId: string,
    @Body() dto: UpdateAdminUserStatusDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const user = await this.adminService.updateAdminUserStatus(
      targetUserId,
      dto.isActive,
      adminUserId,
    );
    return {
      success: true,
      message: dto.isActive ? 'Admin account activated.' : 'Admin account deactivated.',
      data: user,
    };
  }

  @Get('audit-logs')
  @Roles('Owner/Admin')
  async getAuditLogs(
    @Query('limit') limit?: number,
    @Query('offset') offset?: number,
  ) {
    return this.adminService.getAuditLogs(
      limit ? Number(limit) : 50,
      offset ? Number(offset) : 0,
    );
  }
}
