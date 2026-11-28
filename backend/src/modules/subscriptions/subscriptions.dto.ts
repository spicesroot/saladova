import { IsNotEmpty, IsString, IsEnum, IsOptional, IsObject, IsArray, IsNumber, Min } from 'class-validator';

export enum SubscriptionDurationModelDto {
  CALENDAR_DAYS = 'CALENDAR_DAYS',
  DELIVERY_COUNT = 'DELIVERY_COUNT',
}

export enum MealSelectionModelDto {
  INDIVIDUAL_DAILY = 'INDIVIDUAL_DAILY',
  REPEAT_PATTERN = 'REPEAT_PATTERN',
}

export class CreateSubscriptionDto {
  @IsNotEmpty()
  @IsString()
  planId: string;

  @IsNotEmpty()
  @IsString()
  startDate: string; // YYYY-MM-DD

  @IsNotEmpty()
  @IsString()
  deliverySlotId: string;

  @IsNotEmpty()
  @IsEnum(MealSelectionModelDto)
  mealSelectionModel: MealSelectionModelDto;

  @IsOptional()
  @IsString()
  wellnessGoal?: string;

  @IsOptional()
  @IsString()
  customerPhone?: string;

  @IsOptional()
  @IsString()
  customerName?: string;

  @IsOptional()
  @IsString()
  deliveryAddressId?: string;

  @IsOptional()
  @IsString()
  customerAddress?: string;

  @IsOptional()
  @IsString()
  pincode?: string;

  @IsOptional()
  @IsNumber()
  latitude?: number;

  @IsOptional()
  @IsNumber()
  longitude?: number;

  @IsOptional()
  @IsString()
  paymentMethod?: string;

  @IsOptional()
  @IsObject()
  repeatPatternConfig?: any;

  @IsOptional()
  @IsArray()
  dailyMeals?: Array<{ date: string; mealSnapshot: any }>;
}

export class CalculatePriceDto {
  @IsNotEmpty()
  @IsString()
  planId: string;

  @IsOptional()
  @IsString()
  couponCode?: string;
}

export class PreviewScheduleDto {
  @IsNotEmpty()
  @IsString()
  planId: string;

  @IsNotEmpty()
  @IsString()
  startDate: string;

  @IsOptional()
  @IsString()
  deliverySlotId?: string;

  @IsNotEmpty()
  @IsEnum(MealSelectionModelDto)
  mealSelectionModel: MealSelectionModelDto;

  @IsOptional()
  @IsObject()
  repeatPatternConfig?: any;

  @IsOptional()
  @IsArray()
  dailyMeals?: Array<{ date: string; mealSnapshot: any }>;
}

export class MutateDeliveryDto {
  @IsNotEmpty()
  @IsString()
  action: 'PAUSE' | 'SKIP' | 'SWAP_MEAL' | 'RESUME';

  @IsOptional()
  newMealSnapshot?: any;
}

export class PauseSubscriptionDto {
  @IsNotEmpty()
  @IsString()
  startDate: string; // YYYY-MM-DD

  @IsNotEmpty()
  @IsString()
  endDate: string; // YYYY-MM-DD

  @IsOptional()
  @IsString()
  reason?: string;
}

export class SkipDeliveryDto {
  @IsNotEmpty()
  @IsString()
  deliveryDate: string; // YYYY-MM-DD

  @IsOptional()
  @IsString()
  reason?: string;
}

export class RenewSubscriptionDto {
  @IsOptional()
  @IsString()
  planId?: string;

  @IsOptional()
  @IsString()
  paymentMethod?: string;
}

export class AdminCreatePlanDto {
  @IsNotEmpty()
  @IsString()
  code: string;

  @IsNotEmpty()
  @IsString()
  name: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsNotEmpty()
  @IsEnum(SubscriptionDurationModelDto)
  durationModel: SubscriptionDurationModelDto;

  @IsNumber()
  @Min(1)
  totalEntitlement: number;

  @IsNumber()
  @Min(1)
  validityDays: number;

  @IsNumber()
  @Min(0)
  basePrice: number;

  @IsOptional()
  @IsNumber()
  discountPercentage?: number;

  @IsOptional()
  includedMealOptions?: any;

  @IsOptional()
  @IsNumber()
  deliveryFee?: number;

  @IsOptional()
  @IsNumber()
  displayOrder?: number;

  @IsOptional()
  isFeatured?: boolean;

  @IsOptional()
  @IsString()
  terms?: string;
}

export class AdminUpdatePlanDto {
  @IsOptional()
  @IsString()
  name?: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsOptional()
  @IsNumber()
  basePrice?: number;

  @IsOptional()
  @IsNumber()
  discountPercentage?: number;

  @IsOptional()
  @IsNumber()
  totalEntitlement?: number;

  @IsOptional()
  @IsNumber()
  validityDays?: number;

  @IsOptional()
  isActive?: boolean;

  @IsOptional()
  isFeatured?: boolean;
}

export class AdminActivateSubscriptionDto {
  @IsOptional()
  @IsString()
  paymentReference?: string;

  @IsOptional()
  @IsString()
  paymentMethod?: string;

  @IsOptional()
  @IsString()
  adminNotes?: string;
}

export class AdminUpdateGstDto {
  @IsNotEmpty()
  @IsNumber()
  @Min(0)
  ratePercent: number;
}
