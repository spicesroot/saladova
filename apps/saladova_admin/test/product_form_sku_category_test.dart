import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_admin/core/api/admin_api_client.dart';
import 'package:saladova_admin/core/auth/admin_session_controller.dart';
import 'package:saladova_admin/features/catalog/category_form_config.dart';
import 'package:saladova_admin/features/catalog/screens/product_form_screen.dart';

class _FakeAdminApiClient extends AdminApiClient {
  Map<String, dynamic>? lastCreatedPayload;
  Map<String, dynamic>? lastUpdatedPayload;

  final List<Map<String, dynamic>> fakeCategories = [
    {'id': 'cat-salads', 'code': 'SALADS', 'name': 'Salads'},
    {'id': 'cat-bev', 'code': 'BEVERAGES', 'name': 'Beverages'},
    {'id': 'cat-vinegar', 'code': 'VINEGAR', 'name': 'Natural Vinegar'},
    {'id': 'cat-spices', 'code': 'SPICES', 'name': 'Natural Spices'},
  ];

  final Map<String, dynamic> existingSalad = {
    'id': 'prod-salad-1',
    'categoryId': 'cat-salads',
    'sku': 'SALAD-AVOCADO-CRUNCH',
    'name': 'Avocado Zest & Quinoa Crunch',
    'description': 'Fresh avocado salad.',
    'productType': 'READY_SALAD',
    'measurementType': 'FIXED_VARIANT',
    'basePrice': 299,
    'baseQuantity': 1,
    'unitOfMeasure': 'g',
    'minQuantity': 1,
    'quantityStep': 1,
    'imageUrl': 'https://example.supabase.co/storage/v1/object/public/saladova-media/products/salad.webp',
    'isActive': true,
    'metadataJson': <String, dynamic>{
      'ingredientBreakdown': [
        {
          'name': 'Broccoli',
          'grams': 60,
          'unit': 'g',
          'isVisible': true,
        },
      ],
    },
    'pricingTiers': <dynamic>[],
  };

  @override
  Future<Map<String, dynamic>> getAdminProductFormContext({
    String? productId,
    String? categoryId,
  }) async {
    return {
      'categories': fakeCategories,
      'inventoryItems': <dynamic>[],
      'addOns': <dynamic>[
        {
          'id': 'addon-broccoli',
          'name': 'Broccoli',
          'imagePath': 'assets/images/ingredients/addon_broccoli.webp',
        },
        {
          'id': 'addon-tomatoes',
          'name': 'Cherry Tomatoes',
          'imagePath': 'assets/images/ingredients/addon_cherry_tomatoes.webp',
        },
      ],
      'ingredientLibrary': {
        'groups': [
          {'key': 'VEGGIES', 'label': 'Veggies', 'displayOrder': 1},
          {'key': 'TOPPINGS', 'label': 'Toppings', 'displayOrder': 2},
        ],
        'items': [
          {
            'id': 'veg-spinach',
            'name': 'Baby Spinach Leaves',
            'groupKey': 'VEGGIES',
            'imagePath': '',
            'displayOrder': 1,
          },
          {
            'id': 'addon-broccoli',
            'name': 'Broccoli',
            'groupKey': 'TOPPINGS',
            'imagePath': '',
            'displayOrder': 2,
          },
          {
            'id': 'addon-tomatoes',
            'name': 'Cherry Tomatoes',
            'groupKey': 'TOPPINGS',
            'imagePath': '',
            'displayOrder': 3,
          },
        ],
      },
      if (productId == 'prod-salad-1') 'product': existingSalad,
    };
  }

  @override
  Future<Map<String, dynamic>> createAdminProduct(
    Map<String, dynamic> payload,
  ) async {
    lastCreatedPayload = payload;
    return {
      'success': true,
      'data': {'id': 'new-prod-1', ...payload},
    };
  }

  @override
  Future<Map<String, dynamic>> updateAdminProduct(
    String productId,
    Map<String, dynamic> payload,
  ) async {
    lastUpdatedPayload = payload;
    return {
      'success': true,
      'data': {'id': productId, ...payload},
    };
  }
}

