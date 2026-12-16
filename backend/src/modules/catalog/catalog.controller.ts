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
  UseGuards,
} from '@nestjs/common';
import { AdminRbacGuard, Roles } from '../../common/guards/admin-rbac.guard';
import { CatalogService } from './catalog.service';
import {
  CreateCategoryDto,
  CreateProductDto,
  PricingTierInputDto,
  ReorderCategoriesDto,
  UpdateCatalogStatusDto,
  UpdateCategoryDto,
  UpdateCustomizationAddOnsDto,
  UpdatePricingTierDto,
  UpdateProductDto,
} from './catalog.dto';

@Controller('api/v1/catalog')
export class CatalogController {
  constructor(private readonly catalogService: CatalogService) {}

  // =========================================================================
  // PUBLIC CUSTOMER CATALOGUE ENDPOINTS (PRESERVED CONTRACT)
  // =========================================================================

  @Get('categories')
  async getCategories() {
    const categories = await this.catalogService.getCategories();
    return { success: true, data: categories };
  }

  @Get('products')
  async getProducts(@Query('category') categoryCode?: string) {
    const products = await this.catalogService.getProducts(categoryCode);
    return { success: true, data: products };
  }

  @Get('spices-roots')
  async getSpicesRoots() {
    const products = await this.catalogService.getSpicesRootsCatalog();
    return { success: true, data: products };
  }

  @Get('products/:id')
  async getProductById(@Param('id') id: string) {
    const product = await this.catalogService.getProductById(id);
    return { success: true, data: product };
  }

  @Get('addons')
  async getPublicAddOns(@Query('categoryId') categoryId?: string) {
    if (categoryId && categoryId.trim().length > 0) {
      const data = await this.catalogService.getCategoryAddOnItems(
        categoryId.trim(),
        false,
      );
      return { success: true, data };
    }
    const data = await this.catalogService.getCustomizationAddOns(false);
    return { success: true, data };
  }

  @Get('categories/:categoryId/addons')
  async getPublicCategoryAddOns(@Param('categoryId') categoryId: string) {
    const data = await this.catalogService.getCategoryAddOnItems(
      categoryId,
      false,
    );
    return { success: true, data };
  }

  @UseGuards(AdminRbacGuard)
  @Roles('Owner/Admin')
  @Post('products')
  async createProduct(@Body() dto: CreateProductDto, @Req() req: any) {
    const product = await this.catalogService.createProduct(dto, req.adminUser.sub);
    return { success: true, data: product };
  }
}

@Controller('api/v1/admin/catalog')
@UseGuards(AdminRbacGuard)
@Roles('Owner/Admin')
export class AdminCatalogController {
  constructor(private readonly catalogService: CatalogService) {}

  // =========================================================================
  // CATEGORIES
  // =========================================================================

  @Get('categories')
  async getAdminCategories(
    @Query('search') search?: string,
    @Query('isActive') isActive?: string,
    @Query('division') division?: string,
  ) {
    const categories = await this.catalogService.getAdminCategories({
      search,
      isActive,
      division,
    });
    return { success: true, data: categories };
  }

  @Post('categories')
  async createCategory(@Body() dto: CreateCategoryDto, @Req() req: any) {
    const category = await this.catalogService.createCategory(dto, req.adminUser.sub);
    return { success: true, data: category };
  }

  @Patch('categories/reorder')
  async reorderCategories(@Body() dto: ReorderCategoriesDto, @Req() req: any) {
    const categories = await this.catalogService.reorderCategories(
      dto.items,
      req.adminUser.sub,
    );
    return { success: true, data: categories };
  }

  @Patch('categories/:id')
  async updateCategory(
    @Param('id') id: string,
    @Body() dto: UpdateCategoryDto,
    @Req() req: any,
  ) {
    const category = await this.catalogService.updateCategory(
      id,
      dto,
      req.adminUser.sub,
    );
    return { success: true, data: category };
  }

  @Patch('categories/:id/status')
  async updateCategoryStatus(
    @Param('id') id: string,
    @Body() dto: UpdateCatalogStatusDto,
    @Req() req: any,
  ) {
    const category = await this.catalogService.updateCategoryStatus(
      id,
      dto.isActive,
      req.adminUser.sub,
    );
    return { success: true, data: category };
  }

  @Delete('categories/:id')
  async deleteCategory(
    @Param('id') id: string,
    @Query('cascadeProducts') cascadeProducts: string | undefined,
    @Req() req: any,
  ) {
    const force = cascadeProducts === 'true' || cascadeProducts === '1';
    const result = await this.catalogService.deleteCategory(
      id,
      req.adminUser.sub,
      force,
    );
    return { success: true, data: result };
  }

