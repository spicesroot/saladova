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

const HERO_BANNERS_DESKTOP_KEY = 'website_desktop_hero_banners';
const HERO_BANNERS_MOBILE_KEY = 'website_mobile_hero_banners';
const WEBSITE_FAVORITES_KEY = 'website_favorites_section';
const WEBSITE_SUBSCRIPTION_BANNER_KEY = 'website_subscription_banner';
const WEBSITE_HOT_PICKS_KEY = 'website_hot_picks_section';
const WEBSITE_NATURAL_PRODUCTS_KEY = 'website_natural_products_section';
const WEBSITE_PROMOTIONAL_BANNERS_KEY = 'website_promotional_banners';

export interface PromotionalBannerItem {
  id: string;
  badgeLabel: string;
  headline: string;
  description: string;
  offerPercentage: number;
  couponCode: string;
  backgroundImageUrl: string;
  androidButtonLabel: string;
  androidUrl: string;
  iosButtonLabel: string;
  iosUrl: string;
  isActive: boolean;
  startDate: string | null;
  endDate: string | null;
  displayOrder: number;
  placement: string;
}

const DEFAULT_PROMOTIONAL_BANNERS: PromotionalBannerItem[] = [
  {
    id: 'promo-app-offer-1',
    badgeLabel: 'APP EXCLUSIVE OFFER',
    headline: 'Download Our App & Get 10% OFF!',
    description: 'Fresh meals, healthy bowls and exclusive app deals.',
    offerPercentage: 10,
    couponCode: 'APP10',
    backgroundImageUrl: 'assets/images/website/cta-offer.jpg',
    androidButtonLabel: 'Download for Android',
    androidUrl: '',
    iosButtonLabel: 'Download for iOS',
    iosUrl: '',
    isActive: true,
    startDate: null,
    endDate: null,
    displayOrder: 1,
    placement: 'ABOVE_BOTTOM_BRANDING',
  },
];

const DEFAULT_WEBSITE_FAVORITES = {
  eyebrow: 'CHOOSE YOUR',
  heading: 'FAVORITES',
  sharedHeadlinePrefix: 'FRESH CHOICES. BETTER ',
  sharedHeadlineHighlight: 'EVERY DAY',
  sharedHeadlineSuffix: '.',
  displayOrder: 1,
  isVisible: true,
  categories: [
    {
      id: 'web-fav-salads',
      code: 'SALADS',
      title: 'Salads',
      imagePath: 'assets/images/categories/salad.jpg',
      destination: 'freshFoodSalads',
      displayOrder: 1,
      isVisible: true,
    },
    {
      id: 'web-fav-beverages',
      code: 'BEVERAGES',
      title: 'Beverages',
      imagePath: 'assets/images/categories/beverages.jpg',
      destination: 'freshFoodBeverages',
      displayOrder: 2,
      isVisible: true,
    },
    {
      id: 'web-fav-sandwiches',
      code: 'SANDWICHES',
      title: 'Artisanal Sandwiches',
      imagePath: 'assets/images/categories/cat_healthy_bowls.png',
      destination: 'freshFoodSandwiches',
      displayOrder: 3,
      isVisible: true,
    },
    {
      id: 'web-fav-byos',
      code: 'BYOS',
      title: 'Build Your Own Salad',
      imagePath: 'assets/images/categories/byos.jpg',
      destination: 'buildYourOwnSalad',
      displayOrder: 4,
      isVisible: true,
    },
  ],
};

const DEFAULT_SUBSCRIPTION_BANNER = {
  id: 'web-card-subscriptions',
  slotKey: 'website.campaign.subscriptions',
  eyebrow: 'PLANNED MEAL SUBSCRIPTIONS',
  headingPrefix: 'SUBSCRIBE TO A',
  headingAccent: 'HEALTHIER LIFESTYLE',
  description: 'Fresh meals. Flexible plans. A healthier everyday routine.',
  ctaLabel: 'SUBSCRIBE NOW',
  routeName: '/subscriptions',
  backgroundImagePath: 'assets/images/subscriptions/sub_lifestyle_prep.png',
  overlayStrength: 0.82,
  displayOrder: 2,
  isVisible: true,
};

const DEFAULT_HOT_PICKS_SECTION = {
  eyebrow: 'POPULAR HEALTHY SALADS',
  heading: 'HOT PICKS',
  supportingContent:
    'Chef-crafted superfood bowls prepared fresh daily with balanced macros.',
  selectedProductIds: [] as string[],
  displayOrder: 4,
  isVisible: true,
};

