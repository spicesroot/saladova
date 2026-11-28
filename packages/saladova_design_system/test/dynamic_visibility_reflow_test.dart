import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  group('Global Visibility and Dynamic Layout Reflow Tests', () {
    testWidgets('HIDE state completely unmounts component with zero width and height', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: DynamicVisibilityWrapper(
              componentKey: 'homepage.hero_banner',
              state: VisibilityState.hide,
              child: Container(
                width: 300,
                height: 200,
                color: Colors.blue,
                child: const Text('Hero Content'),
              ),
            ),
          ),
        ),
      );

      // Verify that the inner content is NOT rendered
      expect(find.text('Hero Content'), findsNothing);

      // Verify zero dimension (zero-gap reflow)
      final size = tester.getSize(find.byType(DynamicVisibilityWrapper));
      expect(size.width, 0.0);
      expect(size.height, 0.0);
    });

    testWidgets('SHOW state renders full component and dimensions', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: DynamicVisibilityWrapper(
              componentKey: 'homepage.hero_banner',
              state: VisibilityState.show,
              child: Container(
                width: 300,
                height: 200,
                color: Colors.blue,
                child: const Text('Hero Content'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Hero Content'), findsOneWidget);
      final size = tester.getSize(find.byType(DynamicVisibilityWrapper));
      expect(size.width, 300.0);
      expect(size.height, 200.0);
    });

    testWidgets('DISABLE state renders with IgnorePointer and 45% Opacity', (WidgetTester tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: DynamicVisibilityWrapper(
              componentKey: 'product.avocado_salad.cta',
              state: VisibilityState.disable,
              child: ElevatedButton(
                onPressed: () => tapped = true,
                child: const Text('Add to Bag'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Add to Bag'), findsOneWidget);

      // Verify IgnorePointer inside wrapper
      final ignorePointer = tester.widget<IgnorePointer>(
        find.descendant(
          of: find.byType(DynamicVisibilityWrapper),
          matching: find.byType(IgnorePointer),
        ),
      );
      expect(ignorePointer.ignoring, true);

      // Verify Opacity 0.45 inside wrapper
      final opacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(DynamicVisibilityWrapper),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, 0.45);

      // Attempt tap and confirm click is ignored
      await tester.tap(find.text('Add to Bag'), warnIfMissed: false);
      await tester.pump();
      expect(tapped, false);
    });

    testWidgets('Row and Grid Auto-Reflow when middle card is hidden (No empty slots)', (WidgetTester tester) async {
      // Set desktop viewport
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Row(
              children: [
                const SizedBox(width: 200, height: 100, child: Text('Card 1')),
                DynamicVisibilityWrapper(
                  componentKey: 'card.promotional_card',
                  state: VisibilityState.hide, // Hidden!
                  child: const SizedBox(width: 200, height: 100, child: Text('Card 2')),
                ),
                const SizedBox(width: 200, height: 100, child: Text('Card 3')),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Card 1'), findsOneWidget);
      expect(find.text('Card 2'), findsNothing);
      expect(find.text('Card 3'), findsOneWidget);

      // Position of Card 1
      final card1Pos = tester.getTopLeft(find.text('Card 1'));
      // Position of Card 3 should be adjacent to Card 1 (x = 200) because Card 2 has zero width!
      final card3Pos = tester.getTopLeft(find.text('Card 3'));

      expect(card1Pos.dx, 0.0);
      expect(card3Pos.dx, 200.0); // Exact auto-reflow with zero gap!
    });

    testWidgets('Dynamic Reflow across Viewports: Desktop, Tablet, Mobile', (WidgetTester tester) async {
      final viewports = [
        const Size(1280, 800), // Desktop
        const Size(768, 1024), // Tablet
        const Size(390, 844),  // Mobile
      ];

      for (final vp in viewports) {
        tester.view.physicalSize = vp;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Column(
                children: [
                  DynamicVisibilityWrapper(
                    componentKey: 'section.banner',
                    state: VisibilityState.hide,
                    child: const Text('Banner'),
                  ),
                  const Text('Content Below Banner'),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Banner'), findsNothing);
        expect(find.text('Content Below Banner'), findsOneWidget);

        // Content below banner should be at top: y = 0
        final contentPos = tester.getTopLeft(find.text('Content Below Banner'));
        expect(contentPos.dy, 0.0);
      }
      tester.view.resetPhysicalSize();
    });
  });
}
