# Natural Products E-Commerce Platform — Technical Handoff

> **Repository:** `/Users/macbook/Desktop/SALADOVA`
> **Untouched Backup:** `/Users/macbook/Desktop/SALADOVA_BACKUP`

---

## 1. Current Architecture Overview

- **Backend (`backend/`):** NestJS 10 + Prisma 5 + PostgreSQL (Supabase).
  - **Active Modules:** `AuthModule`, `CatalogModule`, `InventoryModule`, `OperationsModule` (Suppliers & Purchase Orders), `OrdersModule`, `DeliveryModule` (Shipping Zones & Quotes), `AdminModule`, `MediaModule` (Promotional & Banner CMS), `NotificationsModule`, `PrismaModule`.
  - **Removed Salad Modules from Active Wiring:** `ByosModule`, `SubscriptionsModule`, Kitchen manifest/batch endpoints, and EV Delivery Fleet endpoints.
- **Shared Package (`packages/saladova_core`):** Shared Dart models (`CatalogProduct`, `CustomerProfile`, `DeliveryConfig`, `ProductConfiguration`) and `SaladovaApiClient` (including shipping zones, shipping quote, order cancellation, and return request APIs).
- **Admin Dashboard (`apps/saladova_admin`):** Flutter Web Admin (`COMMERCE ADMIN`) with role-based access (`ownerAdmin` vs `staff`), Dashboard, Customers, Orders (with Courier/AWB/Tracking & Return Resolution), Products & Variants, Pricing, Coupons & Promos, Shipping Zones, Inventory & Stock Movements, Suppliers & Purchase Orders, and preserved Website Media & Website Sections CMS.
- **Customer App & Web (`apps/saladova_customer`):** Flutter Android/iOS/Web storefront with preserved Hero Carousel, Promotional Banners, Campaign Cards, Hot Picks, Natural Products Showcase, Product Detail, Cart Drawer/Sheet, Standard Shipping Checkout (`COD` & `PAYMENT_PENDING`), Order History & Tracking, Pre-dispatch Cancellation, and Return Requests.

---

## 2. Completed Modules & Verified Status

| Module | Status | Latest Verification |
|---|---|---|
| Inventory Foundation & Unit Conversions | Complete | `verify-phase1-inventory.spec.ts` (5/5 passed) |
| Suppliers & Purchase Orders | Complete | `verify-phase2-suppliers-po.spec.ts` (3/3 passed) |
| Standard Shipping Zones, Coupons, Cancel & Return | Complete | `verify-ecommerce-flow.spec.ts` (3/3 passed) |
| Shared Core (`packages/saladova_core`) | Complete | `flutter analyze` (0 issues), `flutter test` (16/16 passed) |
| Admin Dashboard (`apps/saladova_admin`) | Complete | `flutter analyze` (0 issues), `flutter test` (12/12 passed) |
| Customer Web & Mobile (`apps/saladova_customer`) | Complete | `flutter analyze --no-fatal-warnings` (0 errors, 0 warnings), `flutter test` (20/20 passed) |
| Promotional & Banner CMS | Preserved | Hero, Promo, Campaign, Media Upload & Section controls intact |

---

## 3. Deferred Items

- **Payment Gateway Integration (Razorpay / Online Payments):**
  - Intentionally deferred until company registration and business KYC verification are complete.
  - No payment SDKs, API keys, or webhook handlers are installed.
  - Orders currently support `COD` and `PAYMENT_PENDING` (`paymentStatus: 'PENDING'`) through a modular checkout flow ready for future gateway integration.

---

## 4. Remaining Owner Decisions & Deployment Prerequisites

1. **Brand Identity:** Finalize brand name, logo, typography/theme overrides, and domain names (no brand name is hardcoded in Admin/checkout).
2. **Initial Product Catalog (~4–5 Natural Products, ~1,000 Bottles):** Enter final SKUs, pack sizes, prices, and inventory quantities via the Admin Dashboard after staging DB setup.
3. **Database Backup & Migration Approval:** Complete and verify a Production Supabase database backup before running any pending Prisma migrations directly on Production (no Staging environment will be provisioned per owner decision).
4. **App Identifiers:** Keep existing Android `applicationId` and iOS `PRODUCT_BUNDLE_IDENTIFIER` until the new release plan is approved.
5. **Production Environment Verification:** Confirm `ADMIN_OTP_QA_MODE` is disabled in Production Vercel env, verify `CORS_ORIGIN`, and configure `FAST2SMS_API_KEY` if live SMS OTP/notifications are enabled.
