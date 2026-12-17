import { Controller, Get, Post, Patch, Delete, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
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

  @Patch('orders/:id/shipment')
  @Roles('Owner/Admin', 'Staff')
  async updateOrderShipment(
    @Param('id') orderId: string,
    @Body() body: {
      courierName?: string;
      trackingNumber?: string;
      trackingUrl?: string;
      shipmentStatus?: string;
      estimatedDeliveryDate?: string;
    },
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    return this.adminService.updateOrderShipment(orderId, body, adminUserId);
  }

  @Patch('orders/:id/return')
  @Roles('Owner/Admin', 'Staff')
  async resolveOrderReturn(
    @Param('id') orderId: string,
    @Body() body: {
      returnStatus: string;
      restockItems?: boolean;
      notes?: string;
    },
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    return this.adminService.resolveOrderReturn(orderId, body, adminUserId);
  }

  // -------------------------------------------------------------
  // COUPONS & SHIPPING ZONES MANAGEMENT (Owner/Admin ONLY)
  // -------------------------------------------------------------

  @Get('coupons')
  @Roles('Owner/Admin')
  async getCoupons() {
    const data = await this.adminService.getCoupons();
    return { success: true, data };
  }

  @Post('coupons')
  @Roles('Owner/Admin')
  async createCoupon(@Body() body: any, @Req() req: any) {
    const data = await this.adminService.createCoupon(body, req.adminUser.sub);
    return { success: true, message: 'Coupon created.', data };
  }

  @Patch('coupons/:id')
  @Roles('Owner/Admin')
  async updateCoupon(@Param('id') id: string, @Body() body: any, @Req() req: any) {
    const data = await this.adminService.updateCoupon(id, body, req.adminUser.sub);
    return { success: true, message: 'Coupon updated.', data };
  }

  @Delete('coupons/:id')
  @Roles('Owner/Admin')
  async deleteCoupon(@Param('id') id: string, @Req() req: any) {
    await this.adminService.deleteCoupon(id, req.adminUser.sub);
    return { success: true, message: 'Coupon deleted.' };
  }

  @Get('shipping-zones')
  @Roles('Owner/Admin', 'Staff')
  async getShippingZones() {
    const data = await this.adminService.getShippingZones();
    return { success: true, data };
  }

  @Post('shipping-zones')
  @Roles('Owner/Admin')
  async createShippingZone(@Body() body: any) {
    const data = await this.adminService.createShippingZone(body);
    return { success: true, message: 'Shipping zone created.', data };
  }

  @Patch('shipping-zones/:id')
  @Roles('Owner/Admin')
  async updateShippingZone(@Param('id') id: string, @Body() body: any) {
    const data = await this.adminService.updateShippingZone(id, body);
    return { success: true, message: 'Shipping zone updated.', data };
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
