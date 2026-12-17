import { Controller, Get, Post, Patch, Delete, Body, Param, Query, UseGuards, Req } from '@nestjs/common';
import { DeliveryService } from './delivery.service';
import { ValidateAddressDto, CreateAddressDto, UpdateAddressDto } from './delivery.dto';
import { JwtCustomerGuard } from '../../common/guards/jwt-customer.guard';

@Controller('api/v1/delivery')
export class DeliveryController {
  constructor(private readonly deliveryService: DeliveryService) {}

  @Post('validate-eligibility')
  async validateEligibility(@Body() dto: ValidateAddressDto) {
    const result = await this.deliveryService.validateEligibility(dto);
    return { success: true, data: result };
  }

  @Post('addresses')
  @UseGuards(JwtCustomerGuard)
  async createAddress(@Req() req: any, @Body() dto: CreateAddressDto) {
    const customerId = req.user.sub;
    const address = await this.deliveryService.createCustomerAddress(customerId, dto);
    return { success: true, data: address };
  }

  @Get('addresses')
  @UseGuards(JwtCustomerGuard)
  async getAddresses(@Req() req: any) {
    const customerId = req.user.sub;
    const addresses = await this.deliveryService.getCustomerAddresses(customerId);
    return { success: true, data: addresses };
  }

  @Patch('addresses/:id')
  @UseGuards(JwtCustomerGuard)
  async updateAddress(
    @Req() req: any,
    @Param('id') id: string,
    @Body() dto: UpdateAddressDto,
  ) {
    const customerId = req.user.sub;
    const address = await this.deliveryService.updateCustomerAddress(customerId, id, dto);
    return { success: true, data: address };
  }

  @Delete('addresses/:id')
  @UseGuards(JwtCustomerGuard)
  async deleteAddress(@Req() req: any, @Param('id') id: string) {
    const customerId = req.user.sub;
    return this.deliveryService.deleteCustomerAddress(customerId, id);
  }

  @Get('config')
  async getDeliveryConfig() {
    const config = await this.deliveryService.getDeliveryConfig();
    return { success: true, data: config };
  }

  @Get('shipping-zones')
  async getShippingZones() {
    const zones = await this.deliveryService.getShippingZones(false);
    return { success: true, data: zones };
  }

  @Get('shipping-quote')
  async getShippingQuote(
    @Query('pincode') pincode?: string,
    @Query('state') state?: string,
    @Query('subtotal') subtotal?: string,
  ) {
    const quote = await this.deliveryService.calculateShippingQuote({
      pincode,
      state,
      subtotal: subtotal !== undefined ? Number(subtotal) : 0,
    });
    return { success: true, data: quote };
  }
}
