import { IsNotEmpty, IsString, IsNumber, IsOptional, IsEnum, Min } from 'class-validator';

export enum BusinessDivisionDto {
  SALADOVA_FRESH = 'SALADOVA_FRESH',
  SPICES_ROOTS_PANTRY = 'SPICES_ROOTS_PANTRY',
}

export enum InventoryMovementTypeDto {
  STOCK_RECEIVED = 'STOCK_RECEIVED',
  STOCK_ADJUSTMENT = 'STOCK_ADJUSTMENT',
  STOCK_RESERVED = 'STOCK_RESERVED',
  STOCK_CONSUMED = 'STOCK_CONSUMED',
  STOCK_RELEASED = 'STOCK_RELEASED',
  STOCK_WASTAGE = 'STOCK_WASTAGE',
  STOCK_EXPIRY = 'STOCK_EXPIRY',
  STOCK_CORRECTION = 'STOCK_CORRECTION',
}

export class CreateInventoryItemDto {
  @IsNotEmpty()
  @IsString()
  sku: string;

  @IsNotEmpty()
  @IsString()
  name: string;

  @IsOptional()
  @IsEnum(BusinessDivisionDto)
  division?: BusinessDivisionDto;

  @IsNotEmpty()
  @IsString()
  category: string;

  @IsNotEmpty()
  @IsString()
  unitOfMeasure: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  currentStock?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  reorderLevel?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  maxStock?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  unitCost?: number;

  @IsOptional()
  @IsString()
  storageInstructions?: string;

  @IsOptional()
  @IsString()
  supplierId?: string;
}

export class UpdateInventoryItemDto {
  @IsOptional()
  @IsString()
  name?: string;

  @IsOptional()
  @IsEnum(BusinessDivisionDto)
  division?: BusinessDivisionDto;

  @IsOptional()
  @IsString()
  category?: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  reorderLevel?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  maxStock?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  unitCost?: number;

  @IsOptional()
  @IsString()
  storageInstructions?: string;

  @IsOptional()
  @IsString()
  supplierId?: string;
}

export class ManualStockAdjustmentDto {
  @IsNotEmpty()
  @IsString()
  inventoryItemId: string;

  @IsNotEmpty()
  @IsEnum(InventoryMovementTypeDto)
  movementType: InventoryMovementTypeDto;

  @IsNotEmpty()
  @IsNumber()
  quantityDelta: number; // positive for addition/receipt, negative for wastage/expiry/correction

  @IsOptional()
  @IsString()
  unitOfMeasure?: string;

  @IsNotEmpty()
  @IsString()
  reason: string;

  @IsOptional()
  @IsString()
  batchNumber?: string;

  @IsOptional()
  @IsString()
  expiryDate?: string;
}

export class RecipeIngredientDto {
  @IsNotEmpty()
  @IsString()
  inventoryItemId: string;

  @IsNotEmpty()
  @IsNumber()
  @Min(0.01)
  quantityPerPortion: number;

  @IsNotEmpty()
  @IsString()
  unitOfMeasure: string;
}

export class CreateRecipeDto {
  @IsNotEmpty()
  @IsString()
  productId: string;

  @IsOptional()
  @IsString()
  notes?: string;

  @IsNotEmpty()
  ingredients: RecipeIngredientDto[];
}
