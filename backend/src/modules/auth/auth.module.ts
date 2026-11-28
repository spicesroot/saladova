import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthService } from './auth.service';
import { AuthController } from './auth.controller';
import { OtpSmsProvider } from './sms.provider';
import { JwtCustomerGuard } from '../../common/guards/jwt-customer.guard';
import { AdminRbacGuard } from '../../common/guards/admin-rbac.guard';

@Module({
  imports: [
    JwtModule.register({
      secret: process.env.JWT_ACCESS_SECRET || 'saladova-access-secret-2026',
      signOptions: { expiresIn: '15m' },
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, OtpSmsProvider, JwtCustomerGuard, AdminRbacGuard],
  exports: [AuthService, OtpSmsProvider, JwtModule, JwtCustomerGuard, AdminRbacGuard],
})
export class AuthModule {}
