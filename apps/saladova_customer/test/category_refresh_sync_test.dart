import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/web/website_catalog_pages.dart';
import 'package:saladova_customer/services/website_app_store.dart';

void main() {
  final testCategories = [
    const CatalogCategory(
      id: 'cat-salads',
      code: 'SALADS',
      name: 'Salads',
      division: 'FRESH_FOOD',
    ),
    const CatalogCategory(
      id: 'cat-vinegar',
      code: 'VINEGAR',
      name: 'Natural Vinegar',
      division: 'NATURAL_PRODUCTS',
    ),
    const CatalogCategory(
      id: 'cat-honey',
      code: 'HONEY',
      name: 'Raw Honey',
      division: 'NATURAL_PRODUCTS',
    ),
  ];

  final testProducts = [
    CatalogProduct.fromApiJson({
      'id': 'prod-salad-1',
      'name': 'Avocado Crunch Salad',
      'basePrice': '299',
      'isNaturalProduct': false,
      'category': {'code': 'SALADS', 'name': 'Salads'},
    }),
    CatalogProduct.fromApiJson({
      'id': 'prod-vinegar-1',
      'name': 'Natural Wine Vinegar',
      'basePrice': '340',
      'isNaturalProduct': true,
      'naturalCategory': 'VINEGARS',
      'category': {'code': 'SPICES_ROOTS', 'name': 'Natural Vinegar'},
    }),
    CatalogProduct.fromApiJson({
      'id': 'prod-honey-1',
      'name': 'Wild Forest Honey',
      'basePrice': '450',
      'isNaturalProduct': true,
      'naturalCategory': 'HONEY',
      'category': {'code': 'HONEY', 'name': 'Raw Honey'},
    }),
  ];

  group('WebsiteCategoryPage Direct URL & Hard Refresh Regression Tests', () {
    testWidgets(
      'never shows "No Products Found" before both categories and products load',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final store = WebsiteAppStore.instance;

        // 1. Initial loading state
        store.seedCatalogForTest(
          categories: const [],
          products: const [],
          categoriesLoaded: false,
          productsLoaded: false,
          isLoading: true,
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: WebsiteCategoryPage(
              key: ValueKey('/natural-products/vinegar'),
              categoryCode: 'VINEGAR',
              routeName: '/natural-products/vinegar',
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('No Products Found'), findsNothing);

        // 2. Partial load (categories loaded, products still pending, even if isLoading flickers false)
        store.seedCatalogForTest(
          categories: testCategories,
          products: const [],
          categoriesLoaded: true,
          productsLoaded: false,
          isLoading: false,
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('No Products Found'), findsNothing);

        // 3. Partial load (products loaded, categories still pending)
        store.seedCatalogForTest(
          categories: const [],
          products: testProducts,
          categoriesLoaded: false,
          productsLoaded: true,
          isLoading: false,
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('No Products Found'), findsNothing);

        // 4. Complete load -> renders Natural Wine Vinegar!
        store.seedCatalogForTest(
          categories: testCategories,
          products: testProducts,
          categoriesLoaded: true,
          productsLoaded: true,
          isLoading: false,
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('No Products Found'), findsNothing);
        expect(find.text('Natural Wine Vinegar'), findsOneWidget);
      },
    );

    testWidgets(
      'shows error + Retry when API fails, and "No Products Found" only after complete empty load',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final store = WebsiteAppStore.instance;
        store.seedCatalogForTest(
          categories: const [],
          products: const [],
          categoriesLoaded: false,
          productsLoaded: false,
          isLoading: false,
          error: 'Unable to load latest catalogue. Please retry.',
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: WebsiteCategoryPage(
              key: ValueKey('/natural-products/vinegar'),
              categoryCode: 'VINEGAR',
              routeName: '/natural-products/vinegar',
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('No Products Found'), findsNothing);

        // Complete load with zero matching items in this category -> shows No Products Found
        store.seedCatalogForTest(
          categories: testCategories,
          products: [testProducts.first], // only Salad
          categoriesLoaded: true,
          productsLoaded: true,
          isLoading: false,
          error: null,
        );
        await tester.pump();

        expect(find.text('No Products Found'), findsOneWidget);
      },
    );

    testWidgets(
      'resolves dynamic future category without hardcoded route mappings',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final store = WebsiteAppStore.instance;
        store.seedCatalogForTest(
          categories: testCategories,
          products: testProducts,
          categoriesLoaded: true,
          productsLoaded: true,
          isLoading: false,
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: WebsiteCategoryPage(
              key: ValueKey('/natural-products/honey'),
              categoryCode: 'HONEY',
              routeName: '/natural-products/honey',
            ),
          ),
        );
        await tester.pump();

        expect(find.text('RAW HONEY'), findsOneWidget);
        expect(find.text('Wild Forest Honey'), findsOneWidget);
        expect(find.text('No Products Found'), findsNothing);
      },
    );

    test('CatalogProduct.fromApiJson never substitutes unrelated default image when imageUrl is null', () {
      final p = CatalogProduct.fromApiJson({
        'id': 'prod-no-img',
        'name': 'BBQ Grilled Chicken Salad',
        'basePrice': '349',
        'imageUrl': null,
        'isNaturalProduct': false,
        'category': {'code': 'SALADS', 'name': 'Salads'},
      });
      expect(p.imagePath, isEmpty);
    });
  });
}
