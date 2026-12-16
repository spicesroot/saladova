import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/screens/product_customization_sheet.dart';
import 'package:saladova_customer/screens/product_detail_sheet.dart';

void main() {
  const sampleSalad = CatalogProduct(
    id: 'test-salad-1',
    name: 'Test Superfood Salad',
    category: 'SALADS',
    price: 299,
    portion: '350g',
    tag: 'Signature',
    description: 'Fresh hydroponic greens with avocado and quinoa.',
    imagePath: 'assets/images/categories/cat_ready_salads.png',
    calories: 340,
    protein: 18,
    carbs: 28,
    fats: 14,
    ingredients: ['Romaine Lettuce', 'Avocado', 'Quinoa'],
    allergens: ['None'],
  );

  for (final navBarHeight in [48.0, 24.0]) {
    testWidgets(
      'ProductCustomizationSheet bottom bar sits above ${navBarHeight}dp Android nav bar',
      (WidgetTester tester) async {
        const screenSize = Size(480, 960);
        tester.view.physicalSize = screenSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: screenSize,
                viewPadding: EdgeInsets.only(bottom: navBarHeight),
                padding: EdgeInsets.zero, // simulates showModalBottomSheet consuming padding
              ),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: ProductCustomizationSheet(
                    product: sampleSalad,
                    onAddToCart: (_, __) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final addButton = find.text('Add to Bag');
        expect(addButton, findsOneWidget);
        final rect = tester.getRect(addButton);
        expect(
          rect.bottom,
          lessThanOrEqualTo(screenSize.height - navBarHeight),
        );
      },
    );

    testWidgets(
      'ProductDetailSheet bottom bar sits above ${navBarHeight}dp Android nav bar',
      (WidgetTester tester) async {
        const screenSize = Size(540, 960);
        tester.view.physicalSize = screenSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: screenSize,
                viewPadding: EdgeInsets.only(bottom: navBarHeight),
                padding: EdgeInsets.zero,
              ),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: ProductDetailSheet(
                    product: sampleSalad,
                    onAddToCart: (_, __) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final addButton = find.textContaining('Add to Bag');
        expect(addButton, findsOneWidget);
        final rect = tester.getRect(addButton);
        expect(
          rect.bottom,
          lessThanOrEqualTo(screenSize.height - navBarHeight),
        );
      },
    );
  }
}
