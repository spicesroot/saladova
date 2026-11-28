import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/main.dart';

void main() {
  testWidgets(
      'Bottom Navigation hides smoothly on scroll down, shows on scroll up, avoids jitter, and auto-reveals at scroll end',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) {
          // Normalize headless test Ahem font glyph width (~1.4x wider than Poppins)
          // so unrelated product cards lay out without altering widget tree or metrics.
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(0.70)),
            child: child!,
          );
        },
        home: const MainLayoutScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    FractionalTranslation findCapsuleTranslation() {
      return tester.widget<FractionalTranslation>(
        find
            .ancestor(
              of: find.text('Explore'),
              matching: find.byType(FractionalTranslation),
            )
            .first,
      );
    }

    final bodyScrollViewFinder = find
        .byWidgetPredicate(
          (w) => w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
        )
        .first;
    final scrollableFinder = find
        .descendant(
          of: bodyScrollViewFinder,
          matching: find.byType(Scrollable),
        )
        .first;
    final scrollableState = tester.state<ScrollableState>(scrollableFinder);

    // 1. At top: Bottom Navigation starts visible at Offset.zero and all labels exist
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Order'), findsOneWidget);
    expect(find.text('Subscriptions'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(findCapsuleTranslation().translation, Offset.zero);

    // 2. Tiny downward micro-scroll within hysteresis threshold stays visible (no jitter)
    await tester.drag(bodyScrollViewFinder, const Offset(0, -24));
    await tester.pumpAndSettle();
    expect(findCapsuleTranslation().translation, Offset.zero);

    // 3. Nested horizontal scrollable gesture does not hide Bottom Navigation
    final horizontalScrollable = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    if (horizontalScrollable.evaluate().isNotEmpty) {
      await tester.drag(horizontalScrollable.first, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(findCapsuleTranslation().translation, Offset.zero);
    }

    // 4. Scroll down deliberately -> hides smoothly over ~280ms (not instant jump)
    await tester.drag(bodyScrollViewFinder, const Offset(0, -240));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final midHideDy = findCapsuleTranslation().translation.dy;
    expect(midHideDy, greaterThan(0.0));

    await tester.pumpAndSettle();
    final hiddenDy = findCapsuleTranslation().translation.dy;
    expect(hiddenDy, greaterThan(midHideDy));

    // 5. Scroll up deliberately -> smoothly returns to Offset.zero
    await tester.drag(bodyScrollViewFinder, const Offset(0, 180));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final midShowDy = findCapsuleTranslation().translation.dy;
    expect(midShowDy, greaterThan(0.0));
    expect(midShowDy, lessThan(hiddenDy));

    await tester.pumpAndSettle();
    expect(findCapsuleTranslation().translation, Offset.zero);

    // 6. Fast fling downward -> hides cleanly
    await tester.fling(bodyScrollViewFinder, const Offset(0, -600), 1800);
    await tester.pumpAndSettle();
    expect(findCapsuleTranslation().translation.dy, closeTo(hiddenDy, 0.01));

    // 7. Reaching end of scrollable content (maxScrollExtent) -> auto-reveals smoothly
    final maxExtent = scrollableState.position.maxScrollExtent;
    expect(maxExtent, greaterThan(200.0));

    scrollableState.position.jumpTo(maxExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final midRevealDy = findCapsuleTranslation().translation.dy;
    expect(midRevealDy, greaterThan(0.0));
    expect(midRevealDy, lessThan(hiddenDy));

    await tester.pumpAndSettle();
    expect(findCapsuleTranslation().translation, Offset.zero);

    // 8. Scrolling away from bottom (up then back down) -> resumes auto-hide
    scrollableState.position.jumpTo(maxExtent - 400);
    await tester.pump();
    await tester.drag(bodyScrollViewFinder, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(findCapsuleTranslation().translation.dy, closeTo(hiddenDy, 0.01));

    // 9. Reveal and switch to short/non-scrollable Account tab -> remains visible
    await tester.drag(bodyScrollViewFinder, const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(findCapsuleTranslation().translation, Offset.zero);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In to Your Account'), findsOneWidget);
    expect(findCapsuleTranslation().translation, Offset.zero);
  });
}
