import {
  BadRequestException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import * as crypto from 'node:crypto';
import * as fs from 'node:fs/promises';
import * as path from 'node:path';
import { PrismaService } from '../prisma/prisma.service';

export const SALADOVA_MEDIA_BUCKET =
  process.env.SUPABASE_STORAGE_BUCKET?.trim() || 'saladova-media';

export const ALLOWED_MEDIA_FOLDERS = new Set([
  'products',
  'categories',
  'byos',
  'website',
]);

export const MAX_MEDIA_SIZE_BYTES = 5 * 1024 * 1024; // 5 MB

const ALLOWED_MIME_TO_EXT: Record<string, string> = {
  'image/webp': 'webp',
  'image/jpeg': 'jpg',
  'image/jpg': 'jpg',
  'image/png': 'png',
};

const SAFE_OBJECT_PATH_REGEX =
  /^(products|categories|byos|website)\/[a-zA-Z0-9._-]+$/;

const WEBSITE_BANNER_KEYS = [
  'website_hero_banner_url',
  'website_subscription_banner_url',
  'website_byos_banner_url',
  'website_homepage_story_image_url',
] as const;

export interface UploadedMediaFile {
  originalname: string;
  mimetype: string;
  size: number;
  buffer: Buffer;
}

@Injectable()
export class MediaService {
  constructor(private readonly prisma: PrismaService) {}

  private get supabaseUrl(): string {
    return (process.env.SUPABASE_URL ?? '').trim().replace(/\/+$/, '');
  }

  private get supabaseServiceKey(): string {
    return (process.env.SUPABASE_SERVICE_ROLE_KEY ?? '').trim();
  }

  private get isSupabaseConfigured(): boolean {
    return this.supabaseUrl.length > 0 && this.supabaseServiceKey.length > 0;
  }

  private get localUploadRoot(): string {
    return path.resolve(process.cwd(), 'uploads', SALADOVA_MEDIA_BUCKET);
  }

  getStorageStatus() {
    return {
      bucket: SALADOVA_MEDIA_BUCKET,
      folders: Array.from(ALLOWED_MEDIA_FOLDERS),
      supabaseConfigured: this.isSupabaseConfigured,
      storageMode: this.isSupabaseConfigured ? 'supabase' : 'local-dev-fallback',
      maxFileSizeBytes: MAX_MEDIA_SIZE_BYTES,
      allowedMimeTypes: Object.keys(ALLOWED_MIME_TO_EXT),
      recommendedFormat: 'image/webp',
    };
  }

  private validateFolder(folder: string): string {
    const clean = (folder ?? '').trim().toLowerCase();
    if (!ALLOWED_MEDIA_FOLDERS.has(clean)) {
      throw new BadRequestException(
        `Invalid media folder "${folder}". Allowed folders: ${Array.from(ALLOWED_MEDIA_FOLDERS).join(', ')}.`,
      );
    }
    return clean;
  }

  private validateImageBuffer(file: UploadedMediaFile): string {
    if (!file || !file.buffer || file.size <= 0) {
      throw new BadRequestException('No image file was provided.');
    }
    if (file.size > MAX_MEDIA_SIZE_BYTES) {
      throw new BadRequestException(
        `Image exceeds maximum allowed size of ${Math.round(MAX_MEDIA_SIZE_BYTES / (1024 * 1024))} MB.`,
      );
    }
    const b = file.buffer;
    const isPng =
      b.length >= 8 &&
      b[0] === 0x89 &&
      b[1] === 0x50 &&
      b[2] === 0x4e &&
      b[3] === 0x47;
    const isJpeg =
      b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;
    const isWebp =
      b.length >= 12 &&
      b.subarray(0, 4).toString('ascii') === 'RIFF' &&
      b.subarray(8, 12).toString('ascii') === 'WEBP';

    let ext = ALLOWED_MIME_TO_EXT[file.mimetype?.toLowerCase() ?? ''];
    if (!ext && (!file.mimetype || file.mimetype === 'application/octet-stream')) {
      if (isWebp) ext = 'webp';
      else if (isPng) ext = 'png';
      else if (isJpeg) ext = 'jpg';
    }
    if (!ext) {
      throw new BadRequestException(
        'Unsupported image format. Allowed formats: WebP, JPEG, PNG.',
      );
    }

    if (
      (ext === 'png' && !isPng) ||
      (ext === 'jpg' && !isJpeg) ||
      (ext === 'webp' && !isWebp)
    ) {
      throw new BadRequestException(
        'File contents do not match the declared image format.',
      );
    }
    return ext;
  }

  private buildSafeObjectPath(
    folder: string,
    originalName: string,
    ext: string,
  ): string {
    const baseName = path.basename(originalName || 'image', path.extname(originalName || ''));
    const slug = baseName
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 40) || 'image';
    const rand = crypto.randomBytes(4).toString('hex');
    const objectPath = `${folder}/${slug}-${Date.now()}-${rand}.${ext}`;
    if (!SAFE_OBJECT_PATH_REGEX.test(objectPath)) {
      throw new BadRequestException('Generated object path is invalid.');
    }
    return objectPath;
  }

  private extractManagedObjectPath(urlOrPath: string): string | null {
    const raw = (urlOrPath ?? '').trim();
    if (!raw || raw.includes('..')) return null;

    // Direct relative path like "products/salad-123.webp"
    if (SAFE_OBJECT_PATH_REGEX.test(raw)) {
      return raw;
    }

    // Match Supabase public URL or local-dev public URL
    const marker = `/${SALADOVA_MEDIA_BUCKET}/`;
    const idx = raw.indexOf(marker);
    if (idx === -1) return null;
    const candidate = raw.slice(idx + marker.length).split('?')[0];
    return SAFE_OBJECT_PATH_REGEX.test(candidate) ? candidate : null;
  }

  private async ensureSupabaseBucket(): Promise<void> {
    const headers = {
      Authorization: `Bearer ${this.supabaseServiceKey}`,
      apikey: this.supabaseServiceKey,
      'Content-Type': 'application/json',
    };

    const checkRes = await fetch(
      `${this.supabaseUrl}/storage/v1/bucket/${SALADOVA_MEDIA_BUCKET}`,
      { headers },
    );
    if (checkRes.ok) return;

    if (checkRes.status !== 404 && checkRes.status !== 400) {
      const text = await checkRes.text();
      throw new InternalServerErrorException(
        `Supabase Storage bucket check failed (${checkRes.status}): ${text}`,
      );
    }

    const createRes = await fetch(`${this.supabaseUrl}/storage/v1/bucket`, {
      method: 'POST',
      headers,
      body: JSON.stringify({
        id: SALADOVA_MEDIA_BUCKET,
        name: SALADOVA_MEDIA_BUCKET,
        public: true,
        file_size_limit: MAX_MEDIA_SIZE_BYTES,
        allowed_mime_types: ['image/webp', 'image/jpeg', 'image/png'],
      }),
    });
    if (!createRes.ok) {
      const text = await createRes.text();
      throw new InternalServerErrorException(
        `Failed to create Supabase bucket "${SALADOVA_MEDIA_BUCKET}": ${text}`,
      );
    }
  }

  async uploadImage(params: {
    file: UploadedMediaFile;
    folder: string;
    adminUserId: string;
    replaceUrl?: string;
  }) {
    const folder = this.validateFolder(params.folder);
    const ext = this.validateImageBuffer(params.file);
    const objectPath = this.buildSafeObjectPath(
      folder,
      params.file.originalname,
      ext,
    );

    let publicUrl = '';
    let storageMode = 'supabase';

    if (this.isSupabaseConfigured) {
      await this.ensureSupabaseBucket();
      const uploadRes = await fetch(
        `${this.supabaseUrl}/storage/v1/object/${SALADOVA_MEDIA_BUCKET}/${objectPath}`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${this.supabaseServiceKey}`,
            apikey: this.supabaseServiceKey,
            'Content-Type': params.file.mimetype,
            'x-upsert': 'false',
          },
          body: new Uint8Array(params.file.buffer),
        },
      );
      if (!uploadRes.ok) {
        const errBody = await uploadRes.text();
        throw new InternalServerErrorException(
          `Supabase Storage upload failed (${uploadRes.status}): ${errBody}`,
        );
      }
      publicUrl = `${this.supabaseUrl}/storage/v1/object/public/${SALADOVA_MEDIA_BUCKET}/${objectPath}`;
    } else {
      if (process.env.NODE_ENV === 'production') {
        throw new InternalServerErrorException(
          'Supabase Storage credentials (SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY) are not configured.',
        );
      }
      storageMode = 'local-dev-fallback';
      const diskPath = path.resolve(this.localUploadRoot, objectPath);
      if (!diskPath.startsWith(this.localUploadRoot + path.sep)) {
        throw new BadRequestException('Unsafe destination path.');
      }
      await fs.mkdir(path.dirname(diskPath), { recursive: true });
      await fs.writeFile(diskPath, params.file.buffer);
      const port = process.env.PORT || '3000';
      publicUrl = `http://localhost:${port}/api/v1/media/public/${SALADOVA_MEDIA_BUCKET}/${objectPath}`;
    }

    // Only delete replaced image AFTER the new upload succeeded
    let replacedObjectPath: string | null = null;
    if (params.replaceUrl && params.replaceUrl.trim().length > 0) {
      const oldPath = this.extractManagedObjectPath(params.replaceUrl);
      if (oldPath && oldPath !== objectPath) {
        try {
          await this.deleteManagedObject(oldPath);
          replacedObjectPath = oldPath;
        } catch {
          // Non-fatal cleanup error: keep new upload intact
        }
      }
    }

    await this.prisma.auditLog.create({
      data: {
        adminUserId: params.adminUserId,
        action: 'UPLOAD_MEDIA',
        resourceType: 'Media',
        resourceId: objectPath,
        diffJson: {
          bucket: SALADOVA_MEDIA_BUCKET,
          folder,
          objectPath,
          publicUrl,
          mimeType: params.file.mimetype,
          size: params.file.size,
          storageMode,
          replacedObjectPath,
        } as Prisma.InputJsonValue,
      },
    });

    return {
      bucket: SALADOVA_MEDIA_BUCKET,
      folder,
      objectPath,
      url: publicUrl,
      mimeType: params.file.mimetype,
      size: params.file.size,
      storageMode,
    };
  }

  private async deleteManagedObject(objectPath: string): Promise<void> {
    if (!SAFE_OBJECT_PATH_REGEX.test(objectPath)) {
      throw new BadRequestException('Invalid managed media object path.');
    }
    if (this.isSupabaseConfigured) {
      const res = await fetch(
        `${this.supabaseUrl}/storage/v1/object/${SALADOVA_MEDIA_BUCKET}`,
        {
          method: 'DELETE',
          headers: {
            Authorization: `Bearer ${this.supabaseServiceKey}`,
            apikey: this.supabaseServiceKey,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({ prefixes: [objectPath] }),
        },
      );
      if (!res.ok && res.status !== 404) {
        const text = await res.text();
        throw new InternalServerErrorException(
          `Supabase delete failed (${res.status}): ${text}`,
        );
      }
      return;
    }

    const diskPath = path.resolve(this.localUploadRoot, objectPath);
    if (!diskPath.startsWith(this.localUploadRoot + path.sep)) {
      throw new BadRequestException('Unsafe media path.');
    }
    try {
      await fs.unlink(diskPath);
    } catch (err: any) {
      if (err?.code !== 'ENOENT') throw err;
    }
  }

  async deleteImage(urlOrPath: string, adminUserId: string) {
    const objectPath = this.extractManagedObjectPath(urlOrPath);
    if (!objectPath) {
      throw new BadRequestException(
        'Only managed saladova-media URLs or folder/filename paths can be deleted.',
      );
    }

    await this.deleteManagedObject(objectPath);

    await this.prisma.auditLog.create({
      data: {
        adminUserId,
        action: 'DELETE_MEDIA',
        resourceType: 'Media',
        resourceId: objectPath,
        diffJson: {
          bucket: SALADOVA_MEDIA_BUCKET,
          objectPath,
        } as Prisma.InputJsonValue,
      },
    });

    return { deleted: true, objectPath };
  }

  async resolveLocalPublicFile(folder: string, filename: string) {
    const cleanFolder = this.validateFolder(folder);
    const cleanName = path.basename(filename);
    if (
      !cleanName ||
      cleanName !== filename ||
      !/^[a-zA-Z0-9._-]+$/.test(cleanName)
    ) {
      throw new BadRequestException('Invalid filename.');
    }
    const objectPath = `${cleanFolder}/${cleanName}`;
    const diskPath = path.resolve(this.localUploadRoot, objectPath);
    if (!diskPath.startsWith(this.localUploadRoot + path.sep)) {
      throw new BadRequestException('Unsafe file path.');
    }
    try {
      const buffer = await fs.readFile(diskPath);
      const ext = path.extname(cleanName).toLowerCase();
      const contentType =
        ext === '.webp'
          ? 'image/webp'
          : ext === '.png'
            ? 'image/png'
            : 'image/jpeg';
      return { buffer, contentType };
    } catch {
      throw new NotFoundException('Media file not found.');
    }
  }

  async getWebsiteBanners() {
    const rows = await this.prisma.platformSetting.findMany({
      where: { key: { in: [...WEBSITE_BANNER_KEYS] } },
    });
    const map = new Map(rows.map((r) => [r.key, r.value]));
    return {
      heroBannerUrl: map.get('website_hero_banner_url') ?? '',
      subscriptionBannerUrl: map.get('website_subscription_banner_url') ?? '',
      byosBannerUrl: map.get('website_byos_banner_url') ?? '',
      homepageStoryImageUrl: map.get('website_homepage_story_image_url') ?? '',
    };
  }

  async updateWebsiteBanners(
    payload: Partial<{
      heroBannerUrl: string;
      subscriptionBannerUrl: string;
      byosBannerUrl: string;
      homepageStoryImageUrl: string;
    }>,
    adminUserId: string,
  ) {
    const pairs: Array<[string, string | undefined]> = [
      ['website_hero_banner_url', payload.heroBannerUrl],
      ['website_subscription_banner_url', payload.subscriptionBannerUrl],
      ['website_byos_banner_url', payload.byosBannerUrl],
      ['website_homepage_story_image_url', payload.homepageStoryImageUrl],
    ];

    await this.prisma.$transaction(async (tx) => {
      for (const [key, val] of pairs) {
        if (val === undefined) continue;
        await tx.platformSetting.upsert({
          where: { key },
          update: { value: val.trim() },
          create: {
            key,
            value: val.trim(),
            description: `Website media URL for ${key}`,
          },
        });
      }

      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_WEBSITE_BANNERS',
          resourceType: 'PlatformSetting',
          resourceId: 'website_banners',
          diffJson: payload as Prisma.InputJsonValue,
        },
      });
    });

    return this.getWebsiteBanners();
  }
}
