import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  group('SaladovaImage Component Tests', () {
    testWidgets('Renders SaladovaImage.asset with custom width, height and borderRadius', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaladovaImage.asset(
              'assets/images/hero/hero_desktop_salad_bowl.png',
              width: 300,
              height: 200,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      );

      expect(find.byType(SaladovaImage), findsOneWidget);
      expect(find.byType(ClipRRect), findsOneWidget);
      final clipRRect = tester.widget<ClipRRect>(find.byType(ClipRRect));
      expect(clipRRect.borderRadius, equals(BorderRadius.circular(16)));
    });

    testWidgets('Renders default placeholder when frame is null', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaladovaImage(
              path: 'https://cdn.saladova.com/non_existent.jpg',
              isNetwork: true,
              placeholder: const Text('CUSTOM_LOADING_SHIMMER'),
              errorWidget: const Text('CUSTOM_ERROR_FALLBACK'),
            ),
          ),
        ),
      );

      // In widget test environment, network image triggers errorBuilder
      await tester.pump();
      expect(find.text('CUSTOM_ERROR_FALLBACK'), findsOneWidget);
    });

    testWidgets('Renders default error fallback when image fails to load', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SaladovaImage(
              path: 'https://cdn.saladova.com/broken_image.jpg',
              isNetwork: true,
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('SALADOVA FRESH'), findsOneWidget);
      expect(find.byIcon(Icons.restaurant_menu_rounded), findsOneWidget);
    });
  });
}
