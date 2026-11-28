import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/main.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  testWidgets('SaladovaApp Day 2 Suite: Pure White canvas, Catalog search, BYOS Stepper, and Cart Staging', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 850);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MainLayoutScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify Brand Title and Pure White Canvas
    expect(find.text('SALADOVA'), findsAtLeastNWidgets(1));
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, equals(AppColors.pureWhite));

    // 2. Verify Catalog Products are loaded
    expect(find.text('Avocado Zest & Quinoa Crunch'), findsOneWidget);
    expect(find.text('Smoked Tofu Teriyaki Warm Bowl'), findsOneWidget);
    expect(find.text('Herb Grilled Paneer Protein Feast'), findsOneWidget);

    // 3. Test Category Filter
    await tester.tap(find.widgetWithText(FilterChip, 'Ready Salads'));
    await tester.pumpAndSettle();
    expect(find.text('Category: READY SALADS (2)'), findsOneWidget);

    // Reset filter
    await tester.tap(find.widgetWithText(FilterChip, 'All Items'));
    await tester.pumpAndSettle();

    // 4. Test BYOS Stepper Flow
    await tester.tap(find.text('Build Your Salad (BYOS)'));
    await tester.pumpAndSettle();
    expect(find.text('Launch Interactive BYOS Stepper'), findsOneWidget);

    await tester.tap(find.text('Launch Interactive BYOS Stepper'));
    await tester.pumpAndSettle();

    // Verify Stepper Header & Steps
    expect(find.text('Build Your Custom Salad'), findsOneWidget);
    expect(find.text('1. Greens'), findsOneWidget);

    // Tap Tab 4 (Dressing)
    await tester.tap(find.text('4. Dressing'));
    await tester.pumpAndSettle();
    expect(find.text('Choose Spices Roots Signature Dressing'), findsOneWidget);

    // Add Custom Salad to Bag
    final addByosBtn = find.widgetWithText(ElevatedButton, 'Add Custom Salad to Bag (₹339)');
    expect(addByosBtn, findsOneWidget);
    await tester.tap(addByosBtn);
    await tester.pumpAndSettle();

    // 5. Open Cart Sheet and Verify Staging
    final bagBtn = find.widgetWithText(OutlinedButton, 'Bag (1)');
    expect(bagBtn, findsOneWidget);
    await tester.tap(bagBtn);
    await tester.pumpAndSettle();

    expect(find.text('Your Fresh Bag'), findsOneWidget);
    expect(find.text('Custom Artisanal Salad'), findsOneWidget);
    expect(find.textContaining('Validated within 5km Cloud Kitchen Radius'), findsOneWidget);
    expect(find.textContaining('Horamavu'), findsOneWidget);
    expect(find.text('Total Payable'), findsOneWidget);
  });
}
