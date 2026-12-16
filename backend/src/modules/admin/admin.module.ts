import { Module } from '@nestjs/common';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { PrismaModule } from '../prisma/prisma.module';
import { InventoryModule } from '../inventory/inventory.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { OperationsModule } from '../operations/operations.module';
import { SubscriptionsModule } from '../subscriptions/subscriptions.module';
import { ReportsModule } from '../reports/reports.module';
import { JwtModule } from '@nestjs/jwt';

@Module({
  imports: [
    PrismaModule,
    InventoryModule,
    NotificationsModule,
    OperationsModule,
    SubscriptionsModule,
    ReportsModule,
    JwtModule.register({
      secret: process.env.JWT_ACCESS_SECRET || 'saladova-access-secret-2026',
    }),
  ],
  controllers: [AdminController],
  providers: [AdminService],
  exports: [AdminService],
})
export class AdminModule {}
