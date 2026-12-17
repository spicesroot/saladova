import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/models/website_banner_config.dart';
import 'package:saladova_customer/widgets/web/website_header.dart';
import 'package:saladova_customer/widgets/web/website_hero_carousel.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  testWidgets(
      'WebsiteHeader shows only Logo, Location, Cart, and Account across desktop and mobile viewports',
      (tester) async {
    for (final size in [const Size(1280, 800), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var logoTapped = false;
      var locationTapped = false;
      var cartTapped = false;
      var accountTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            appBar: WebsiteHeader(
              selectedDeliveryAddress: const {'area': 'Horamavu'},
              cartItemCount: 3,
              isAuthenticated: true,
              onLogoTap: () => logoTapped = true,
              onLocationTap: () => locationTapped = true,
              onCartTap: () => cartTapped = true,
              onAccountTap: () => accountTapped = true,
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('SALADOVA Home'), findsOneWidget);
      expect(find.text('Horamavu'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.byTooltip('Cart'), findsOneWidget);
      expect(find.byTooltip('Account'), findsOneWidget);

      // Removed nav links & CTA must be absent
      expect(find.text('Home'), findsNothing);
      expect(find.text('Salads'), findsNothing);
      expect(find.text('Natural Products'), findsNothing);
      expect(find.text('Subscriptions'), findsNothing);
      expect(find.text('SALADOVA Member'), findsNothing);
      expect(find.text('Sign In'), findsNothing);

      await tester.tap(find.bySemanticsLabel('SALADOVA Home'));
      await tester.tap(find.text('Horamavu'));
      await tester.tap(find.byTooltip('Cart'));
      await tester.tap(find.byTooltip('Account'));
      expect(logoTapped, isTrue);
      expect(locationTapped, isTrue);
      expect(cartTapped, isTrue);
      expect(accountTapped, isTrue);
    }
  });

  testWidgets(
      'WebsiteHeroCarousel renders 4 full-width Website banners and navigates cleanly across viewports',
      (tester) async {
    for (final size in [
      const Size(1280, 800),
      const Size(768, 1024),
      const Size(390, 844),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      WebsiteHeroActionType? triggeredAction;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: WebsiteHeroCarousel(
                key: ValueKey(size),
                enableAutoPlay: false,
                onBannerAction: (action) => triggeredAction = action,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Slide 1 (banner1.jpg) full width edge-to-edge
      final carouselBox = tester.renderObject<RenderBox>(find.byType(WebsiteHeroCarousel));
      expect(carouselBox.size.width, equals(size.width));
      expect(find.text('EAT FRESH.\nLIVE BOLD.'), findsOneWidget);
      expect(find.text('Order Salads'), findsOneWidget);

      if (size.width >= 640) {
        await tester.tap(find.byIcon(Icons.arrow_forward_rounded).last);
        await tester.pumpAndSettle();
        expect(find.text('HYDRO-FRESH\nGREENS.'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_forward_rounded).last);
        await tester.pumpAndSettle();
        expect(find.text('COLD-PRESSED\n& CLEAN.'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_forward_rounded).last);
        await tester.pumpAndSettle();
        expect(find.text('100% PURE &\nARTISANAL.'), findsOneWidget);

        await tester.tap(find.text('Shop Natural'));
        expect(triggeredAction, WebsiteHeroActionType.shopNaturalProducts);
      }
    }
  });
}