const DEFAULT_NATURAL_PRODUCTS_SECTION = {
  eyebrow: 'PURE & ARTISANAL PANTRY',
  heading: 'POPULAR NATURAL PRODUCTS',
  supportingContent:
    'Small-batch living vinegars, raw spices, artisanal sauces, and cold-pressed oils.',
  selectedProductIds: [] as string[],
  displayOrder: 5,
  isVisible: true,
  categories: [
    {
      code: 'VINEGAR',
      title: 'Natural Vinegar',
      destinationTitle: 'NATURAL LIVING VINEGARS',
      imagePath: 'assets/images/categories/cat_vinegar.png',
      displayOrder: 1,
      isVisible: true,
    },
    {
      code: 'SPICES',
      title: 'Natural Spices',
      destinationTitle: 'NATURAL ARTISANAL SPICES',
      imagePath: 'assets/images/categories/cat_spices.png',
      displayOrder: 2,
      isVisible: true,
    },
    {
      code: 'SAUCE',
      title: 'Natural Sauce',
      destinationTitle: 'NATURAL ARTISANAL SAUCES',
      imagePath: 'assets/images/categories/cat_sauce.png',
      displayOrder: 3,
      isVisible: true,
    },
    {
      code: 'OIL',
      title: 'Natural Oil',
      destinationTitle: 'COLD-PRESSED NATURAL OILS',
      imagePath: 'assets/images/categories/cat_oil.png',
      displayOrder: 4,
      isVisible: true,
    },
  ],
};

export const HERO_BANNER_ACTION_TYPES = [
  'orderSalads',
  'orderBeverages',
  'shopNaturalProducts',
  'buildYourOwnSalad',
  'exploreSubscriptions',
] as const;

export type HeroBannerActionType = (typeof HERO_BANNER_ACTION_TYPES)[number];

export interface HeroBannerSlide {
  id: string;
  slotKey: string;
  imagePath: string;
  imageAlignment?: string;
  eyebrow: string;
  headline: string;
  subline: string;
  ctaLabel: string;
  actionType: HeroBannerActionType;
  displayOrder: number;
  isVisible: boolean;
}

const DEFAULT_DESKTOP_HERO_BANNERS: HeroBannerSlide[] = [
  {
    id: 'web-banner-1',
    slotKey: 'website.hero.banner_1',
    imagePath: 'assets/images/website/banner1.jpg',
    imageAlignment: 'center',
    eyebrow: 'FRESH SALADS & NUTRIENT BOWLS',
    headline: 'EAT FRESH.\nLIVE BOLD.',
    subline: 'Superfood salads & nutrient-dense bowls crafted daily.',
    ctaLabel: 'Order Salads',
    actionType: 'orderSalads',
    displayOrder: 1,
    isVisible: true,
  },
  {
    id: 'web-banner-2',
    slotKey: 'website.hero.banner_2',
    imagePath: 'assets/images/website/banner2.jpg',
    imageAlignment: '0.18,0.0',
    eyebrow: 'ORGANIC HYDRO-FRESH GREENS',
    headline: 'HYDRO-FRESH\nGREENS.',
    subline: '100% whole organic leaves harvested for everyday wellness.',
    ctaLabel: 'Explore Salads',
    actionType: 'orderSalads',
    displayOrder: 2,
    isVisible: true,
  },
  {
    id: 'web-banner-3',
    slotKey: 'website.hero.banner_3',
    imagePath: 'assets/images/website/banner3.jpg',
    imageAlignment: '0.15,0.35',
    eyebrow: 'FRESH HERBAL ELIXIRS',
    headline: 'COLD-PRESSED\n& CLEAN.',
    subline: 'Fresh herbal elixirs, green smoothies & whole-food fuel.',
    ctaLabel: 'Order Beverages',
    actionType: 'orderBeverages',
    displayOrder: 3,
    isVisible: true,
  },
  {
    id: 'web-banner-4',
    slotKey: 'website.hero.banner_4',
    imagePath: 'assets/images/website/banner4.jpg',
    imageAlignment: 'center',
    eyebrow: 'PURE & ARTISANAL PANTRY',
    headline: '100% PURE &\nARTISANAL.',
    subline: 'Cold-pressed oils, craft vinegars & pure natural pantry staples.',
    ctaLabel: 'Shop Natural',
    actionType: 'shopNaturalProducts',
    displayOrder: 4,
    isVisible: true,
  },
];

