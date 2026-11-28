import { IsBoolean, IsNotEmpty, IsNumber, IsOptional, IsString, Min } from 'class-validator';

export class UpdateDeliveryConfigDto {
  @IsOptional()
  @IsBoolean()
  deliveryRadiusEnabled?: boolean;

  @IsOptional()
  @IsNumber()
  @Min(1)
  deliveryRadiusKm?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  deliveryChargeAmount?: number;
}

export class ValidateAddressDto {
  @IsNotEmpty()
  @IsNumber()
  latitude: number;

  @IsNotEmpty()
  @IsNumber()
  longitude: number;
}

export class CreateAddressDto {
  @IsNotEmpty()
  @IsString()
  label: string;

  @IsNotEmpty()
  @IsString()
  flatHouse: string;

  @IsNotEmpty()
  @IsString()
  streetLandmark: string;

  @IsNotEmpty()
  @IsString()
  postalCode: string;

  @IsNotEmpty()
  @IsNumber()
  latitude: number;

  @IsNotEmpty()
  @IsNumber()
  longitude: number;

  @IsNotEmpty()
  @IsString()
  contactPhone: string;

  @IsOptional()
  isDefault?: boolean;
}

export class UpdateAddressDto {
  @IsOptional()
  @IsString()
  label?: string;

  @IsOptional()
  @IsString()
  flatHouse?: string;

  @IsOptional()
  @IsString()
  streetLandmark?: string;

  @IsOptional()
  @IsString()
  postalCode?: string;

  @IsOptional()
  @IsNumber()
  latitude?: number;

  @IsOptional()
  @IsNumber()
  longitude?: number;

  @IsOptional()
  @IsString()
  contactPhone?: string;

  @IsOptional()
  isDefault?: boolean;
}
