import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saladova_customer/main.dart';
import 'package:saladova_customer/screens/entry/onboarding_screen.dart';
import 'package:saladova_customer/screens/entry/otp_verification_screen.dart';
import 'package:saladova_customer/screens/entry/phone_login_screen.dart';
import 'package:saladova_customer/screens/entry/splash_screen.dart';
import 'package:saladova_customer/services/phone_auth_service.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

void main() {
  testWidgets(
      'Entry flow loads full-screen images and completes Splash -> Onboarding (arrow only) -> White Login -> OTP -> Home',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const fastAuth = LocalDevPhoneAuthProvider(
      simulatedLatency: Duration.zero,
    );

    // 1. Verify exact onboarding and logo assets resolve cleanly
    await tester.runAsync(() async {
      for (final key in const [
        'assets/images/start/start-salad.jpg',
        'assets/images/start/start-wrap.jpg',
        'assets/images/start/start-smoothiejpg.jpg',
        'assets/images/start/start-natural.jpg',
        'assets/images/logo/saladova_logo.png',
      ]) {
        final data = await rootBundle.load(key);
        expect(data.lengthInBytes, greaterThan(0), reason: 'Asset $key failed to load');
      }
    });

    // 2. App starts at Splash Screen
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(0.70)),
            child: child!,
          );
        },
        theme: AppTheme.lightTheme,
        home: const SplashScreen(
          authProvider: fastAuth,
          transitionDelay: Duration(milliseconds: 500),
        ),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Eat Fresh. Live Bold.'), findsOneWidget);

    // Wait for automatic splash transition into Slide 1 (Fresh Salads)
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('FRESH SALADS'), findsOneWidget);
    expect(find.text('FRESHNESS'), findsOneWidget);
    expect(find.text('IN EVERY BOWL'), findsOneWidget);
    // Arrow-only navigation: no NEXT / GET STARTED labels
    expect(find.text('NEXT'), findsNothing);
    expect(find.text('GET STARTED'), findsNothing);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);

    // 3. Tap white circular arrow -> Slide 2 (Fresh Wraps)
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();
    expect(find.text('FRESH WRAPS'), findsOneWidget);
    expect(find.text('FRESHLY'), findsOneWidget);
    expect(find.text('WRAPPED'), findsOneWidget);
    expect(find.text('GOODNESS'), findsOneWidget);

    // Backward horizontal swipe returns cleanly to Slide 1, then forward back to Slide 2
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('FRESH SALADS'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('FRESH WRAPS'), findsOneWidget);

    // 4. Tap circular arrow -> Slide 3 (Fresh Smoothies)
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();
    expect(find.text('FRESH SMOOTHIES'), findsOneWidget);
    expect(find.text('SIP'), findsOneWidget);
    expect(find.text('INTO FRESHNESS'), findsOneWidget);

    // 5. Tap circular arrow -> Slide 4 (Natural Products) with identical arrow control
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();
    expect(find.text('NATURAL PRODUCTS'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('NATURAL.'), findsOneWidget);
    expect(find.text('SIMPLY GOOD.'), findsOneWidget);
    expect(find.text('GET STARTED'), findsNothing);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);

    // 6. Tapping arrow on Slide 4 opens redesigned pure-white Welcome Back Login screen
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneLoginScreen), findsOneWidget);
    expect(find.byType(MainLayoutScreen), findsNothing);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Enter your mobile number to continue.'), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);

    // Send OTP button starts disabled before a valid 10-digit number is entered
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Send OTP'))
          .onPressed,
      isNull,
    );

    // Invalid short number keeps Send OTP disabled and displays validation on submit
    await tester.enterText(find.byType(TextField), '98765');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Send OTP'))
          .onPressed,
      isNull,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid 10-digit mobile number.'), findsOneWidget);
    expect(find.byType(OtpVerificationScreen), findsNothing);

    // Valid 10-digit mobile enables Send OTP and proceeds to OTP Verification
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Send OTP'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpVerificationScreen), findsOneWidget);
    expect(find.text('VERIFY OTP'), findsNWidgets(2));
    expect(find.text('Welcome Back!'), findsOneWidget);
    expect(
      find.text('Enter the 6-digit verification code sent to your mobile number.'),
      findsOneWidget,
    );
    expect(find.text('+91 9876543210'), findsOneWidget);
    expect(find.text('Change Number'), findsOneWidget);
    // Visible Dev Test OTP banner must NOT appear on screen
    expect(find.textContaining('Dev Test OTP'), findsNothing);
    // VERIFY OTP starts disabled until all 6 digits are entered
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'VERIFY OTP'),
          )
          .onPressed,
      isNull,
    );

    // Change Number pops cleanly back to Login screen
    await tester.tap(find.text('Change Number'));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneLoginScreen), findsOneWidget);

    // Submit phone again
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.byType(OtpVerificationScreen), findsOneWidget);

    // Invalid 6-digit OTP enables submit, blocks Home, and displays error
    await tester.enterText(find.byType(TextField), '999999');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'VERIFY OTP'));
    await tester.pumpAndSettle();
    expect(
      find.text('Invalid verification code. Please check and try again.'),
      findsOneWidget,
    );
    expect(find.byType(MainLayoutScreen), findsNothing);

    // Resend OTP works once 30s countdown reaches 0
    expect(find.textContaining('Resend OTP (00:'), findsOneWidget);
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('Resend OTP'), findsOneWidget);
    await tester.tap(find.text('Resend OTP'));
    await tester.pumpAndSettle();
    expect(find.text('Resend OTP (00:30)'), findsOneWidget);

    // Valid fixed dev OTP 123456 verifies and navigates to existing Home Page
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'VERIFY OTP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(find.byType(MainLayoutScreen), findsOneWidget);
    expect(find.byType(OtpVerificationScreen), findsNothing);
    expect(find.text('Explore'), findsOneWidget);
  });

  testWidgets('Full-screen onboarding & underline Login lay out cleanly on web viewport',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 850);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const fastAuth = LocalDevPhoneAuthProvider(simulatedLatency: Duration.zero);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const OnboardingScreen(authProvider: fastAuth),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FRESHNESS'), findsOneWidget);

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
  });
}
