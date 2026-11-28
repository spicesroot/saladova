import { IsNotEmpty, IsString, IsOptional, IsBoolean } from 'class-validator';

export class UpdateNotificationTemplateDto {
  @IsOptional()
  @IsString()
  titleTemplate?: string;

  @IsOptional()
  @IsString()
  bodyTemplate?: string;

  @IsOptional()
  @IsString()
  channel?: string;

  @IsOptional()
  @IsBoolean()
  isEnabled?: boolean;
}

export class QueryNotificationLogsDto {
  @IsOptional()
  @IsString()
  eventCode?: string;

  @IsOptional()
  @IsString()
  customerId?: string;

  @IsOptional()
  limit?: number;
}
