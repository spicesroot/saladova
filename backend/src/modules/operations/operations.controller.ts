import { Controller, Get, Post, Patch, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
import { OperationsService } from './operations.service';
import {
  UpdateKitchenConfigDto,
  GenerateBatchDto,
  UpdateBatchStatusDto,
  CreateSupplierDto,
  CreatePurchaseOrderDto,
  UpdatePurchaseOrderDto,
  ReceivePurchaseOrderDto,
  CreateDeliveryPersonnelDto,
  AssignDeliveryDto,
  UpdateDeliveryAssignmentStatusDto,
} from './operations.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/admin/operations')
@UseGuards(AdminRbacGuard)
export class OperationsController {
  constructor(private readonly operationsService: OperationsService) {}

  // -------------------------------------------------------------
  // KITCHEN OPERATIONS
  // -------------------------------------------------------------

  @Get('kitchen/dashboard')
  @Roles('Owner/Admin', 'Staff')
  async getKitchenDashboard(
    @Query('date') date?: string,
    @Query('slotId') slotId?: string,
  ) {
    return this.operationsService.getKitchenDashboard({ date, slotId });
  }

  @Get('kitchen/configuration')
  @Roles('Owner/Admin', 'Staff')
  async getKitchenConfig() {
    const config = await this.operationsService.getKitchenConfig();
    return { success: true, data: config };
  }

  @Patch('kitchen/configuration')
  @Roles('Owner/Admin')
  async updateKitchenConfig(@Body() dto: UpdateKitchenConfigDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.operationsService.updateKitchenConfig(dto, adminUserId);
    return { success: true, message: 'Kitchen configuration updated.', data: updated };
  }

  @Get('kitchen/queue')
  @Roles('Owner/Admin', 'Staff')
  async getKitchenQueue(
    @Query('date') date?: string,
    @Query('slotId') slotId?: string,
    @Query('status') status?: string,
  ) {
    const queue = await this.operationsService.getKitchenQueue({ date, slotId, status });
    return { success: true, data: queue };
  }

  @Post('kitchen/batches/generate')
  @Roles('Owner/Admin', 'Staff')
  async generatePreparationBatch(@Body() dto: GenerateBatchDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    return this.operationsService.generatePreparationBatch(dto, adminUserId);
  }

  @Get('kitchen/batches')
  @Roles('Owner/Admin', 'Staff')
  async getPreparationBatches(
    @Query('date') date?: string,
    @Query('slotId') slotId?: string,
    @Query('status') status?: string,
  ) {
    const batches = await this.operationsService.getPreparationBatches({
      date,
      slotId,
      status,
    });
    return { success: true, data: batches };
  }

  @Get('kitchen/batches/:id')
  @Roles('Owner/Admin', 'Staff')
  async getPreparationBatchById(@Param('id') id: string) {
    const batch = await this.operationsService.getPreparationBatchById(id);
    return { success: true, data: batch };
  }

  @Patch('kitchen/batches/:id/status')
  @Roles('Owner/Admin', 'Staff')
  async updateBatchStatus(
    @Param('id') id: string,
    @Body() dto: UpdateBatchStatusDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.operationsService.updateBatchStatus(id, dto, adminUserId);
    return { success: true, message: 'Batch status updated.', data: updated };
  }

  @Get('kitchen/prep-sheet')
  @Roles('Owner/Admin', 'Staff')
  async getDailyPrepSheet(@Query('date') date?: string, @Query('slotId') slotId?: string) {
    const sheet = await this.operationsService.getDailyPrepSheet(date, slotId);
    return { success: true, data: sheet };
  }

  // -------------------------------------------------------------
  // SUPPLIER & PURCHASE ORDER OPERATIONS (Owner/Admin ONLY)
  // -------------------------------------------------------------

  @Get('suppliers')
  @Roles('Owner/Admin')
  async getSuppliers(
    @Query('search') search?: string,
    @Query('division') division?: string,
    @Query('isActive') isActive?: string,
  ) {
    const suppliers = await this.operationsService.getSuppliers({
      search,
      division,
      isActive,
    });
    return { success: true, data: suppliers };
  }

  @Get('suppliers/:id')
  @Roles('Owner/Admin')
  async getSupplierById(@Param('id') id: string) {
    const supplier = await this.operationsService.getSupplierById(id);
    return { success: true, data: supplier };
  }

  @Post('suppliers')
  @Roles('Owner/Admin')
  async createSupplier(@Body() dto: CreateSupplierDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const supplier = await this.operationsService.createSupplier(dto, adminUserId);
    return { success: true, message: 'Supplier registered.', data: supplier };
  }

  @Patch('suppliers/:id')
  @Roles('Owner/Admin')
  async updateSupplier(
    @Param('id') id: string,
    @Body() dto: Partial<CreateSupplierDto>,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.operationsService.updateSupplier(id, dto, adminUserId);
    return { success: true, message: 'Supplier updated.', data: updated };
  }

