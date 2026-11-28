import { Controller, Get, Patch, Param, Body, Query, UseGuards, Req } from '@nestjs/common';
import { CustomerService } from './customer.service';
import { QueryCustomersDto, UpdateCustomerStatusDto } from './customer.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/admin/customers')
@UseGuards(AdminRbacGuard)
export class CustomerController {
  constructor(private readonly customerService: CustomerService) {}

  @Get()
  @Roles('Owner/Admin', 'Staff')
  async getAllCustomers(@Query() query: QueryCustomersDto) {
    return this.customerService.getAllCustomers(query);
  }

  @Get(':id')
  @Roles('Owner/Admin', 'Staff')
  async getCustomerById(@Param('id') id: string) {
    return this.customerService.getCustomerById(id);
  }

  @Patch(':id/status')
  @Roles('Owner/Admin')
  async updateCustomerStatus(
    @Param('id') id: string,
    @Body() dto: UpdateCustomerStatusDto,
    @Req() req: any,
  ) {
    const adminUserId = req.adminUser.sub;
    return this.customerService.updateCustomerStatus(id, dto, adminUserId);
  }
}
