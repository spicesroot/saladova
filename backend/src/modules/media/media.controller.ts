import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Put,
  Query,
  Req,
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Type } from 'class-transformer';
import {
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsObject,
  IsOptional,
  IsString,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';
import {
  HERO_BANNER_ACTION_TYPES,
  HeroBannerActionType,
  MAX_MEDIA_SIZE_BYTES,
  MediaService,
  SALADOVA_MEDIA_BUCKET,
  UploadedMediaFile,
} from './media.service';

class UploadMediaBodyDto {
  @IsString()
  folder!: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  replaceUrl?: string;
}

class DeleteMediaBodyDto {
  @IsString()
  @MaxLength(1000)
  urlOrPath!: string;
}

class UpdateWebsiteBannersDto {
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  heroBannerUrl?: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  subscriptionBannerUrl?: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  byosBannerUrl?: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  homepageStoryImageUrl?: string;
}

class HeroBannerSlideDto {
  @IsOptional()
  @IsString()
  @MaxLength(80)
  id?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  slotKey?: string;

  @IsString()
  @MaxLength(1000)
  imagePath!: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  imageAlignment?: string;

  @IsOptional()
  @IsString()
  @MaxLength(140)
  eyebrow?: string;

  @IsString()
  @MaxLength(200)
  headline!: string;

  @IsOptional()
  @IsString()
  @MaxLength(400)
  subline?: string;

  @IsOptional()
  @IsString()
  @MaxLength(80)
  ctaLabel?: string;

  @IsOptional()
  @IsIn([...HERO_BANNER_ACTION_TYPES])
  actionType?: HeroBannerActionType;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  displayOrder?: number;

  @IsOptional()
  @IsBoolean()
  isVisible?: boolean;
}

class UpdateHeroBannersDto {
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => HeroBannerSlideDto)
  desktop?: HeroBannerSlideDto[];

  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => HeroBannerSlideDto)
  mobile?: HeroBannerSlideDto[];
}

class UpdateWebsiteSectionsDto {
  @IsOptional()
  @IsObject()
  favorites?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  subscriptionBanner?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  hotPicks?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  naturalProducts?: Record<string, unknown>;
}

class PromotionalBannerDto {
  @IsOptional()
  @IsString()
  @MaxLength(80)
  id?: string;

  @IsOptional()
  @IsString()
  @MaxLength(120)
  badgeLabel?: string;

  @IsString()
  @MaxLength(200)
  headline!: string;

  @IsOptional()
  @IsString()
  @MaxLength(400)
  description?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  offerPercentage?: number;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  couponCode?: string;

  @IsString()
  @MaxLength(1000)
  backgroundImageUrl!: string;

  @IsOptional()
  @IsString()
  @MaxLength(80)
  androidButtonLabel?: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  androidUrl?: string;

  @IsOptional()
  @IsString()
  @MaxLength(80)
  iosButtonLabel?: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  iosUrl?: string;

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  startDate?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  endDate?: string | null;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  displayOrder?: number;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  placement?: string;
}

class UpdatePromotionalBannersDto {
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => PromotionalBannerDto)
  banners!: PromotionalBannerDto[];
}

@Controller('api/v1/media')
export class MediaController {
  constructor(private readonly mediaService: MediaService) {}

  @Get('website-banners')
  async getWebsiteBanners() {
    const data = await this.mediaService.getWebsiteBanners();
    return { success: true, data };
  }

  @Get('hero-banners')
  async getHeroBanners() {
    const data = await this.mediaService.getHeroBanners(false);
    return { success: true, data };
  }

  @Get('website-sections')
  async getWebsiteSections() {
    const data = await this.mediaService.getWebsiteSections();
    return { success: true, data };
  }

  @Get('promotional-banners')
  async getPromotionalBanners() {
    const data = await this.mediaService.getPromotionalBanners(false);
    return { success: true, data };
  }

  @Get(`public/${SALADOVA_MEDIA_BUCKET}/:folder/:filename`)
  async servePublicLocalFallback(
    @Param('folder') folder: string,
    @Param('filename') filename: string,
    @Res() res: any,
  ) {
    const file = await this.mediaService.resolveLocalPublicFile(folder, filename);
    res.setHeader('Content-Type', file.contentType);
    res.setHeader('Cache-Control', 'public, max-age=86400');
    res.send(file.buffer);
  }

  @Get('asset')
  async serveBundledCustomerAsset(
    @Query('path') assetPath: string,
    @Res() res: any,
  ) {
    const file = await this.mediaService.resolveBundledCustomerAsset(assetPath);
    res.setHeader('Content-Type', file.contentType);
    res.setHeader('Cache-Control', 'public, max-age=86400');
    res.send(file.buffer);
  }
}

@Controller('api/v1/admin/media')
@UseGuards(AdminRbacGuard)
@Roles('Owner/Admin')
export class AdminMediaController {
  constructor(private readonly mediaService: MediaService) {}

  @Get('status')
  getStatus() {
    return { success: true, data: this.mediaService.getStorageStatus() };
  }

  @Post('upload')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_MEDIA_SIZE_BYTES },
    }),
  )
  async uploadImage(
    @UploadedFile() file: UploadedMediaFile,
    @Body() body: UploadMediaBodyDto,
    @Req() req: any,
  ) {
    const data = await this.mediaService.uploadImage({
      file,
      folder: body.folder,
      replaceUrl: body.replaceUrl,
      adminUserId: req.adminUser.sub,
    });
    return { success: true, data };
  }

  @Delete('object')
  async deleteImage(@Body() body: DeleteMediaBodyDto, @Req() req: any) {
    const data = await this.mediaService.deleteImage(
      body.urlOrPath,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('website-banners')
  async getWebsiteBanners() {
    const data = await this.mediaService.getWebsiteBanners();
    return { success: true, data };
  }

  @Patch('website-banners')
  async updateWebsiteBanners(
    @Body() dto: UpdateWebsiteBannersDto,
    @Req() req: any,
  ) {
    const data = await this.mediaService.updateWebsiteBanners(
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('hero-banners')
  async getHeroBanners() {
    const data = await this.mediaService.getHeroBanners(true);
    return { success: true, data };
  }

  @Put('hero-banners')
  async updateHeroBanners(
    @Body() dto: UpdateHeroBannersDto,
    @Req() req: any,
  ) {
    const data = await this.mediaService.updateHeroBanners(
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('website-sections')
  async getWebsiteSections() {
    const data = await this.mediaService.getWebsiteSections();
    return { success: true, data };
  }

  @Put('website-sections')
  async updateWebsiteSections(
    @Body() dto: UpdateWebsiteSectionsDto,
    @Req() req: any,
  ) {
    const data = await this.mediaService.updateWebsiteSections(
      dto,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('promotional-banners')
  async getPromotionalBanners() {
    const data = await this.mediaService.getPromotionalBanners(true);
    return { success: true, data };
  }

  @Put('promotional-banners')
  async updatePromotionalBanners(
    @Body() dto: UpdatePromotionalBannersDto,
    @Req() req: any,
  ) {
    const data = await this.mediaService.updatePromotionalBanners(
      (dto.banners ?? []) as unknown as Array<Record<string, unknown>>,
      req.adminUser.sub,
    );
    return { success: true, data };
  }
}
