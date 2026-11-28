import { IsEnum, IsNotEmpty, IsOptional, IsString } from 'class-validator';

export enum CustomerStatusDto {
  ACTIVE = 'ACTIVE',
  INACTIVE = 'INACTIVE',
  SUSPENDED = 'SUSPENDED',
  BLOCKED = 'BLOCKED',
}

export class UpdateCustomerStatusDto {
  @IsNotEmpty()
  @IsEnum(CustomerStatusDto)
  status: CustomerStatusDto;

  @IsNotEmpty()
  @IsString()
  reason: string;
}

export class QueryCustomersDto {
  @IsOptional()
  @IsString()
  search?: string;

  @IsOptional()
  @IsEnum(CustomerStatusDto)
  status?: CustomerStatusDto;

  @IsOptional()
  page?: number;

  @IsOptional()
  limit?: number;
}

export class SaveProductDto {
  @IsNotEmpty()
  @IsString()
  productId: string;
}
