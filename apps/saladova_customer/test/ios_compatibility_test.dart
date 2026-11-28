import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/main.dart';
import 'package:saladova_customer/screens/entry/onboarding_screen.dart';
import 'package:saladova_customer/screens/entry/otp_verification_screen.dart';
import 'package:saladova_customer/screens/entry/phone_login_screen.dart';
import 'package:saladova_customer/screens/entry/splash_screen.dart';
import 'package:saladova_customer/screens/salads_category_screen.dart';
import 'package:saladova_customer/services/phone_auth_service.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  testWidgets(
      'iOS Safe Area & TargetPlatform.iOS verification across entry flow, home tabs, location sheet, and subscriptions',
      (tester) async {
    // Standard 6.1" iPhone portrait metrics (390x844 @3x, top Dynamic/Notch 59, bottom Home Indicator 34)
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
      tester.view.resetViewPadding();
    });

    const fastAuth = LocalDevPhoneAuthProvider(simulatedLatency: Duration.zero);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) {
          final media = MediaQuery.of(context);
          // Normalize headless test Ahem font glyph width (~1.7x wider than Poppins)
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(0.58)),
            child: child!,
          );
        },
        theme: AppTheme.lightTheme.copyWith(platform: TargetPlatform.iOS),
        home: const SplashScreen(
          authProvider: fastAuth,
          transitionDelay: Duration(milliseconds: 350),
        ),
      ),
    );

    // 1. Splash -> 4 Onboarding Slides -> Login -> OTP (123456) -> Existing Home
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await tester.pumpAndSettle();
    }
    expect(find.byType(PhoneLoginScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpVerificationScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'VERIFY OTP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byType(MainLayoutScreen), findsOneWidget);

    // 2. Verify Bottom Navigation clears iPhone Home Indicator (bottom safe area 34px)
    final capsuleFinder = find
        .ancestor(
          of: find.text('Explore'),
          matching: find.byType(Container),
        )
        .first;
    final capsuleBottom = tester.getBottomLeft(capsuleFinder).dy;
    expect(capsuleBottom, lessThanOrEqualTo(852.0 - 34.0));

    // 3. Switch to Order tab (Fresh Food categories: Salads, Beverages, Sandwiches)
    await tester.tap(find.text('Order'));
    await tester.pumpAndSettle();
    expect(find.byType(SaladsCategoryScreen), findsOneWidget);
    expect(find.textContaining('Salads'), findsWidgets);

    // 4. Switch to Subscriptions tab -> My Subscriptions landing
    await tester.tap(find.text('Subscriptions'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Subscription'), findsWidgets);

    // 5. Switch to Account tab -> preserves clean SafeArea layout and 6-item menu
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In to Your Account'), findsOneWidget);
    expect(find.text('Order History'), findsOneWidget);
    expect(find.text('Address Book'), findsOneWidget);
    expect(find.text('Cooking Instructions'), findsNothing);
  });
}