  @Get('purchase-orders')
  @Roles('Owner/Admin')
  async getPurchaseOrders(
    @Query('status') status?: string,
    @Query('supplierId') supplierId?: string,
    @Query('division') division?: string,
    @Query('search') search?: string,
    @Query('fromDate') fromDate?: string,
    @Query('toDate') toDate?: string,
  ) {
    const orders = await this.operationsService.getPurchaseOrders({
      status,
      supplierId,
      division,
      search,
      fromDate,
      toDate,
    });
    return { success: true, data: orders };
  }

  @Get('purchase-orders/:id')
  @Roles('Owner/Admin')
  async getPurchaseOrderById(@Param('id') id: string) {
    const order = await this.operationsService.getPurchaseOrderById(id);
    return { success: true, data: order };
  }

  @Post('purchase-orders')
  @Roles('Owner/Admin')
  async createPurchaseOrder(@Body() dto: CreatePurchaseOrderDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const po = await this.operationsService.createPurchaseOrder(dto, adminUserId);
    return { success: true, message: 'Purchase order created and queued for approval.', data: po };
  }

  @Patch('purchase-orders/:id')
  @Roles('Owner/Admin')
  async updatePurchaseOrder(
    @Param('id') id: string,
    @Body() dto: UpdatePurchaseOrderDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.operationsService.updatePurchaseOrder(id, dto, adminUserId);
    return { success: true, message: 'Purchase order updated.', data: updated };
  }

  @Patch('purchase-orders/:id/approve')
  @Roles('Owner/Admin')
  async approvePurchaseOrder(@Param('id') id: string, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const approved = await this.operationsService.approvePurchaseOrder(id, adminUserId);
    return { success: true, message: 'Purchase order approved.', data: approved };
  }

  @Patch('purchase-orders/:id/order')
  @Roles('Owner/Admin')
  async markPoOrdered(@Param('id') id: string, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const ordered = await this.operationsService.markPoOrdered(id, adminUserId);
    return { success: true, message: 'PO status updated to ORDERED.', data: ordered };
  }

  @Patch('purchase-orders/:id/cancel')
  @Roles('Owner/Admin')
  async cancelPurchaseOrder(@Param('id') id: string, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const cancelled = await this.operationsService.cancelPurchaseOrder(id, adminUserId);
    return { success: true, message: 'Purchase order cancelled.', data: cancelled };
  }

  @Post('purchase-orders/:id/receive')
  @Roles('Owner/Admin')
  async receivePurchaseOrderStock(
    @Param('id') id: string,
    @Body() dto: ReceivePurchaseOrderDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const received = await this.operationsService.receivePurchaseOrderStock(id, dto, adminUserId);
    return { success: true, message: 'Stock received and inventory updated.', data: received };
  }

  // -------------------------------------------------------------
  // DELIVERY OPERATIONS
  // -------------------------------------------------------------

  @Get('delivery/dashboard')
  @Roles('Owner/Admin', 'Staff')
  async getDeliveryDashboard() {
    const dashboard = await this.operationsService.getDeliveryDashboard();
    return { success: true, data: dashboard };
  }

  @Get('delivery/personnel')
  @Roles('Owner/Admin', 'Staff')
  async getPersonnel() {
    const personnel = await this.operationsService.getPersonnel();
    return { success: true, data: personnel };
  }

  @Post('delivery/personnel')
  @Roles('Owner/Admin')
  async createPersonnel(@Body() dto: CreateDeliveryPersonnelDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    const agent = await this.operationsService.createPersonnel(dto, adminUserId);
    return { success: true, message: 'Delivery personnel registered.', data: agent };
  }

  @Patch('delivery/personnel/:id')
  @Roles('Owner/Admin')
  async updatePersonnel(
    @Param('id') id: string,
    @Body() dto: Partial<CreateDeliveryPersonnelDto>,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    const updated = await this.operationsService.updatePersonnel(id, dto, adminUserId);
    return { success: true, message: 'Delivery personnel updated.', data: updated };
  }

  @Post('delivery/assign')
  @Roles('Owner/Admin', 'Staff')
  async assignDelivery(@Body() dto: AssignDeliveryDto, @Req() req: any) {
    const adminUserId = req.adminUser.sub;
    return this.operationsService.assignDelivery(dto, adminUserId);
  }

  @Patch('delivery/assignments/:id/status')
  @Roles('Owner/Admin', 'Staff')
  async updateDeliveryAssignmentStatus(
    @Param('id') id: string,
    @Body() dto: UpdateDeliveryAssignmentStatusDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    return this.operationsService.updateDeliveryAssignmentStatus(id, dto, adminUserId);
  }
}