  // =========================================================================
  // PRODUCTS
  // =========================================================================

  @Get('products')
  async getAdminProducts(
    @Query('search') search?: string,
    @Query('categoryId') categoryId?: string,
    @Query('categoryCode') categoryCode?: string,
    @Query('productType') productType?: string,
    @Query('isActive') isActive?: string,
    @Query('sortBy') sortBy?: string,
    @Query('sortDir') sortDir?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
  ) {
    const result = await this.catalogService.getAdminProducts({
      search,
      categoryId,
      categoryCode,
      productType,
      isActive,
      sortBy,
      sortDir,
      page: page ? Number(page) : undefined,
      limit: limit ? Number(limit) : undefined,
    });
    return { success: true, data: result };
  }

  @Get('products/form-context')
  async getAdminNewProductFormContext(
    @Query('categoryId') categoryId?: string,
  ) {
    const context = await this.catalogService.getAdminProductFormContext(
      undefined,
      categoryId,
    );
    return { success: true, data: context };
  }

  @Get('products/:id/edit-context')
  async getAdminProductEditContext(@Param('id') id: string) {
    const context = await this.catalogService.getAdminProductFormContext(id);
    return { success: true, data: context };
  }

  @Get('products/:id')
  async getAdminProductById(@Param('id') id: string) {
    const product = await this.catalogService.getAdminProductById(id);
    return { success: true, data: product };
  }

  @Post('products')
  async createAdminProduct(@Body() dto: CreateProductDto, @Req() req: any) {
    const product = await this.catalogService.createProduct(dto, req.adminUser.sub);
    return { success: true, data: product };
  }

  @Patch('products/:id')
  async updateAdminProduct(
    @Param('id') id: string,
    @Body() dto: UpdateProductDto,
    @Req() req: any,
  ) {
    const product = await this.catalogService.updateProduct(
      id,
      dto,
      req.adminUser.sub,
    );
    return { success: true, data: product };
  }

  @Patch('products/:id/status')
  async updateAdminProductStatus(
    @Param('id') id: string,
    @Body() dto: UpdateCatalogStatusDto,
    @Req() req: any,
  ) {
    const product = await this.catalogService.updateProductStatus(
      id,
      dto.isActive,
      req.adminUser.sub,
    );
    return { success: true, data: product };
  }

  @Delete('products/:id')
  async deleteAdminProduct(@Param('id') id: string, @Req() req: any) {
    const result = await this.catalogService.deleteProduct(id, req.adminUser.sub);
    return { success: true, data: result };
  }

  // =========================================================================
  // PRICING TIERS
  // =========================================================================

  @Get('pricing-tiers')
  async getAdminPricingCatalog(@Query('search') search?: string) {
    const products = await this.catalogService.getAdminPricingCatalog(search);
    return { success: true, data: products };
  }

  @Get('products/:id/pricing-tiers')
  async getProductPricingTiers(@Param('id') id: string) {
    const tiers = await this.catalogService.getProductPricingTiers(id);
    return { success: true, data: tiers };
  }

  @Post('products/:id/pricing-tiers')
  async createPricingTier(
    @Param('id') id: string,
    @Body() dto: PricingTierInputDto,
    @Req() req: any,
  ) {
    const tier = await this.catalogService.createPricingTier(
      id,
      dto,
      req.adminUser.sub,
    );
    return { success: true, data: tier };
  }

  @Patch('pricing-tiers/:tierId')
  async updatePricingTier(
    @Param('tierId') tierId: string,
    @Body() dto: UpdatePricingTierDto,
    @Req() req: any,
  ) {
    const tier = await this.catalogService.updatePricingTier(
      tierId,
      dto,
      req.adminUser.sub,
    );
    return { success: true, data: tier };
  }

  @Delete('pricing-tiers/:tierId')
  async deletePricingTier(@Param('tierId') tierId: string, @Req() req: any) {
    const result = await this.catalogService.deletePricingTier(
      tierId,
      req.adminUser.sub,
    );
    return { success: true, data: result };
  }

  // =========================================================================
  // CUSTOMIZE YOUR SALAD ADD-ONS
  // =========================================================================

  @Get('addons')
  async getAdminAddOns() {
    const data = await this.catalogService.getCustomizationAddOns(true);
    return { success: true, data };
  }

