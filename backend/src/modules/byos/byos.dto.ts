import { Type } from 'class-transformer';
import {
  ArrayMinSize,
  IsArray,
  IsNotEmpty,
  IsNumber,
  IsPositive,
  IsString,
  Min,
  ValidateNested,
} from 'class-validator';

export class IngredientSelectionDto {
  @IsNotEmpty()
  @IsString()
  ingredientId!: string;

  @Type(() => Number)
  @IsNumber()
  @Min(0.5)
  portions!: number;
}

export class CalculateByosDto {
  @IsArray()
  @ArrayMinSize(1)
  @ValidateNested({ each: true })
  @Type(() => IngredientSelectionDto)
  selections!: IngredientSelectionDto[];
}

export class UpdateByosSettingsDto {
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @IsPositive()
  baseSaladPrice!: number;
}
