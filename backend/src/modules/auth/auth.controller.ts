import { Controller, Get, Post, Patch, Body, UseGuards, Req, HttpCode, HttpStatus } from '@nestjs/common';
import { AuthService } from './auth.service';
import {
  SendOtpDto,
  VerifyOtpDto,
  CompleteProfileDto,
  UpdateCustomerProfileDto,
  RefreshTokenDto,
  AdminSendOtpDto,
  AdminVerifyOtpDto,
  AdminRefreshTokenDto,
  AdminPasswordLoginDto,
  AdminMfaVerifyDto,
  AdminMfaSetupStartDto,
  AdminMfaSetupConfirmDto,
  AdminMfaEnrollConfirmDto,
} from './auth.dto';
import { JwtCustomerGuard } from '../../common/guards/jwt-customer.guard';
import { AdminRbacGuard } from '../../common/guards/admin-rbac.guard';

@Controller('api/v1/auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('customer/send-otp')
  @HttpCode(HttpStatus.OK)
  async sendOtp(@Body() dto: SendOtpDto) {
    return this.authService.sendOtp(dto);
  }

  @Post('customer/verify-otp')
  @HttpCode(HttpStatus.OK)
  async verifyOtp(@Body() dto: VerifyOtpDto) {
    return this.authService.verifyOtp(dto);
  }

  @Get('customer/me')
  @UseGuards(JwtCustomerGuard)
  @HttpCode(HttpStatus.OK)
  async getCustomerProfile(@Req() req: any) {
    const customerId = req.user.sub;
    return this.authService.getCustomerProfile(customerId);
  }

  @Post('customer/complete-profile')
  @UseGuards(JwtCustomerGuard)
  @HttpCode(HttpStatus.OK)
  async completeProfile(@Req() req: any, @Body() dto: CompleteProfileDto) {
    const customerId = req.user.sub;
    return this.authService.completeProfile(customerId, dto);
  }

  @Patch('customer/profile')
  @UseGuards(JwtCustomerGuard)
  @HttpCode(HttpStatus.OK)
  async updateCustomerProfile(@Req() req: any, @Body() dto: UpdateCustomerProfileDto) {
    const customerId = req.user.sub;
    return this.authService.updateCustomerProfile(customerId, dto);
  }

  @Post('customer/refresh-token')
  @HttpCode(HttpStatus.OK)
  async refreshToken(@Body() dto: RefreshTokenDto) {
    return this.authService.refreshCustomerToken(dto.refreshToken);
  }

  @Post('customer/logout')
  @UseGuards(JwtCustomerGuard)
  @HttpCode(HttpStatus.OK)
  async logoutCustomer(@Req() req: any) {
    const customerId = req.user.sub;
    return this.authService.logoutCustomer(customerId);
  }

  @Post('admin/send-otp')
  @HttpCode(HttpStatus.OK)
  async adminSendOtp(@Body() dto: AdminSendOtpDto, @Req() req: any) {
    return this.authService.adminSendOtp(dto, req.ip);
  }

  @Post('admin/verify-otp')
  @HttpCode(HttpStatus.OK)
  async adminVerifyOtp(@Body() dto: AdminVerifyOtpDto, @Req() req: any) {
    return this.authService.adminVerifyOtp(
      dto,
      req.ip,
      req.headers?.['user-agent']?.toString(),
    );
  }

  @Post('admin/refresh-token')
  @HttpCode(HttpStatus.OK)
  async adminRefreshToken(@Body() dto: AdminRefreshTokenDto) {
    return this.authService.adminRefreshToken(dto.refreshToken);
  }

  @Post('admin/logout')
  @UseGuards(AdminRbacGuard)
  @HttpCode(HttpStatus.OK)
  async adminLogout(@Req() req: any) {
    return this.authService.adminLogout(req.adminUser.sid, req.adminUser.sub, req.ip);
  }

  @Get('admin/me')
  @UseGuards(AdminRbacGuard)
  @HttpCode(HttpStatus.OK)
  async getAdminProfile(@Req() req: any) {
    return this.authService.getAdminProfile(req.adminUser.sub);
  }

  @Post('admin/login')
  @HttpCode(HttpStatus.OK)
  async adminPasswordLogin(@Body() dto: AdminPasswordLoginDto, @Req() req: any) {
    return this.authService.adminPasswordLogin(
      dto,
      req.ip,
      req.headers?.['user-agent']?.toString(),
    );
  }

  @Post('admin/mfa/verify')
  @HttpCode(HttpStatus.OK)
  async adminVerifyMfa(@Body() dto: AdminMfaVerifyDto, @Req() req: any) {
    return this.authService.adminVerifyMfa(
      dto,
      req.ip,
      req.headers?.['user-agent']?.toString(),
    );
  }

  @Post('admin/mfa/setup/start')
  @HttpCode(HttpStatus.OK)
  async adminStartMfaSetup(@Body() dto: AdminMfaSetupStartDto) {
    return this.authService.adminStartMfaSetup(dto.mfaToken);
  }

  @Post('admin/mfa/setup/confirm')
  @HttpCode(HttpStatus.OK)
  async adminConfirmMfaSetup(
    @Body() dto: AdminMfaSetupConfirmDto,
    @Req() req: any,
  ) {
    return this.authService.adminConfirmMfaSetup(
      dto.mfaToken,
      dto.code,
      req.ip,
      req.headers?.['user-agent']?.toString(),
    );
  }

  @Post('admin/mfa/enroll/start')
  @UseGuards(AdminRbacGuard)
  @HttpCode(HttpStatus.OK)
  async adminStartMfaEnrollment(@Req() req: any) {
    return this.authService.adminStartMfaEnrollment(req.adminUser.sub);
  }

  @Post('admin/mfa/enroll/confirm')
  @UseGuards(AdminRbacGuard)
  @HttpCode(HttpStatus.OK)
  async adminConfirmMfaEnrollment(
    @Body() dto: AdminMfaEnrollConfirmDto,
    @Req() req: any,
  ) {
    return this.authService.adminConfirmMfaEnrollment(
      req.adminUser.sub,
      dto.code,
      req.ip,
    );
  }
}
