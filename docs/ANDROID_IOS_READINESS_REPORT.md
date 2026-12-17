# Android & iOS Application Readiness Report

> **Project:** `/Users/macbook/Desktop/SALADOVA/apps/saladova_customer`  
> **Date:** 2026-12-17  
> **Shared Core:** `packages/saladova_core` (`SaladovaApiClient` with `--dart-define=API_BASE_URL=...`)

---

## 1. Preserved Application Identifiers

- **Android `applicationId`:** `com.saladova.saladova_customer` (`android/app/build.gradle.kts`) — **PRESERVED**
- **iOS `PRODUCT_BUNDLE_IDENTIFIER`:** `com.saladova.saladovaCustomer` (`ios/Runner.xcodeproj/project.pbxproj`) — **PRESERVED**

---

## 2. Android Verification Results

| Check | Status | Details |
|---|---|---|
| **Flutter Analysis (`flutter analyze --no-fatal-infos`)** | **PASSED** | 0 errors, 0 warnings (5 minor `info` lints). |
| **Release APK (`flutter build apk --release`)** | **PASSED** | Built `build/app/outputs/flutter-apk/app-release.apk` (`95.8MB`) in `70.4s`. |
| **Release AAB (`flutter build appbundle --release`)** | **PASSED** | Built `build/app/outputs/bundle/release/app-release.aab` (`94.3MB`) in `8.4s`. |
| **Permissions & Network (`AndroidManifest.xml`)** | **PASSED** | `android.permission.INTERNET` configured in main/debug/profile manifests; HTTPS supported via `SaladovaApiClient`. |
| **Signing Configuration** | **NOT TESTED (Debug Key)** | `android/app/build.gradle.kts` `release` currently uses `signingConfigs.getByName("debug")` (Play Store upload keystore not yet configured). |
| **Physical Android Device / Live API E2E** | **NOT TESTED** | Widget/unit tests passed (`20/20`); live end-to-end checkout against Production API awaits Production migration & deployment. |

---

## 3. iOS Verification Results

| Check | Status | Details |
|---|---|---|
| **Flutter Analysis (`flutter analyze --no-fatal-infos`)** | **PASSED** | 0 errors, 0 warnings. |
| **iOS Simulator Build & Launch (`flutter build ios --simulator`)** | **PASSED** | Built `build/ios/iphonesimulator/Runner.app` in `29.1s` (Xcode `27.1`), installed and launched `com.saladova.saladovaCustomer` on `iPhone 17e` (iOS 26.5) Simulator (PID `60243`). |
| **iOS Device Build (`flutter build ios --no-codesign`)** | **PASSED** | Built `build/ios/iphoneos/Runner.app` (`60.5MB`) in `44.2s` with codesigning disabled. |
| **iOS Compatibility Widget Test (`ios_compatibility_test.dart`)** | **PASSED** | Verified `TargetPlatform.iOS`, SafeArea top/bottom insets, entry flow, Shop, and Account tabs. |
| **Info.plist & ATS** | **PASSED** | `CFBundleIdentifier` = `$(PRODUCT_BUNDLE_IDENTIFIER)`, `NSAllowsLocalNetworking = true`, HTTPS enforced for external origins. |
| **Signed IPA / Physical iOS Device** | **BLOCKED / NOT TESTED** | Apple Distribution certificate / provisioning profile & physical device not attached (`--no-codesign` used). |

---

## 4. Shared E-Commerce Feature Verification (`saladova_customer` + `saladova_core`)

- **Phone OTP & Session:** Temporary OTP flow (`120s` TTL, `5` max attempts, `devOtp` & `123456` override disabled in `NODE_ENV=production`), `flutter_secure_storage` persistence, token refresh on `401`.
- **Catalog, Variants & Media:** Natural products catalog, pack sizes, dynamic pricing, and `WebsiteHeroCarousel` / `WebsitePromotionalBannerSection` / `WebsiteCampaignCardsSection` preserved.
- **Cart, Shipping & Checkout:** `Standard Shipping` quote (`getShippingQuote`), `COD` & `PAYMENT_PENDING` (zero Razorpay/gateway SDKs or copy), pre-dispatch `Cancel Order`, `Request Return`, and courier/AWB/tracking display.
- **Salad Removal:** BYOS, Subscriptions, Kitchen, EV Fleet, and Local Delivery Slots removed from navigation, router, and checkout across Android, iOS, and Web.