void main() {
  group('Admin ProductFormScreen Auto-SKU & Inherited Category Tests', () {
    testWidgets(
      'Create from Salads inherits category, hides category dropdown, and auto-generates editable SKU',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final api = _FakeAdminApiClient();
        final session = AdminSessionController(apiClient: api);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductFormScreen(
                session: session,
                initialCategoryId: 'cat-salads',
                initialProductType: 'READY_SALAD',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Category dropdown and Salad-excluded fields must NOT be present for Salads.
        expect(find.widgetWithText(DropdownButtonFormField<String>, 'Category *'),
            findsNothing);
        expect(
            find.widgetWithText(
                DropdownButtonFormField<String>, 'Measurement Type *'),
            findsNothing);
        expect(find.text('Add Pack Size'), findsNothing);
        expect(find.text('6. Product Configuration & Selection Groups'),
            findsNothing);
        expect(find.widgetWithText(TextFormField, 'Base Quantity *'),
            findsNothing);
        expect(find.widgetWithText(TextFormField, 'Unit of Measure *'),
            findsNothing);
        expect(find.widgetWithText(TextFormField, 'Min Quantity *'),
            findsNothing);
        expect(find.widgetWithText(TextFormField, 'Max Quantity (Optional)'),
            findsNothing);
        expect(find.widgetWithText(TextFormField, 'Quantity Step *'),
            findsNothing);

        // Essential Salad fields MUST remain present.
        expect(find.widgetWithText(TextFormField, 'Base Price (₹) *'),
            findsOneWidget);
        expect(find.text('Salads (SALADS)'), findsOneWidget);

        // Section 3: Complete Ingredient Library loaded into Recipe Breakdown by group
        // with separate Qty and Price fields; Section 6 Assigned Add-Ons removed.
        expect(find.text('Veggies (1)'), findsOneWidget);
        expect(find.text('Toppings (2)'), findsOneWidget);
        expect(find.text('Baby Spinach Leaves'), findsOneWidget);
        expect(find.text('Broccoli'), findsOneWidget);
        expect(find.text('Cherry Tomatoes'), findsOneWidget);
        expect(find.textContaining('Assigned Add-Ons'), findsNothing);

        final qtyFields = find.widgetWithText(TextFormField, 'Qty');
        final priceFields = find.widgetWithText(TextFormField, 'Price');
        expect(qtyFields, findsNWidgets(3));
        expect(priceFields, findsNWidgets(3));

        await tester.ensureVisible(qtyFields.at(1));
        await tester.enterText(qtyFields.at(1), '75');
        await tester.enterText(priceFields.at(1), '35');
        await tester.pump();
        expect(
          tester.widget<TextFormField>(qtyFields.at(1)).controller!.text,
          '75',
        );
        expect(
          tester.widget<TextFormField>(priceFields.at(1)).controller!.text,
          '35',
        );
        expect(
          tester.widget<TextFormField>(qtyFields.last).controller!.text,
          isEmpty,
        );

        // Enter product name -> SKU updates automatically with SALADS prefix.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Product Name *'),
          'Green Detox Bowl',
        );
        await tester.pump();

        final skuField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'SKU (Auto-generated)'),
        );
        final generatedSku = skuField.controller!.text;
        expect(generatedSku, startsWith('SALADS-GREEN-DETOX-BOWL-'));

        // Verify SKU remains editable by Admin.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'SKU (Auto-generated)'),
          'CUSTOM-SALAD-99',
        );
        await tester.pump();
        expect(skuField.controller!.text, 'CUSTOM-SALAD-99');
      },
    );

    testWidgets(
      'Create from Pantry Vinegar shows simplified 9-field form with ml pack sizes',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final api = _FakeAdminApiClient();
        final session = AdminSessionController(apiClient: api);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductFormScreen(
                session: session,
                initialCategoryId: 'cat-vinegar',
                initialProductType: 'SPICES_ROOTS_PRODUCT',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simplified Pantry fields must be visible
        expect(find.text('Natural Vinegar (VINEGAR)'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Product Name *'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Base Price (₹) *'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Description'), findsOneWidget);
        expect(find.text('Add Pack Size'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'About the Product'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Ingredients'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Allergen & Quality Information'),
            findsOneWidget);

        // Fresh Menu & unnecessary fields must NOT be present
        expect(
            find.widgetWithText(
                DropdownButtonFormField<String>, 'Measurement Type *'),
            findsNothing);
        expect(find.text('2. Nutrition & Serving Size'), findsNothing);
        expect(find.text('3. Ingredients & Recipe Breakdown (What Is Inside)'),
            findsNothing);
        expect(find.text('6. Product Configuration & Selection Groups'),
            findsNothing);
        expect(find.widgetWithText(TextFormField, 'Base Quantity *'),
            findsNothing);

        // Add Pack Size defaults to ml dropdown for Vinegar and hides duplicate Base Price
        await tester.tap(find.text('Add Pack Size'));
        await tester.pump();
        expect(find.widgetWithText(DropdownButtonFormField<String>, 'Unit *'),
            findsOneWidget);
        expect(find.text('ml'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Base Price (₹) *'),
            findsNothing);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Product Name *'),
          'Raw Apple Vinegar',
        );
        await tester.pump();

        final skuField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'SKU (Auto-generated)'),
        );
        expect(skuField.controller!.text, startsWith('VINEGAR-RAW-APPLE-VINEGAR-'));
      },
    );

    testWidgets(
      'Create from Pantry Spices shows simplified form with grams (g) pack sizes',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final api = _FakeAdminApiClient();
        final session = AdminSessionController(apiClient: api);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductFormScreen(
                session: session,
                initialCategoryId: 'cat-spices',
                initialProductType: 'SPICES_ROOTS_PRODUCT',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Natural Spices (SPICES)'), findsOneWidget);
        expect(find.text('Add Pack Size'), findsOneWidget);

        await tester.tap(find.text('Add Pack Size'));
        await tester.pump();
        expect(find.widgetWithText(DropdownButtonFormField<String>, 'Unit *'),
            findsOneWidget);
        expect(find.text('g'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, 'Base Price (₹) *'),
            findsNothing);
      },
    );

    testWidgets(
      'Edit mode preserves existing SKU when name changes and inherits category',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final api = _FakeAdminApiClient();
        final session = AdminSessionController(apiClient: api);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductFormScreen(
                session: session,
                productId: 'prod-salad-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Edit mode: inherits Salads and hides Measurement Type dropdown
        expect(find.widgetWithText(DropdownButtonFormField<String>, 'Category *'),
            findsNothing);
        expect(
            find.widgetWithText(
                DropdownButtonFormField<String>, 'Measurement Type *'),
            findsNothing);
        expect(find.text('Salads (SALADS)'), findsOneWidget);

        final skuField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'SKU (Auto-generated)'),
        );
        expect(skuField.controller!.text, 'SALAD-AVOCADO-CRUNCH');

        // Verify previously saved imageUrl is preserved & displayed in Stored Image URL / Asset Path.
        final imgField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'Stored Image URL / Asset Path'),
        );
        expect(
          imgField.controller!.text,
          'https://example.supabase.co/storage/v1/object/public/saladova-media/products/salad.webp',
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Product Name *'),
          'Avocado Zest Updated',
        );
        await tester.pump();
        expect(skuField.controller!.text, 'SALAD-AVOCADO-CRUNCH');

        // Edit mode: Broccoli (60g) is restored in Recipe Breakdown while
        // Baby Spinach Leaves & Cherry Tomatoes remain empty.
        expect(find.text('Toppings (2)'), findsOneWidget);
        final qtyFields = find.widgetWithText(TextFormField, 'Qty');
        expect(qtyFields, findsNWidgets(3));
        expect(
          tester.widget<TextFormField>(qtyFields.at(1)).controller!.text,
          '60',
        );
        expect(
          tester.widget<TextFormField>(qtyFields.first).controller!.text,
          isEmpty,
        );
        expect(
          tester.widget<TextFormField>(qtyFields.last).controller!.text,
          isEmpty,
        );
      },
    );

    testWidgets(
      'Duplicate mode generates unique COPY SKU and inherits category',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final api = _FakeAdminApiClient();
        final session = AdminSessionController(apiClient: api);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductFormScreen(
                session: session,
                duplicateFromId: 'prod-salad-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Edit mode: inherits Salads and hides Measurement Type dropdown
        expect(find.widgetWithText(DropdownButtonFormField<String>, 'Category *'),
            findsNothing);
        expect(
            find.widgetWithText(
                DropdownButtonFormField<String>, 'Measurement Type *'),
            findsNothing);
        expect(find.text('Salads (SALADS)'), findsOneWidget);

        final skuField = tester.widget<TextFormField>(
          find.widgetWithText(TextFormField, 'SKU (Auto-generated)'),
        );
        expect(skuField.controller!.text, startsWith('SALAD-AVOCADO-CRUNCH-COPY-'));
      },
    );

    testWidgets(
      'Create without initialCategoryId keeps Category dropdown available',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final api = _FakeAdminApiClient();
        final session = AdminSessionController(apiClient: api);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductFormScreen(session: session),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.widgetWithText(DropdownButtonFormField<String>, 'Category *'),
            findsOneWidget);
      },
    );

    test(
      'CategoryFormRegistry applies removal ONLY to SALADS and uses safe standard defaults for all other/future categories',
      () {
        final saladsCfg = CategoryFormRegistry.forCategoryCode('SALADS');
        expect(saladsCfg.showMeasurementType, isFalse);
        expect(saladsCfg.showPackSizes, isFalse);
        expect(saladsCfg.showBaseQuantity, isFalse);
        expect(saladsCfg.showUnitOfMeasure, isFalse);
        expect(saladsCfg.showMinQuantity, isFalse);
        expect(saladsCfg.showMaxQuantity, isFalse);
        expect(saladsCfg.showQuantityStep, isFalse);
        expect(saladsCfg.showConfigurationGroups, isFalse);

        for (final other in [
          'SMOOTHIES',
          'WRAPS',
          'BEVERAGES',
          'HEALTHY_BOWLS',
          'FRESH_MEALS',
          'VINEGAR',
          'OIL',
          'SPICES',
          'SAUCE',
          'FUTURE_NEW_CATEGORY',
        ]) {
          final cfg = CategoryFormRegistry.forCategoryCode(other);
          expect(cfg.showMeasurementType, isTrue, reason: other);
          expect(cfg.showPackSizes, isTrue, reason: other);
          expect(cfg.showBaseQuantity, isTrue, reason: other);
          expect(cfg.showUnitOfMeasure, isTrue, reason: other);
          expect(cfg.showMinQuantity, isTrue, reason: other);
          expect(cfg.showMaxQuantity, isTrue, reason: other);
          expect(cfg.showQuantityStep, isTrue, reason: other);
          expect(cfg.showConfigurationGroups, isTrue, reason: other);
        }
      },
    );
  });
}
