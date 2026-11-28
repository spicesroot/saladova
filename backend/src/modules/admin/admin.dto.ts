import { IsNotEmpty, IsString, IsOptional, IsEmail, IsObject, IsBoolean } from 'class-validator';

export class UpdateOrderStatusDto {
  @IsNotEmpty()
  @IsString()
  status:
    | 'RECEIVED'
    | 'CONFIRMED'
    | 'QUEUED'
    | 'PREPARING'
    | 'QUALITY_CHECK'
    | 'READY_FOR_DISPATCH'
    | 'DISPATCHED'
    | 'DELIVERED'
    | 'CANCELLED';

  @IsOptional()
  @IsString()
  notes?: string;
}

export class CreateAdminUserDto {
  @IsNotEmpty()
  @IsString()
  phone: string;

  @IsNotEmpty()
  @IsString()
  fullName: string;

  @IsNotEmpty()
  @IsString()
  roleId: string;

  @IsOptional()
  @IsEmail()
  email?: string;
}

export class UpdateAdminUserStatusDto {
  @IsNotEmpty()
  @IsBoolean()
  isActive: boolean;
}

export class UpdateRolePermissionsDto {
  @IsNotEmpty()
  @IsObject()
  permissions: Record<string, any>;
}

export class QueryAdminOrdersDto {
  @IsOptional()
  @IsString()
  search?: string;

  @IsOptional()
  @IsString()
  status?: string;

  @IsOptional()
  @IsString()
  paymentStatus?: string;

  @IsOptional()
  @IsString()
  date?: string; // YYYY-MM-DD

  @IsOptional()
  @IsString()
  slotId?: string;

  @IsOptional()
  page?: number;

  @IsOptional()
  limit?: number;
}