const DEFAULT_MOBILE_HERO_BANNERS: HeroBannerSlide[] = [
  {
    id: 'mobile-banner-1',
    slotKey: 'mobile.hero.banner_1',
    imagePath: 'assets/images/hero/104189.jpg',
    imageAlignment: 'center',
    eyebrow: 'ORGANIC HYDRO FRESH • PURE WHITE CANVAS',
    headline: 'EAT FRESH.\nLIVE BOLD.',
    subline: 'Superfood salads & nutrient-dense bowls crafted daily.',
    ctaLabel: 'Order Salads',
    actionType: 'orderSalads',
    displayOrder: 1,
    isVisible: true,
  },
  {
    id: 'mobile-banner-2',
    slotKey: 'mobile.hero.banner_2',
    imagePath: 'assets/images/hero/124383.jpg',
    imageAlignment: 'center',
    eyebrow: 'ARTISANAL PROTEIN • 29.5G PROTEIN',
    headline: 'FUEL YOUR\nBODY RIGHT.',
    subline: '100% whole ingredients. Zero artificial compromises.',
    ctaLabel: 'Order Now',
    actionType: 'orderSalads',
    displayOrder: 2,
    isVisible: true,
  },
  {
    id: 'mobile-banner-3',
    slotKey: 'mobile.hero.banner_3',
    imagePath: 'assets/images/hero/124435.jpg',
    imageAlignment: 'center',
    eyebrow: 'HABIT-FORMING WELLNESS • PREPAID PLANS',
    headline: 'CHEF-CRAFTED\nDAILY MEALS.',
    subline: 'Prepaid healthy meal subscriptions delivered to your door.',
    ctaLabel: 'Explore Plans',
    actionType: 'exploreSubscriptions',
    displayOrder: 3,
    isVisible: true,
  },
  {
    id: 'mobile-banner-4',
    slotKey: 'mobile.hero.banner_4',
    imagePath: 'assets/images/hero/87600.jpg',
    imageAlignment: 'center',
    eyebrow: 'FROM OUR PARENT BRAND: SPICES ROOTS',
    headline: 'FROM SOIL\nTO SPOON.',
    subline: 'Single-origin living vinegars and artisanal natural pantry.',
    ctaLabel: 'Shop Natural Products',
    actionType: 'shopNaturalProducts',
    displayOrder: 4,
    isVisible: true,
  },
];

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
    if (checkRes.ok) {
      try {
        const bucket = (await checkRes.json()) as { public?: boolean };
        if (bucket && bucket.public !== true) {
          await fetch(
            `${this.supabaseUrl}/storage/v1/bucket/${SALADOVA_MEDIA_BUCKET}`,
            {
              method: 'PUT',
              headers,
              body: JSON.stringify({
                id: SALADOVA_MEDIA_BUCKET,
                name: SALADOVA_MEDIA_BUCKET,
                public: true,
              }),
            },
          );
        }
      } catch {
        // Ignore non-JSON response; bucket exists.
      }
      return;
    }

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

  async resolveBundledCustomerAsset(assetPath: string) {
    const clean = (assetPath ?? '').trim().replace(/^\/+/, '');
    if (!clean.startsWith('assets/images/') || clean.includes('..')) {
      throw new BadRequestException('Invalid bundled asset path.');
    }
    const relFromImages = clean.slice('assets/images/'.length);
    const localSegments = [
      ['..', 'apps', 'saladova_customer', 'assets', 'images'],
      ['apps', 'saladova_customer', 'assets', 'images'],
    ];
    for (const segs of localSegments) {
      const root = path.resolve(process.cwd(), ...segs);
      const candidate = path.resolve(root, relFromImages);
      if (!candidate.startsWith(root + path.sep)) continue;
      try {
        const buffer = await fs.readFile(candidate);
        const ext = path.extname(candidate).toLowerCase();
        const contentType =
          ext === '.webp'
            ? 'image/webp'
            : ext === '.png'
              ? 'image/png'
              : 'image/jpeg';
        return { buffer, contentType };
      } catch {
        // try next root
      }
    }
    throw new NotFoundException('Bundled asset not found.');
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

  private normalizeHeroSlides(
    raw: unknown,
    fallback: HeroBannerSlide[],
    channelPrefix: 'website' | 'mobile',
  ): HeroBannerSlide[] {
    if (!Array.isArray(raw) || raw.length === 0) {
      return fallback.map((s) => ({ ...s }));
    }
    const validActions = new Set<string>(HERO_BANNER_ACTION_TYPES);
    const normalized: HeroBannerSlide[] = [];
    raw.forEach((item, idx) => {
      if (!item || typeof item !== 'object') return;
      const obj = item as Record<string, unknown>;
      const imagePath = String(obj.imagePath ?? '').trim();
      const headline = String(obj.headline ?? '').trim();
      if (!imagePath || !headline) return;
      const rawAction = String(obj.actionType ?? 'orderSalads').trim();
      const actionType: HeroBannerActionType = validActions.has(rawAction)
        ? (rawAction as HeroBannerActionType)
        : 'orderSalads';
      const orderNum = Number(obj.displayOrder);
      normalized.push({
        id:
          String(obj.id ?? '').trim() ||
          `${channelPrefix}-banner-${idx + 1}`,
        slotKey:
          String(obj.slotKey ?? '').trim() ||
          `${channelPrefix}.hero.banner_${idx + 1}`,
        imagePath,
        imageAlignment: String(obj.imageAlignment ?? 'center').trim() || 'center',
        eyebrow: String(obj.eyebrow ?? '').trim(),
        headline,
        subline: String(obj.subline ?? '').trim(),
        ctaLabel: String(obj.ctaLabel ?? 'Explore').trim() || 'Explore',
        actionType,
        displayOrder:
          Number.isFinite(orderNum) && orderNum > 0 ? Math.round(orderNum) : idx + 1,
        isVisible: obj.isVisible !== false,
      });
    });
    if (normalized.length === 0) {
      return fallback.map((s) => ({ ...s }));
    }
    normalized.sort((a, b) => a.displayOrder - b.displayOrder);
    return normalized;
  }

  async getHeroBanners(includeHidden = false) {
    const rows = await this.prisma.platformSetting.findMany({
      where: {
        key: { in: [HERO_BANNERS_DESKTOP_KEY, HERO_BANNERS_MOBILE_KEY] },
      },
    });
    const map = new Map(rows.map((r) => [r.key, r.value]));

    let desktopRaw: unknown = null;
    let mobileRaw: unknown = null;
    try {
      const desktopVal = map.get(HERO_BANNERS_DESKTOP_KEY);
      if (desktopVal) desktopRaw = JSON.parse(desktopVal);
    } catch {
      desktopRaw = null;
    }
    try {
      const mobileVal = map.get(HERO_BANNERS_MOBILE_KEY);
      if (mobileVal) mobileRaw = JSON.parse(mobileVal);
    } catch {
      mobileRaw = null;
    }

    const desktopAll = this.normalizeHeroSlides(
      desktopRaw,
      DEFAULT_DESKTOP_HERO_BANNERS,
      'website',
    );
    const mobileAll = this.normalizeHeroSlides(
      mobileRaw,
      DEFAULT_MOBILE_HERO_BANNERS,
      'mobile',
    );

    // Idempotently seed PlatformSetting on first access if not yet persisted
    if (!map.has(HERO_BANNERS_DESKTOP_KEY) || !map.has(HERO_BANNERS_MOBILE_KEY)) {
      await this.prisma.$transaction(async (tx) => {
        if (!map.has(HERO_BANNERS_DESKTOP_KEY)) {
          await tx.platformSetting.upsert({
            where: { key: HERO_BANNERS_DESKTOP_KEY },
            update: {},
            create: {
              key: HERO_BANNERS_DESKTOP_KEY,
              value: JSON.stringify(desktopAll),
              description: 'Desktop Website Hero Banner Slides JSON',
            },
          });
        }
        if (!map.has(HERO_BANNERS_MOBILE_KEY)) {
          await tx.platformSetting.upsert({
            where: { key: HERO_BANNERS_MOBILE_KEY },
            update: {},
            create: {
              key: HERO_BANNERS_MOBILE_KEY,
              value: JSON.stringify(mobileAll),
              description: 'Mobile Website & App Hero Banner Slides JSON',
            },
          });
        }
      });
    }

    return {
      desktop: includeHidden
        ? desktopAll
        : desktopAll.filter((s) => s.isVisible),
      mobile: includeHidden
        ? mobileAll
        : mobileAll.filter((s) => s.isVisible),
    };
  }

  async updateHeroBanners(
    payload: {
      desktop?: Array<Partial<HeroBannerSlide>>;
      mobile?: Array<Partial<HeroBannerSlide>>;
    },
    adminUserId: string,
  ) {
    const current = await this.getHeroBanners(true);
    const nextDesktop = payload.desktop
      ? this.normalizeHeroSlides(
          payload.desktop,
          DEFAULT_DESKTOP_HERO_BANNERS,
          'website',
        )
      : current.desktop;
    const nextMobile = payload.mobile
      ? this.normalizeHeroSlides(
          payload.mobile,
          DEFAULT_MOBILE_HERO_BANNERS,
          'mobile',
        )
      : current.mobile;

    await this.prisma.$transaction(async (tx) => {
      if (payload.desktop) {
        await tx.platformSetting.upsert({
          where: { key: HERO_BANNERS_DESKTOP_KEY },
          update: { value: JSON.stringify(nextDesktop) },
          create: {
            key: HERO_BANNERS_DESKTOP_KEY,
            value: JSON.stringify(nextDesktop),
            description: 'Desktop Website Hero Banner Slides JSON',
          },
        });
      }
      if (payload.mobile) {
        await tx.platformSetting.upsert({
          where: { key: HERO_BANNERS_MOBILE_KEY },
          update: { value: JSON.stringify(nextMobile) },
          create: {
            key: HERO_BANNERS_MOBILE_KEY,
            value: JSON.stringify(nextMobile),
            description: 'Mobile Website & App Hero Banner Slides JSON',
          },
        });
      }

      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_HERO_BANNERS',
          resourceType: 'PlatformSetting',
          resourceId: 'hero_banners',
          diffJson: {
            desktopCount: nextDesktop.length,
            mobileCount: nextMobile.length,
          } as Prisma.InputJsonValue,
        },
      });
    });

    return this.getHeroBanners(true);
  }

  private parseJsonSetting<T>(raw: string | undefined, fallback: T): T {
    if (!raw) return structuredClone(fallback);
    try {
      const parsed = JSON.parse(raw);
      if (parsed && typeof parsed === 'object') {
        return { ...structuredClone(fallback), ...parsed };
      }
    } catch {
      // fall back to defaults
    }
    return structuredClone(fallback);
  }

  private resolveCategoryDivision(
    code: string,
    divisionMap: Record<string, string>,
  ): 'FRESH_FOOD' | 'NATURAL_PRODUCTS' {
    const upper = code.trim().toUpperCase();
    const mapped = divisionMap[upper];
    if (mapped === 'FRESH_FOOD' || mapped === 'NATURAL_PRODUCTS') {
      return mapped;
    }
    const pantryCodes = new Set([
      'VINEGAR',
      'SPICES',
      'SAUCE',
      'OIL',
      'DRESSINGS',
      'SPICES_ROOTS',
      'PANTRY',
      'PANTRY_STORE',
      'NATURAL_PRODUCTS',
    ]);
    return pantryCodes.has(upper) ? 'NATURAL_PRODUCTS' : 'FRESH_FOOD';
  }

  private destinationForCategoryCode(code: string): string {
    const upper = code.trim().toUpperCase();
    if (upper === 'SALADS') return 'freshFoodSalads';
    if (upper === 'BEVERAGES') return 'freshFoodBeverages';
    if (upper === 'SANDWICHES') return 'freshFoodSandwiches';
    if (upper === 'BYOS' || upper === 'BUILD_YOUR_OWN_SALAD') {
      return 'buildYourOwnSalad';
    }
    return 'freshFoodCategory';
  }

  private async reconcileFavoritesWithCategories(
    rawFavorites: Record<string, unknown>,
  ) {
    const [allCategories, divSetting] = await Promise.all([
      this.prisma.category.findMany({
        orderBy: [{ displayOrder: 'asc' }, { name: 'asc' }],
        select: {
          id: true,
          code: true,
          name: true,
          imageUrl: true,
          isActive: true,
          displayOrder: true,
        },
      }),
      this.prisma.platformSetting.findUnique({
        where: { key: 'catalog_category_divisions' },
      }),
    ]);

    let divisionMap: Record<string, string> = {};
    if (divSetting?.value) {
      try {
        divisionMap = JSON.parse(divSetting.value) as Record<string, string>;
      } catch {
        divisionMap = {};
      }
    }

    const byId = new Map(allCategories.map((c) => [c.id, c]));
    const byCode = new Map(
      allCategories.map((c) => [c.code.trim().toUpperCase(), c]),
    );

    const rawCards = Array.isArray(rawFavorites.categories)
      ? (rawFavorites.categories as Array<Record<string, unknown>>)
      : [];

    const reconciledCards: Array<Record<string, unknown>> = [];
    const seenKeys = new Set<string>();

    for (let idx = 0; idx < rawCards.length; idx++) {
      const card = rawCards[idx];
      const codeUpper = String(card.code ?? '').trim().toUpperCase();
      const dest = String(card.destination ?? '').trim();
      const isByos =
        codeUpper === 'BYOS' ||
        codeUpper === 'BUILD_YOUR_OWN_SALAD' ||
        dest === 'buildYourOwnSalad';

      if (isByos) {
        if (seenKeys.has('BYOS')) continue;
        seenKeys.add('BYOS');
        reconciledCards.push({
          id: String(card.id ?? 'web-fav-byos'),
          code: 'BYOS',
          title: String(card.title ?? 'Build Your Own Salad'),
          imagePath: String(
            card.imagePath ?? 'assets/images/categories/byos.jpg',
          ),
          destination: 'buildYourOwnSalad',
          displayOrder: Number(card.displayOrder ?? idx + 1),
          isVisible: card.isVisible !== false,
        });
        continue;
      }

      const catId = card.categoryId ? String(card.categoryId).trim() : '';
      const liveCat =
        (catId ? byId.get(catId) : undefined) ?? byCode.get(codeUpper);

      // Deleted or inactive categories must never appear
      if (!liveCat || !liveCat.isActive) {
        continue;
      }

      const div = this.resolveCategoryDivision(liveCat.code, divisionMap);
      if (div !== 'FRESH_FOOD') {
        continue;
      }

      if (seenKeys.has(liveCat.id)) continue;
      seenKeys.add(liveCat.id);

      const storedImg = String(card.imagePath ?? '').trim();
      const effectiveImg = storedImg || (liveCat.imageUrl ?? '').trim();

      reconciledCards.push({
        id: String(card.id ?? `web-fav-${liveCat.code.toLowerCase()}`),
        categoryId: liveCat.id,
        code: liveCat.code,
        title: liveCat.name,
        imagePath: effectiveImg,
        destination: this.destinationForCategoryCode(liveCat.code),
        displayOrder: Number(card.displayOrder ?? idx + 1),
        isVisible: card.isVisible !== false,
      });
    }

    reconciledCards.sort(
      (a, b) => Number(a.displayOrder ?? 999) - Number(b.displayOrder ?? 999),
    );

    return {
      ...rawFavorites,
      categories: reconciledCards,
    };
  }

  async getWebsiteSections() {
    const keys = [
      WEBSITE_FAVORITES_KEY,
      WEBSITE_SUBSCRIPTION_BANNER_KEY,
      WEBSITE_HOT_PICKS_KEY,
      WEBSITE_NATURAL_PRODUCTS_KEY,
    ];
    const rows = await this.prisma.platformSetting.findMany({
      where: { key: { in: keys } },
    });
    const map = new Map(rows.map((r) => [r.key, r.value]));

    const rawFavorites = this.parseJsonSetting(
      map.get(WEBSITE_FAVORITES_KEY),
      DEFAULT_WEBSITE_FAVORITES,
    );
    const subscriptionBanner = this.parseJsonSetting(
      map.get(WEBSITE_SUBSCRIPTION_BANNER_KEY),
      DEFAULT_SUBSCRIPTION_BANNER,
    );
    const hotPicks = this.parseJsonSetting(
      map.get(WEBSITE_HOT_PICKS_KEY),
      DEFAULT_HOT_PICKS_SECTION,
    );
    const naturalProducts = this.parseJsonSetting(
      map.get(WEBSITE_NATURAL_PRODUCTS_KEY),
      DEFAULT_NATURAL_PRODUCTS_SECTION,
    );

    const missing: Array<[string, unknown, string]> = [];
    if (!map.has(WEBSITE_FAVORITES_KEY)) {
      missing.push([
        WEBSITE_FAVORITES_KEY,
        rawFavorites,
        'Website Choose Your Favorites section configuration',
      ]);
    }
    if (!map.has(WEBSITE_SUBSCRIPTION_BANNER_KEY)) {
      missing.push([
        WEBSITE_SUBSCRIPTION_BANNER_KEY,
        subscriptionBanner,
        'Website Subscription Banner configuration',
      ]);
    }
    if (!map.has(WEBSITE_HOT_PICKS_KEY)) {
      missing.push([
        WEBSITE_HOT_PICKS_KEY,
        hotPicks,
        'Website Hot Picks section configuration',
      ]);
    }
    if (!map.has(WEBSITE_NATURAL_PRODUCTS_KEY)) {
      missing.push([
        WEBSITE_NATURAL_PRODUCTS_KEY,
        naturalProducts,
        'Website Popular Natural Products section configuration',
      ]);
    }

    if (missing.length > 0) {
      await this.prisma.$transaction(
        missing.map(([key, val, description]) =>
          this.prisma.platformSetting.upsert({
            where: { key },
            update: {},
            create: { key, value: JSON.stringify(val), description },
          }),
        ),
      );
    }

    const favorites = await this.reconcileFavoritesWithCategories(
      rawFavorites as unknown as Record<string, unknown>,
    );

    return { favorites, subscriptionBanner, hotPicks, naturalProducts };
  }

  async updateWebsiteSections(
    payload: {
      favorites?: Record<string, unknown>;
      subscriptionBanner?: Record<string, unknown>;
      hotPicks?: Record<string, unknown>;
      naturalProducts?: Record<string, unknown>;
    },
    adminUserId: string,
  ) {
    const current = await this.getWebsiteSections();
    const updates: Array<[string, unknown, string]> = [];
    const categoryImageSyncs: Array<{ id: string; imageUrl: string }> = [];

    if (payload.favorites) {
      const nextFav: Record<string, unknown> = {
        ...current.favorites,
        ...payload.favorites,
      };
      if (Array.isArray(payload.favorites.categories)) {
        const allCats = await this.prisma.category.findMany({
          select: { id: true, code: true },
        });
        const byId = new Map(allCats.map((c) => [c.id, c]));
        const byCode = new Map(
          allCats.map((c) => [c.code.trim().toUpperCase(), c]),
        );

        nextFav.categories = (
          payload.favorites.categories as Array<Record<string, unknown>>
        ).map((card, idx) => {
          const codeUpper = String(card.code ?? '').trim().toUpperCase();
          const dest = String(card.destination ?? '').trim();
          const isByos =
            codeUpper === 'BYOS' ||
            codeUpper === 'BUILD_YOUR_OWN_SALAD' ||
            dest === 'buildYourOwnSalad';
          if (isByos) {
            return {
              ...card,
              code: 'BYOS',
              destination: 'buildYourOwnSalad',
              displayOrder: Number(card.displayOrder ?? idx + 1),
            };
          }
          const rawCatId = card.categoryId ? String(card.categoryId).trim() : '';
          const liveCat =
            (rawCatId ? byId.get(rawCatId) : undefined) ?? byCode.get(codeUpper);
          const imgPath = String(card.imagePath ?? '').trim();
          if (liveCat && imgPath) {
            categoryImageSyncs.push({ id: liveCat.id, imageUrl: imgPath });
          }
          return {
            ...card,
            ...(liveCat ? { categoryId: liveCat.id, code: liveCat.code } : {}),
            destination: this.destinationForCategoryCode(
              liveCat?.code ?? codeUpper,
            ),
            displayOrder: Number(card.displayOrder ?? idx + 1),
          };
        });
      }

      updates.push([
        WEBSITE_FAVORITES_KEY,
        nextFav,
        'Website Choose Your Favorites section configuration',
      ]);
    }
    if (payload.subscriptionBanner) {
      updates.push([
        WEBSITE_SUBSCRIPTION_BANNER_KEY,
        { ...current.subscriptionBanner, ...payload.subscriptionBanner },
        'Website Subscription Banner configuration',
      ]);
    }
    if (payload.hotPicks) {
      updates.push([
        WEBSITE_HOT_PICKS_KEY,
        { ...current.hotPicks, ...payload.hotPicks },
        'Website Hot Picks section configuration',
      ]);
    }
    if (payload.naturalProducts) {
      updates.push([
        WEBSITE_NATURAL_PRODUCTS_KEY,
        { ...current.naturalProducts, ...payload.naturalProducts },
        'Website Popular Natural Products section configuration',
      ]);
    }

    await this.prisma.$transaction(async (tx) => {
      for (const [key, val, description] of updates) {
        await tx.platformSetting.upsert({
          where: { key },
          update: { value: JSON.stringify(val) },
          create: { key, value: JSON.stringify(val), description },
        });
      }
      for (const sync of categoryImageSyncs) {
        await tx.category.update({
          where: { id: sync.id },
          data: { imageUrl: sync.imageUrl },
        });
      }
      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_WEBSITE_SECTIONS',
          resourceType: 'PlatformSetting',
          resourceId: 'website_sections',
          diffJson: {
            updatedKeys: updates.map(([k]) => k),
          } as Prisma.InputJsonValue,
        },
      });
    });

    return this.getWebsiteSections();
  }

  private normalizePromotionalBanners(raw: unknown): PromotionalBannerItem[] {
    if (!Array.isArray(raw)) {
      return DEFAULT_PROMOTIONAL_BANNERS.map((b) => ({ ...b }));
    }
    const normalized: PromotionalBannerItem[] = [];
    raw.forEach((item, idx) => {
      if (!item || typeof item !== 'object') return;
      const obj = item as Record<string, unknown>;
      const headline = String(obj.headline ?? '').trim();
      const backgroundImageUrl = String(obj.backgroundImageUrl ?? '').trim();
      if (!headline || !backgroundImageUrl) return;
      const offerNum = Number(obj.offerPercentage);
      const orderNum = Number(obj.displayOrder);
      const startRaw = obj.startDate ? String(obj.startDate).trim() : '';
      const endRaw = obj.endDate ? String(obj.endDate).trim() : '';
      normalized.push({
        id: String(obj.id ?? '').trim() || `promo-banner-${idx + 1}`,
        badgeLabel:
          String(obj.badgeLabel ?? 'APP EXCLUSIVE OFFER').trim() ||
          'APP EXCLUSIVE OFFER',
        headline,
        description: String(obj.description ?? '').trim(),
        offerPercentage:
          Number.isFinite(offerNum) && offerNum >= 0 ? Math.round(offerNum) : 0,
        couponCode: String(obj.couponCode ?? '').trim().toUpperCase(),
        backgroundImageUrl,
        androidButtonLabel:
          String(obj.androidButtonLabel ?? 'Download for Android').trim() ||
          'Download for Android',
        androidUrl: String(obj.androidUrl ?? '').trim(),
        iosButtonLabel:
          String(obj.iosButtonLabel ?? 'Download for iOS').trim() ||
          'Download for iOS',
        iosUrl: String(obj.iosUrl ?? '').trim(),
        isActive: obj.isActive !== false,
        startDate: startRaw.length > 0 ? startRaw : null,
        endDate: endRaw.length > 0 ? endRaw : null,
        displayOrder:
          Number.isFinite(orderNum) && orderNum > 0
            ? Math.round(orderNum)
            : idx + 1,
        placement:
          String(obj.placement ?? 'ABOVE_BOTTOM_BRANDING').trim() ||
          'ABOVE_BOTTOM_BRANDING',
      });
    });
    return normalized.sort((a, b) => a.displayOrder - b.displayOrder);
  }

  async getPromotionalBanners(includeInactive = true) {
    const row = await this.prisma.platformSetting.findUnique({
      where: { key: WEBSITE_PROMOTIONAL_BANNERS_KEY },
    });
    const parsed = row?.value ? JSON.parse(row.value) : null;
    const all = this.normalizePromotionalBanners(parsed);
    if (includeInactive) return all;

    const todayStr = new Date().toISOString().slice(0, 10);
    return all.filter((b) => {
      if (!b.isActive) return false;
      if (b.startDate && todayStr < b.startDate.slice(0, 10)) return false;
      if (b.endDate && todayStr > b.endDate.slice(0, 10)) return false;
      return true;
    });
  }

  async updatePromotionalBanners(
    banners: Array<Record<string, unknown>>,
    adminUserId: string,
  ) {
    const normalized = this.normalizePromotionalBanners(banners);
    await this.prisma.$transaction(async (tx) => {
      await tx.platformSetting.upsert({
        where: { key: WEBSITE_PROMOTIONAL_BANNERS_KEY },
        update: { value: JSON.stringify(normalized) },
        create: {
          key: WEBSITE_PROMOTIONAL_BANNERS_KEY,
          value: JSON.stringify(normalized),
          description:
            'Website promotional banners displayed above the bottom branding section',
        },
      });
      await tx.auditLog.create({
        data: {
          adminUserId,
          action: 'UPDATE_PROMOTIONAL_BANNERS',
          resourceType: 'PlatformSetting',
          resourceId: WEBSITE_PROMOTIONAL_BANNERS_KEY,
          diffJson: { count: normalized.length } as Prisma.InputJsonValue,
        },
      });
    });
    return this.getPromotionalBanners(true);
  }
}
