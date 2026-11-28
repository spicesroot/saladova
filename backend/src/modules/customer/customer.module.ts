import { Module } from '@nestjs/common';
import { CustomerController } from './customer.controller';
import { CustomerSelfController } from './customer-self.controller';
import { CustomerService } from './customer.service';
import { PrismaModule } from '../prisma/prisma.module';
import { JwtModule } from '@nestjs/jwt';

@Module({
  imports: [
    PrismaModule,
    JwtModule.register({
      secret: process.env.JWT_ACCESS_SECRET || 'saladova-access-secret-2026',
    }),
  ],
  controllers: [CustomerController, CustomerSelfController],
  providers: [CustomerService],
  exports: [CustomerService],
})
export class CustomerModule {}