  @Put('addons')
  async updateAdminAddOns(
    @Body() dto: UpdateCustomizationAddOnsDto,
    @Req() req: any,
  ) {
    const data = await this.catalogService.updateCustomizationAddOns(
      dto.items,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('categories/:categoryId/addons')
  async getAdminCategoryAddOns(@Param('categoryId') categoryId: string) {
    const data = await this.catalogService.getCategoryAddOns(categoryId, true);
    return { success: true, data };
  }

  @Put('categories/:categoryId/addons')
  async updateAdminCategoryAddOns(
    @Param('categoryId') categoryId: string,
    @Body() dto: UpdateCustomizationAddOnsDto,
    @Req() req: any,
  ) {
    const data = await this.catalogService.updateCategoryAddOns(
      categoryId,
      dto.items,
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Get('inventory-items')
  async getInventoryItemsForRecipe() {
    const data = await this.catalogService.getInventoryItemsForRecipe();
    return { success: true, data };
  }

  // =========================================================================
  // INDEPENDENT INGREDIENT & TOPPING LIBRARY
  // =========================================================================

  @Get('ingredient-library/categories')
  async getIngredientLibraryCategories() {
    const data = await this.catalogService.getIngredientLibraryCategories();
    return { success: true, data };
  }

  @Get('ingredient-library')
  async getIngredientLibrary(
    @Query('categoryId') categoryId?: string,
    @Query('includeHidden') includeHidden?: string,
  ) {
    const data = await this.catalogService.getIngredientLibrary(
      includeHidden !== 'false',
      categoryId,
    );
    return { success: true, data };
  }

  @Post('ingredient-library/duplicate')
  async duplicateIngredientLibrary(
    @Body() body: { sourceCategoryId?: string; targetCategoryId?: string },
    @Req() req: any,
  ) {
    const data = await this.catalogService.duplicateIngredientLibrary(
      {
        sourceCategoryId: body?.sourceCategoryId,
        targetCategoryId: body?.targetCategoryId ?? '',
      },
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Post('ingredient-library/groups')
  async addIngredientLibraryGroup(
    @Body() body: { label?: string; categoryId?: string },
    @Req() req: any,
  ) {
    const data = await this.catalogService.addIngredientLibraryGroup(
      body?.label ?? '',
      req.adminUser.sub,
      body?.categoryId,
    );
    return { success: true, data };
  }

  @Patch('ingredient-library/groups/:groupKey')
  async renameIngredientLibraryGroup(
    @Param('groupKey') groupKey: string,
    @Body() body: { label?: string; categoryId?: string },
    @Req() req: any,
  ) {
    const data = await this.catalogService.renameIngredientLibraryGroup(
      groupKey,
      body?.label ?? '',
      req.adminUser.sub,
      body?.categoryId,
    );
    return { success: true, data };
  }

  @Delete('ingredient-library/groups/:groupKey')
  async deleteIngredientLibraryGroup(
    @Param('groupKey') groupKey: string,
    @Query('categoryId') categoryId: string | undefined,
    @Req() req: any,
  ) {
    const data = await this.catalogService.deleteIngredientLibraryGroup(
      groupKey,
      req.adminUser.sub,
      categoryId,
    );
    return { success: true, data };
  }

  @Post('ingredient-library/items')
  async addIngredientLibraryItem(
    @Body()
    body: {
      name?: string;
      groupKey?: string;
      imagePath?: string;
      isVisible?: boolean;
      price?: number;
      grams?: number;
      categoryId?: string;
      inventoryItemId?: string;
      unitOfMeasure?: string;
    },
    @Req() req: any,
  ) {
    const data = await this.catalogService.addIngredientLibraryItem(
      body ?? {},
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Patch('ingredient-library/items/:itemId')
  async updateIngredientLibraryItem(
    @Param('itemId') itemId: string,
    @Body()
    body: {
      name?: string;
      imagePath?: string;
      groupKey?: string;
      isVisible?: boolean;
      price?: number;
      grams?: number;
      categoryId?: string;
      inventoryItemId?: string | null;
      unitOfMeasure?: string;
    },
    @Req() req: any,
  ) {
    const data = await this.catalogService.updateIngredientLibraryItem(
      itemId,
      body ?? {},
      req.adminUser.sub,
    );
    return { success: true, data };
  }

  @Delete('ingredient-library/items/:itemId')
  async deleteIngredientLibraryItem(
    @Param('itemId') itemId: string,
    @Query('categoryId') categoryId: string | undefined,
    @Req() req: any,
  ) {
    const data = await this.catalogService.deleteIngredientLibraryItem(
      itemId,
      req.adminUser.sub,
      categoryId,
    );
    return { success: true, data };
  }
}
