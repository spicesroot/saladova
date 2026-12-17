# Final Owner Approval Checklist (Direct Production Launch)

Before executing any Production action, explicit owner approval is required for each item below:

- [ ] **1. Production Database Backup Verified** (`SALADOVA` / `tyahfdbidcmwhkphicsk` — archive created, size & restore verified).
- [ ] **2. Git Commit & Push Approved** (commit local Phase 3/3.5/4/Production-readiness changes on `main` and push to `origin/main`).
- [ ] **3. Production Prisma Migration Approved** (`npx prisma migrate deploy` for `20261208080000` through `20261216100000_ecommerce_shipping_coupons_returns`).
- [ ] **4. Production Environment Variables Verified** (`ADMIN_OTP_QA_MODE` disabled in Production, `CORS_ORIGIN` verified, `--dart-define` `API_BASE_URL` / `API_ORIGIN` / `CUSTOMER_WEB_ORIGIN` confirmed).
- [ ] **5. Vercel Production Deployments Approved** (`saladova-api`, `saladova-admin`, `saladova-web`).
- [ ] **6. Mobile Release Signing (When Ready for Store Submission):**
  - Android: Configure Play Store release keystore in `apps/saladova_customer/android/app/build.gradle.kts`.
  - iOS: Configure Apple Distribution certificate & provisioning profile in Xcode for `com.saladova.saladovaCustomer`.
- [ ] **7. Post-Launch Business Configuration:**
  - Enter default `ShippingZone`, final branding, and initial 4–5 products (~1,000 bottles) via Admin.
  - Activate Fast2SMS & Razorpay in a future phase after company registration and KYC.
