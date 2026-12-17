import { Controller, Get, Post, Body, Param, UseGuards, Req, BadRequestException } from '@nestjs/common';
import { OrdersService } from './orders.service';
import { CancelOrderDto, CreateOrderDto, RequestReturnDto, ValidateCouponDto } from './orders.dto';
import { OptionalJwtCustomerGuard } from '../../common/guards/optional-jwt-customer.guard';
import { JwtCustomerGuard } from '../../common/guards/jwt-customer.guard';

@Controller('api/v1/orders')
export class OrdersController {
  constructor(private readonly ordersService: OrdersService) {}

  @Post('validate-coupon')
  async validateCoupon(@Body() dto: ValidateCouponDto) {
    const result = await this.ordersService.validateCoupon(dto);
    return { success: true, data: result };
  }

  @Post(['', 'create'])
  @UseGuards(OptionalJwtCustomerGuard)
  async createOrder(@Req() req: any, @Body() dto: CreateOrderDto) {
    let customerId = req.user?.sub || (dto as any).customerId;
    if (!customerId) {
      if (!dto.customerPhone) {
        throw new BadRequestException('Customer mobile phone is required for order placement.');
      }
      customerId = await this.ordersService.getOrCreateCustomerByPhone(
        dto.customerPhone,
        dto.customerName,
      );
    }
    return this.ordersService.createOrder(customerId, dto);
  }

  @Get('my-orders')
  @UseGuards(JwtCustomerGuard)
  async getMyOrders(@Req() req: any) {
    const customerId = req.user.sub;
    const orders = await this.ordersService.getCustomerOrders(customerId);
    return { success: true, data: orders };
  }

  @Get(':id')
  @UseGuards(JwtCustomerGuard)
  async getOrderById(@Req() req: any, @Param('id') id: string) {
    const customerId = req.user.sub;
    const order = await this.ordersService.getOrderById(id, customerId);
    return { success: true, data: order };
  }

  @Post(':id/cancel')
  @UseGuards(JwtCustomerGuard)
  async cancelOrder(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: CancelOrderDto,
  ) {
    const customerId = req.user.sub;
    const order = await this.ordersService.cancelCustomerOrder(id, customerId, dto.reason);
    return { success: true, message: 'Order cancelled.', data: order };
  }

  @Post(':id/return-request')
  @UseGuards(JwtCustomerGuard)
  async requestReturn(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: RequestReturnDto,
  ) {
    const customerId = req.user.sub;
    const order = await this.ordersService.requestCustomerReturn(id, customerId, dto.reason);
    return { success: true, message: 'Return request submitted.', data: order };
  }
}
