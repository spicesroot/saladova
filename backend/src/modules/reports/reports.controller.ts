import { Controller, Get, Query, UseGuards, Res } from '@nestjs/common';
import { ReportsService } from './reports.service';
import { ReportQueryDto } from './reports.dto';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';
import { Response } from 'express';

@Controller('api/v1/admin/reports')
@UseGuards(AdminRbacGuard)
@Roles('Owner/Admin')
export class ReportsController {
  constructor(private readonly reportsService: ReportsService) {}

  @Get('sales')
  async getSalesReports(@Query() query: ReportQueryDto) {
    const data = await this.reportsService.getSalesReports(query);
    return { success: true, data };
  }

  @Get('subscriptions')
  async getSubscriptionReports(@Query() query: ReportQueryDto) {
    const data = await this.reportsService.getSubscriptionReports(query);
    return { success: true, data };
  }

  @Get('products')
  async getProductReports(@Query() query: ReportQueryDto) {
    const data = await this.reportsService.getProductReports(query);
    return { success: true, data };
  }

  @Get('inventory')
  async getInventoryReports() {
    const data = await this.reportsService.getInventoryReports();
    return { success: true, data };
  }

  @Get('kitchen')
  async getKitchenReports(@Query() query: ReportQueryDto) {
    const data = await this.reportsService.getKitchenReports(query);
    return { success: true, data };
  }

  @Get('customers')
  async getCustomerReports(@Query() query: ReportQueryDto) {
    const data = await this.reportsService.getCustomerReports(query);
    return { success: true, data };
  }

  @Get('export')
  async exportReport(
    @Query('type') type: string,
    @Query() query: ReportQueryDto,
    @Res() res: Response,
  ) {
    const reportType = type || query.type || 'sales';
    const csvContent = await this.reportsService.exportReportCsv(reportType, query);
    res.setHeader('Content-Type', 'text/csv');
    res.setHeader('Content-Disposition', `attachment; filename="saladova_${reportType}_report.csv"`);
    return res.send(csvContent);
  }
}
