import { IsNotEmpty, IsPhoneNumber, IsString, Length, IsOptional, IsEmail, IsEnum, ValidateIf } from 'class-validator';

export class SendOtpDto {
  @IsNotEmpty()
  @IsString()
  phone: string;
}

export class VerifyOtpDto {
  @IsNotEmpty()
  @IsString()
  phone: string;

  @IsNotEmpty()
  @IsString()
  @Length(6, 6)
  otp: string;
}

export enum WellnessGoalDto {
  EVERYDAY_WELLNESS = 'EVERYDAY_WELLNESS',
  PROTEIN_FOCUS = 'PROTEIN_FOCUS',
  LIGHTER_MEALS = 'LIGHTER_MEALS',
  FIBRE_FOCUS = 'FIBRE_FOCUS',
  PLANT_POWERED = 'PLANT_POWERED',
  BALANCED_EATING = 'BALANCED_EATING',
  MY_OWN_CHOICE = 'MY_OWN_CHOICE',
  WEIGHT_MANAGEMENT = 'WEIGHT_MANAGEMENT',
}

export class CompleteProfileDto {
  @IsNotEmpty()
  @IsString()
  fullName: string;

  @IsOptional()
  @IsEmail()
  email?: string;

  @IsOptional()
  @IsEnum(WellnessGoalDto)
  wellnessGoal?: WellnessGoalDto;
}

export class UpdateCustomerProfileDto {
  @IsOptional()
  @IsString()
  fullName?: string;

  @IsOptional()
  @ValidateIf((o) => o.email !== null && o.email !== undefined && o.email !== '')
  @IsEmail()
  email?: string | null;

  @IsOptional()
  @IsEnum(WellnessGoalDto)
  wellnessGoal?: WellnessGoalDto;
}

export class RefreshTokenDto {
  @IsNotEmpty()
  @IsString()
  refreshToken: string;
}

export class AdminSendOtpDto {
  @IsNotEmpty()
  @IsString()
  phone: string;
}

export class AdminVerifyOtpDto {
  @IsNotEmpty()
  @IsString()
  phone: string;

  @IsNotEmpty()
  @IsString()
  @Length(6, 6)
  otp: string;
}

export class AdminRefreshTokenDto {
  @IsNotEmpty()
  @IsString()
  refreshToken: string;
}

export class AdminPasswordLoginDto {
  @IsOptional()
  @IsEmail()
  email?: string;

  @IsOptional()
  @IsString()
  identifier?: string;

  @IsNotEmpty()
  @IsString()
  password: string;
}

export class AdminMfaVerifyDto {
  @IsNotEmpty()
  @IsString()
  mfaToken: string;

  @IsNotEmpty()
  @IsString()
  code: string;
}

export class AdminMfaSetupStartDto {
  @IsNotEmpty()
  @IsString()
  mfaToken: string;
}

export class AdminMfaSetupConfirmDto {
  @IsNotEmpty()
  @IsString()
  mfaToken: string;

  @IsNotEmpty()
  @IsString()
  @Length(6, 6)
  code: string;
}

export class AdminMfaEnrollConfirmDto {
  @IsNotEmpty()
  @IsString()
  @Length(6, 6)
  code: string;
}
