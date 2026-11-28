import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Req,
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { IsOptional, IsString, MaxLength } from 'class-validator';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';
import {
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

@Controller('api/v1/media')
export class MediaController {
  constructor(private readonly mediaService: MediaService) {}

  @Get('website-banners')
  async getWebsiteBanners() {
    const data = await this.mediaService.getWebsiteBanners();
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
}
