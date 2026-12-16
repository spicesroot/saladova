import { IsNotEmpty, IsString, IsOptional, IsNumber, IsArray, IsEnum, IsBoolean, Min } from 'class-validator';
import { BusinessDivisionDto } from '../inventory/inventory.dto';

export class UpdateKitchenConfigDto {
  @IsOptional()
  @IsString()
  name?: string;

  @IsOptional()
  @IsNumber()
  serviceRadiusKm?: number;

  @IsOptional()
  @IsNumber()
  dailyCapacityOrders?: number;

  @IsOptional()
  @IsString()
  openingTime?: string;

  @IsOptional()
  @IsString()
  closingTime?: string;

  @IsOptional()
  operatingDays?: number[];
}

export class GenerateBatchDto {
  @IsNotEmpty()
  @IsString()
  deliveryDate: string; // YYYY-MM-DD

  @IsNotEmpty()
  @IsString()
  deliverySlotId: string;
}

export class UpdateBatchStatusDto {
  @IsNotEmpty()
  @IsString()
  status: 'PLANNED' | 'IN_PREPARATION' | 'COMPLETED' | 'CANCELLED';

  @IsOptional()
  @IsString()
  notes?: string;
}

export class CreateSupplierDto {
  @IsNotEmpty()
  @IsString()
  code: string;

  @IsNotEmpty()
  @IsString()
  name: string;

  @IsOptional()
  @IsString()
  contactPerson?: string;

  @IsOptional()
  @IsString()
  phone?: string;

  @IsOptional()
  @IsString()
  email?: string;

  @IsOptional()
  @IsString()
  address?: string;

  @IsOptional()
  @IsString()
  postalCode?: string;

  @IsOptional()
  @IsString()
  paymentTerms?: string;

  @IsOptional()
  @IsString()
  notes?: string;

  @IsOptional()
  @IsArray()
  @IsEnum(BusinessDivisionDto, { each: true })
  divisions?: BusinessDivisionDto[];

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;
}

export class PurchaseOrderItemInputDto {
  @IsNotEmpty()
  @IsString()
  inventoryItemId: string;

  @IsNotEmpty()
  @IsNumber()
  @Min(0.01)
  orderedQuantity: number;

  @IsNotEmpty()
  @IsString()
  unitOfMeasure: string;

  @IsNotEmpty()
  @IsNumber()
  @Min(0)
  unitCost: number;
}

export class CreatePurchaseOrderDto {
  @IsNotEmpty()
  @IsString()
  supplierId: string;

  @IsOptional()
  @IsEnum(BusinessDivisionDto)
  division?: BusinessDivisionDto;

  @IsOptional()
  @IsString()
  expectedDeliveryDate?: string;

  @IsOptional()
  @IsNumber()
  taxAmount?: number;

  @IsOptional()
  @IsString()
  notes?: string;

  @IsNotEmpty()
  @IsArray()
  items: PurchaseOrderItemInputDto[];
}

export class UpdatePurchaseOrderDto {
  @IsOptional()
  @IsString()
  supplierId?: string;

  @IsOptional()
  @IsEnum(BusinessDivisionDto)
  division?: BusinessDivisionDto;

  @IsOptional()
  @IsString()
  expectedDeliveryDate?: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  taxAmount?: number;

  @IsOptional()
  @IsString()
  notes?: string;

  @IsOptional()
  @IsArray()
  items?: PurchaseOrderItemInputDto[];
}

export class ReceiveStockItemDto {
  @IsNotEmpty()
  @IsString()
  purchaseOrderItemId: string;

  @IsNotEmpty()
  @IsNumber()
  @Min(0.01)
  receivedQuantity: number;

  @IsOptional()
  @IsString()
  batchNumber?: string;

  @IsOptional()
  @IsString()
  expiryDate?: string;
}

export class ReceivePurchaseOrderDto {
  @IsNotEmpty()
  @IsArray()
  receivedItems: ReceiveStockItemDto[];

  @IsOptional()
  @IsString()
  notes?: string;

  @IsOptional()
  @IsString()
  receivedDate?: string;
}

export class CreateDeliveryPersonnelDto {
  @IsNotEmpty()
  @IsString()
  agentId: string;

  @IsNotEmpty()
  @IsString()
  name: string;

  @IsNotEmpty()
  @IsString()
  phone: string;

  @IsOptional()
  @IsString()
  vehicleType?: string;
}

export class AssignDeliveryDto {
  @IsOptional()
  @IsString()
  orderId?: string;

  @IsOptional()
  @IsString()
  subscriptionDeliveryId?: string;

  @IsNotEmpty()
  @IsString()
  deliveryPersonnelId: string;

  @IsOptional()
  @IsString()
  deliveryNotes?: string;
}

export class UpdateDeliveryAssignmentStatusDto {
  @IsNotEmpty()
  @IsString()
  status: 'ASSIGNED' | 'PICKED_UP' | 'OUT_FOR_DELIVERY' | 'DELIVERED' | 'FAILED' | 'RETURNED';

  @IsOptional()
  @IsString()
  failureReason?: string;

  @IsOptional()
  @IsString()
  deliveryNotes?: string;
}
