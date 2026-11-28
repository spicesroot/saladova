import { Controller, Get, Post, Delete, Body, Param, UseGuards, Req } from '@nestjs/common';
import { CustomerService } from './customer.service';
import { SaveProductDto } from './customer.dto';
import { JwtCustomerGuard } from '../../common/guards/jwt-customer.guard';

@Controller('api/v1/customer')
@UseGuards(JwtCustomerGuard)
export class CustomerSelfController {
  constructor(private readonly customerService: CustomerService) {}

  @Get('saved-products')
  async getSavedProducts(@Req() req: any) {
    const customerId = req.user.sub;
    const saved = await this.customerService.getSavedProducts(customerId);
    return { success: true, data: saved };
  }

  @Post('saved-products')
  async saveProduct(@Req() req: any, @Body() dto: SaveProductDto) {
    const customerId = req.user.sub;
    return this.customerService.saveProduct(customerId, dto.productId);
  }

  @Delete('saved-products/:productId')
  async removeSavedProduct(@Req() req: any, @Param('productId') productId: string) {
    const customerId = req.user.sub;
    return this.customerService.removeSavedProduct(customerId, productId);
  }
}
