import { IsNotEmpty, IsEnum, IsOptional, IsString, IsObject } from 'class-validator';

export enum VisibilityStateDto {
  SHOW = 'SHOW',
  HIDE = 'HIDE',
  ENABLE = 'ENABLE',
  DISABLE = 'DISABLE',
  ADMIN_ONLY = 'ADMIN_ONLY',
}

export enum ComponentTypeDto {
  PAGE = 'PAGE',
  SECTION = 'SECTION',
  CARD = 'CARD',
  BUTTON = 'BUTTON',
  NAV_ITEM = 'NAV_ITEM',
  CATEGORY = 'CATEGORY',
  PRODUCT = 'PRODUCT',
  MEAL = 'MEAL',
  INGREDIENT = 'INGREDIENT',
  FORM_FIELD = 'FORM_FIELD',
}

export class UpdateVisibilityDto {
  @IsNotEmpty()
  @IsEnum(VisibilityStateDto)
  currentState: VisibilityStateDto;

  @IsOptional()
  @IsObject()
  platformOverrides?: Record<string, VisibilityStateDto>;
}

export class RegisterComponentDto {
  @IsNotEmpty()
  @IsString()
  componentKey: string;

  @IsNotEmpty()
  @IsEnum(ComponentTypeDto)
  componentType: ComponentTypeDto;

  @IsOptional()
  @IsEnum(VisibilityStateDto)
  currentState?: VisibilityStateDto;

  @IsOptional()
  @IsString()
  parentKey?: string;
}
