import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/product_detail_sheet.dart';
import 'package:saladova_customer/screens/web/website_product_detail_page.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  CatalogProduct buildLiveVinegarSample() {
    return CatalogProduct.fromApiJson({
      'id': '8f71f4b4-a39a-4362-962b-7acf0faf341d',
      'name': 'Natural Wine Vinegar',
      'slug': 'natural-wine-vinegar',
      'sku': 'NAT-VINEGAR-01',
      'basePrice': '340',
      'description':
          'Naturally fermented and oak-aged artisanal red wine vinegar.',
      'isNaturalProduct': true,
      'naturalCategory': 'VINEGARS',
      'category': {'code': 'SPICES_ROOTS', 'name': 'Natural Vinegar'},
      'metadataJson': {
        'allergens': ['Sulfite-Free', 'Unpasteurized', 'Raw'],
        'packSizes': [
          {
            'unit': 'ml',
            'label': '750 ml Bottle',
            'price': 740,
            'isDefault': true,
            'isAvailable': true,
            'normalizedAmount': 750,
          },
          {
            'unit': 'ml',
            'label': '500 ml Bottle',
            'price': 340,
            'isDefault': false,
            'isAvailable': true,
            'normalizedAmount': 500,
          },
          {
            'unit': 'ml',
            'label': '200 ml Bottle',
            'price': 140,
            'isDefault': false,
            'isAvailable': true,
            'normalizedAmount': 500,
          },
        ],
      },
    });
  }

  group('NaturalPackSizeOption ID & Selection Regression Tests', () {
    test('parseList generates unique non-empty IDs when API omits id', () {
      final vinegar = buildLiveVinegarSample();
      final packs = vinegar.effectivePackSizes;
      expect(packs.length, 3);
      final ids = packs.map((e) => e.id).toSet();
      expect(ids.length, 3);
      expect(ids.every((id) => id.isNotEmpty), isTrue);

      final def = vinegar.defaultPackSizeOption;
      expect(def, isNotNull);
      expect(def!.label, '750 ml Bottle');
      expect(def.price, 740.0);

      // Variant cart item IDs must be distinct across all 3 pack sizes.
      final cartKeys = packs.map((p) => '${vinegar.id}-${p.id}').toSet();
      expect(cartKeys.length, 3);
    });

    testWidgets(
      'WebsiteProductDetailPage highlights ONLY the selected pack size and updates price on tap',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final vinegar = buildLiveVinegarSample();

        await tester.pumpWidget(
          MaterialApp(
            home: WebsiteProductDetailPage(
              slug: 'natural-wine-vinegar',
              initialProduct: vinegar,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initial load: only 1 checkmark icon (750 ml Bottle) and price ₹740.
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(find.text('₹740'), findsNWidgets(2)); // main price + 750ml chip

        // Verify only 750 ml Bottle container has purple border.
        bool hasPurpleBorder(String label) {
          final chip = find.ancestor(
            of: find.text(label),
            matching: find.byType(AnimatedContainer),
          );
          final container = tester.widget<AnimatedContainer>(chip.first);
          final deco = container.decoration as BoxDecoration;
          final border = deco.border as Border;
          return border.top.color == AppColors.brandPurple;
        }

        expect(hasPurpleBorder('750 ml Bottle'), isTrue);
        expect(hasPurpleBorder('500 ml Bottle'), isFalse);
        expect(hasPurpleBorder('200 ml Bottle'), isFalse);

        // Tap 500 ml Bottle -> switches selection & updates displayed price to ₹340.
        await tester.tap(find.text('500 ml Bottle'));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(hasPurpleBorder('750 ml Bottle'), isFalse);
        expect(hasPurpleBorder('500 ml Bottle'), isTrue);
        expect(hasPurpleBorder('200 ml Bottle'), isFalse);
        expect(find.text('₹340'), findsNWidgets(2));

        // Tap 200 ml Bottle -> switches selection & updates displayed price to ₹140.
        await tester.tap(find.text('200 ml Bottle'));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(hasPurpleBorder('750 ml Bottle'), isFalse);
        expect(hasPurpleBorder('500 ml Bottle'), isFalse);
        expect(hasPurpleBorder('200 ml Bottle'), isTrue);
        expect(find.text('₹140'), findsNWidgets(2));
      },
    );

    testWidgets(
      'ProductDetailSheet (Mobile/App) highlights ONLY one pack size at a time',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final vinegar = buildLiveVinegarSample();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProductDetailSheet(
                product: vinegar,
                onAddToCart: (_, __) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

        await tester.tap(find.text('500 ml Bottle'));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(find.textContaining('₹340'), findsWidgets);
      },
    );

    test('ProductConfigurationEngine single-select, no-default, optional & multi-select', () {
      const config = ProductConfiguration(
        groups: [
          ProductOptionGroup(
            id: 'g_single_def',
            name: 'Size',
            selectionType: ProductSelectionType.singleSelectWithDefault,
            isRequired: true,
            pricingMode: ProductPricingMode.replaceBase,
            options: [
              ProductConfigOption(id: 's', name: 'Small', price: 140),
              ProductConfigOption(id: 'm', name: 'Medium', price: 340, isDefault: true),
            ],
          ),
          ProductOptionGroup(
            id: 'g_no_def',
            name: 'Base',
            selectionType: ProductSelectionType.singleSelectNoDefault,
            isRequired: true,
            options: [
              ProductConfigOption(id: 'b1', name: 'Quinoa'),
              ProductConfigOption(id: 'b2', name: 'Kale'),
            ],
          ),
          ProductOptionGroup(
            id: 'g_opt',
            name: 'Dressing',
            selectionType: ProductSelectionType.singleSelectOptional,
            options: [
              ProductConfigOption(id: 'd1', name: 'Lemon', price: 20),
            ],
          ),
          ProductOptionGroup(
            id: 'g_multi',
            name: 'Toppings',
            selectionType: ProductSelectionType.multiSelectWithDefaults,
            options: [
              ProductConfigOption(id: 't1', name: 'Seeds', price: 30, isDefault: true),
              ProductConfigOption(id: 't2', name: 'Feta', price: 50),
            ],
          ),
        ],
      );

      var sel = ProductConfigurationEngine.initializeSelections(config);
      expect(sel['g_single_def'], ['m']);
      expect(sel['g_no_def'], isEmpty);
      expect(sel['g_opt'], isEmpty);
      expect(sel['g_multi'], ['t1']);
      expect(ProductConfigurationEngine.validateSelections(config, sel), isNotEmpty);

      sel = ProductConfigurationEngine.toggleOption(config, sel, 'g_no_def', 'b1');
      expect(ProductConfigurationEngine.validateSelections(config, sel), isEmpty);
      expect(ProductConfigurationEngine.calculateUnitPrice(100, config, sel), 370.0);

      sel = ProductConfigurationEngine.toggleOption(config, sel, 'g_opt', 'd1');
      expect(ProductConfigurationEngine.calculateUnitPrice(100, config, sel), 390.0);
      sel = ProductConfigurationEngine.toggleOption(config, sel, 'g_opt', 'd1');
      expect(sel['g_opt'], isEmpty);
      expect(ProductConfigurationEngine.calculateUnitPrice(100, config, sel), 370.0);
    });
  });
}
