import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/models/catalog_item.dart';
import 'package:saladova_customer/models/subscription_draft.dart';
import 'package:saladova_customer/screens/web/website_subscriptions_page.dart';
import 'package:saladova_customer/services/website_app_store.dart';

void main() {
  testWidgets(
    'WebsiteSubscriptionsPage walks all 6 steps and shows 2-month calendar across month boundary',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Seed a catalog product so Stage 4 (Meals) has selectable items offline.
      WebsiteAppStore.instance.setProductsForTest(const [
        CatalogProduct(
          id: 'prod-test-salad',
          name: 'Test Harvest Bowl',
          category: 'SALADS',
          price: 299.0,
          portion: '320g',
          tag: 'HIGH PROTEIN',
          description: 'Test bowl',
          imagePath: '',
          allergens: [],
          ingredients: ['Baby Spinach'],
          calories: 380,
          protein: 24.0,
          carbs: 28.0,
          fats: 14.0,
          fibre: 7.0,
          isVeg: true,
        ),
      ]);

      await tester.pumpWidget(
        const MaterialApp(
          home: WebsiteSubscriptionsPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Stage 1: Preferences
      expect(find.text('Step 1 · Nutrition Preference'), findsOneWidget);
      expect(find.text('Plan Summary'), findsOneWidget);
      await tester.tap(find.text('Low Calorie'));
      await tester.pumpAndSettle();

      // Plan Summary updates immediately
      expect(find.text('Low Calorie'), findsWidgets);

      // Advance to Stage 2: Timings
      await tester.tap(find.text('Next →'));
      await tester.pumpAndSettle();
      expect(
        find.text('Step 2 · Meal Periods & Delivery Windows'),
        findsOneWidget,
      );

      // Advance to Stage 3: Dates
      await tester.tap(find.text('Next →'));
      await tester.pumpAndSettle();
      expect(
        find.text('Step 3 · Plan Duration & Delivery Dates'),
        findsOneWidget,
      );

      // Select 4 Weeks -> inline 2-month calendar shows current month & next month
      await tester.tap(find.text('4 Weeks'));
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final tomorrow =
          DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
      final firstMonthLabel = SubscriptionDraftController.formatMonthYear(
        DateTime(tomorrow.year, tomorrow.month, 1),
      );
      final secondMonthLabel = SubscriptionDraftController.formatMonthYear(
        DateTime(tomorrow.year, tomorrow.month + 1, 1),
      );
      expect(find.text(firstMonthLabel), findsWidgets);
      expect(find.text(secondMonthLabel), findsWidgets);
      expect(find.textContaining('Scheduled Delivery Days'), findsNothing);

      // Advance to Stage 4: Meals
      await tester.tap(find.text('Next →'));
      await tester.pumpAndSettle();
      expect(find.text('Step 4 · Weekly Meal Planner'), findsOneWidget);

      // Auto-Fill Week so meals are assigned and Continue becomes enabled
      await tester.tap(find.text('Auto-Fill Week'));
      await tester.pumpAndSettle();

      // Advance to Stage 5: Summary
      await tester.tap(find.text('Continue →'));
      await tester.pumpAndSettle();
      expect(find.text('Step 5 · Schedule Review'), findsOneWidget);

      // Advance to Stage 6: Checkout
      await tester.tap(find.text('Continue →'));
      await tester.pumpAndSettle();
      expect(find.text('Step 6 · Delivery & Confirmation'), findsOneWidget);

      // Only one Confirm Subscription button (in bottom bar, not duplicated in Plan Summary)
      expect(find.text('Confirm Subscription'), findsOneWidget);
      expect(find.text('← Back to Previous Step'), findsNothing);

      // Back button navigates cleanly to Stage 5
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Step 5 · Schedule Review'), findsOneWidget);
    },
  );
}
