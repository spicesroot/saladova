import { IsNotEmpty, IsArray, IsString, IsNumber, IsOptional, ValidateNested, Min } from 'class-validator';
import { Type } from 'class-transformer';

export class OrderItemInputDto {
  @IsOptional()
  @IsString()
  productId?: string;

  @IsOptional()
  @IsString()
  sku?: string;

  @IsOptional()
  @IsString()
  name?: string;

  @IsOptional()
  @IsNumber()
  unitPrice?: number;

  @IsNumber()
  @Min(0.1)
  quantity: number;

  @IsOptional()
  customConfiguration?: any;
}

export class CreateOrderDto {
  @IsOptional()
  @IsString()
  deliveryAddressId?: string;

  @IsOptional()
  @IsString()
  customerAddress?: string;

  @IsOptional()
  @IsString()
  customerPhone?: string;

  @IsOptional()
  @IsString()
  customerName?: string;

  @IsOptional()
  @IsNumber()
  latitude?: number;

  @IsOptional()
  @IsNumber()
  longitude?: number;

  @IsOptional()
  @IsString()
  pincode?: string;

  @IsOptional()
  @IsString()
  deliverySlotId?: string;

  @IsOptional()
  @IsString()
  deliveryDate?: string; // YYYY-MM-DD

  @IsOptional()
  @IsString()
  deliveryPreference?: 'DELIVER_NOW' | 'SCHEDULED';

  @IsOptional()
  @IsString()
  deliveryInstructions?: string;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => OrderItemInputDto)
  items: OrderItemInputDto[];

  @IsOptional()
  @IsString()
  couponCode?: string;

  @IsOptional()
  @IsString()
  paymentMethod?: string;

  @IsOptional()
  @IsString()
  idempotencyKey?: string;
}

export class ValidateCouponDto {
  @IsNotEmpty()
  @IsString()
  code: string;

  @IsNumber()
  @Min(0)
  subtotal: number;
}

export class CancelOrderDto {
  @IsOptional()
  @IsString()
  reason?: string;
}

export class RequestReturnDto {
  @IsNotEmpty()
  @IsString()
  reason: string;
}
