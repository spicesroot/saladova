import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/main.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  testWidgets(
      'E-commerce App Suite: Pure White canvas, Natural Products storefront, and no Salad/Subscription nav',
      (WidgetTester tester) async {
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

    // 1. Pure White canvas
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, equals(AppColors.pureWhite));

    // 2. Salad-specific navigation and BYOS CTAs must not be present
    expect(find.text('Subscriptions'), findsNothing);
    expect(find.text('Build Your Salad (BYOS)'), findsNothing);
    expect(find.text('Launch Interactive BYOS Stepper'), findsNothing);

    // 3. E-commerce desktop navigation is present
    expect(find.text('Products'), findsWidgets);
    expect(find.text('Account'), findsWidgets);
  });
}
