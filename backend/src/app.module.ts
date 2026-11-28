import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { AppController } from './app.controller';
import { PrismaModule } from './modules/prisma/prisma.module';
import { AuthModule } from './modules/auth/auth.module';
import { VisibilityModule } from './modules/visibility/visibility.module';
import { CatalogModule } from './modules/catalog/catalog.module';
import { ByosModule } from './modules/byos/byos.module';
import { DeliveryModule } from './modules/delivery/delivery.module';
import { OrdersModule } from './modules/orders/orders.module';
import { SubscriptionsModule } from './modules/subscriptions/subscriptions.module';
import { AdminModule } from './modules/admin/admin.module';
import { CustomerModule } from './modules/customer/customer.module';
import { InventoryModule } from './modules/inventory/inventory.module';
import { OperationsModule } from './modules/operations/operations.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { ReportsModule } from './modules/reports/reports.module';
import { MediaModule } from './modules/media/media.module';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: '.env',
    }),
    PrismaModule,
    AuthModule,
    VisibilityModule,
    CatalogModule,
    ByosModule,
    DeliveryModule,
    OrdersModule,
    SubscriptionsModule,
    AdminModule,
    CustomerModule,
    InventoryModule,
    OperationsModule,
    NotificationsModule,
    ReportsModule,
    MediaModule,
  ],
  controllers: [AppController],
})
export class AppModule {}
