import { Controller, Get, Post, Patch, Body, Param, Query, UseGuards, Req, BadRequestException } from '@nestjs/common';
import { SubscriptionsService } from './subscriptions.service';
import {
  CreateSubscriptionDto,
  CalculatePriceDto,
  PreviewScheduleDto,
  MutateDeliveryDto,
  PauseSubscriptionDto,
  SkipDeliveryDto,
  RenewSubscriptionDto,
  AdminCreatePlanDto,
  AdminUpdatePlanDto,
  AdminActivateSubscriptionDto,
  AdminUpdateGstDto,
} from './subscriptions.dto';
import { OptionalJwtCustomerGuard } from '../../common/guards/optional-jwt-customer.guard';
import { JwtCustomerGuard } from '../../common/guards/jwt-customer.guard';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/subscriptions')
export class SubscriptionsController {
  constructor(private readonly subscriptionsService: SubscriptionsService) {}

  @Get('plans')
  async getPlans() {
    const plans = await this.subscriptionsService.getPlans();
    return { success: true, data: plans };
  }

  @Get('plans/:id')
  async getPlanById(@Param('id') id: string) {
    const plan = await this.subscriptionsService.getPlanById(id);
    return { success: true, data: plan };
  }

  @Get('wellness-goals')
  async getWellnessGoals() {
    const goals = await this.subscriptionsService.getWellnessGoals();
    return { success: true, data: goals };
  }

  @Post('calculate-price')
  async calculatePrice(@Body() dto: CalculatePriceDto) {
    const pricing = await this.subscriptionsService.calculatePrice(dto);
    return { success: true, data: pricing };
  }

  @Post('preview-schedule')
  async previewSchedule(@Body() dto: PreviewScheduleDto) {
    const preview = await this.subscriptionsService.previewSchedule(dto);
    return { success: true, data: preview };
  }

  @Post(['', 'create'])
  @UseGuards(OptionalJwtCustomerGuard)
  async createSubscription(@Req() req: any, @Body() dto: CreateSubscriptionDto) {
    let customerId = req.user?.sub || (dto as any).customerId;
    if (!customerId) {
      if (!dto.customerPhone) {
        throw new BadRequestException('Customer mobile phone is required for subscription placement.');
      }
      customerId = await this.subscriptionsService.getOrCreateCustomerByPhone(
        dto.customerPhone,
        dto.customerName,
      );
    }
    return this.subscriptionsService.createSubscription(customerId, dto);
  }

  @Get('my-subscriptions')
  @UseGuards(JwtCustomerGuard)
  async getMySubscriptions(@Req() req: any) {
    const customerId = req.user.sub;
    const subscriptions = await this.subscriptionsService.getCustomerSubscriptions(customerId);
    return { success: true, data: subscriptions };
  }

  @Get(':id/schedule')
  @UseGuards(JwtCustomerGuard)
  async getSubscriptionDetails(@Req() req: any, @Param('id') id: string) {
    const customerId = req.user.sub;
    const details = await this.subscriptionsService.getSubscriptionDetails(id, customerId);
    return { success: true, data: details };
  }

  @Patch(':id/deliveries/:date')
  @UseGuards(JwtCustomerGuard)
  async mutateDelivery(
    @Req() req: any,
    @Param('id') id: string,
    @Param('date') dateStr: string,
    @Body() dto: MutateDeliveryDto,
  ) {
    const customerId = req.user.sub;
    return this.subscriptionsService.mutateDelivery(id, dateStr, dto, customerId);
  }

  @Post(':id/pause')
  @UseGuards(JwtCustomerGuard)
  async pauseSubscription(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: PauseSubscriptionDto,
  ) {
    const customerId = req.user.sub;
    return this.subscriptionsService.pauseSubscription(id, dto, customerId);
  }

  @Post(':id/resume')
  @UseGuards(JwtCustomerGuard)
  async resumeSubscription(@Req() req: any, @Param('id') id: string) {
    const customerId = req.user.sub;
    return this.subscriptionsService.resumeSubscription(id, customerId);
  }

  @Post(':id/skip')
  @UseGuards(JwtCustomerGuard)
  async skipDelivery(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: SkipDeliveryDto,
  ) {
    const customerId = req.user.sub;
    return this.subscriptionsService.mutateDelivery(id, dto.deliveryDate, { action: 'SKIP' }, customerId);
  }

  @Get(':id/renewal-eligibility')
  @UseGuards(JwtCustomerGuard)
  async getRenewalEligibility(@Req() req: any, @Param('id') id: string) {
    const customerId = req.user.sub;
    const eligibility = await this.subscriptionsService.getRenewalEligibility(id, customerId);
    return { success: true, data: eligibility };
  }

  @Post(':id/renew')
  @UseGuards(JwtCustomerGuard)
  async renewSubscription(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: RenewSubscriptionDto,
  ) {
    const customerId = req.user.sub;
    return this.subscriptionsService.renewSubscription(id, dto, customerId);
  }
}

@Controller('api/v1/admin/subscriptions')
@UseGuards(AdminRbacGuard)
@Roles('Owner/Admin')
export class AdminSubscriptionsController {
  constructor(private readonly subscriptionsService: SubscriptionsService) {}

  @Get('dashboard')
  async getDashboardMetrics() {
    const metrics = await this.subscriptionsService.getAdminDashboardMetrics();
    return { success: true, data: metrics };
  }

  @Get()
  async getAllSubscriptions(@Query('status') status?: string, @Query('search') search?: string) {
    const list = await this.subscriptionsService.getAllSubscriptions({ status, search });
    return { success: true, data: list };
  }

  @Get('rules')
  async getRules() {
    const rules = await this.subscriptionsService.getRules();
    return { success: true, data: rules };
  }

  @Get('settings/gst')
  async getGstRate() {
    const rate = await this.subscriptionsService.getGstRatePercent();
    return { success: true, gstRatePercent: rate };
  }

  @Patch('settings/gst')
  async updateGstRate(@Body() dto: AdminUpdateGstDto) {
    const res = await this.subscriptionsService.updateGstRatePercent(dto.ratePercent);
    return { success: true, ...res };
  }

  @Get(':id')
  async getSubscriptionById(@Param('id') id: string) {
    const details = await this.subscriptionsService.getSubscriptionDetails(id, undefined, true);
    return { success: true, data: details };
  }

  @Patch(':id/activate')
  async activateSubscription(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: AdminActivateSubscriptionDto,
  ) {
    const adminUser = req.adminUser;
    return this.subscriptionsService.activateSubscription(id, adminUser, dto);
  }

  @Post('plans')
  async createPlan(@Body() dto: AdminCreatePlanDto) {
    const plan = await this.subscriptionsService.createPlan(dto);
    return { success: true, data: plan };
  }

  @Patch('plans/:id')
  async updatePlan(@Param('id') id: string, @Body() dto: AdminUpdatePlanDto) {
    const plan = await this.subscriptionsService.updatePlan(id, dto);
    return { success: true, data: plan };
  }
}
