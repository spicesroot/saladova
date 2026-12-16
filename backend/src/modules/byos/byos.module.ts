import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { CatalogModule } from '../catalog/catalog.module';
import { AdminByosController, ByosController } from './byos.controller';
import { ByosService } from './byos.service';

@Module({
  imports: [AuthModule, CatalogModule],
  controllers: [ByosController, AdminByosController],
  providers: [ByosService],
  exports: [ByosService],
})
export class ByosModule {}
