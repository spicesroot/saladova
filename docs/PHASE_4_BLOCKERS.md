# Phase 4 Blockers & Required Owner Approvals (Direct Production Strategy)

> **Strategy Update:** Per owner decision, **no Staging environment** (no Staging Supabase, no Staging Vercel) will be created. All remaining blockers apply to **Direct Production Launch**.

---

## 1. Production Database & Deployment Blockers (Requires Owner Approval)

1. **Verified Production Supabase Database Backup:** Must be created and verified (with restore feasibility check) before executing any pending Prisma migrations (`20261208080000` through `20261216100000_ecommerce_shipping_coupons_returns`).
2. **Owner Migration Approval:** Explicit approval to run `npx prisma migrate deploy` against Production `DIRECT_URL`.
3. **Git Commit & Push Approval:** Explicit approval to commit the 73 local changes and push to `origin/main`.
4. **Production Deployment Approval:** Explicit approval to deploy `saladova-api`, `saladova-web`, and `saladova-admin` to Vercel Production.
5. **Production Environment Verification:**
   - Verify `ADMIN_OTP_QA_MODE` is `false`/unset on Production `saladova-api`.
   - Verify `CORS_ORIGIN` includes the Production `saladova-web` and `saladova-admin` domains.
   - Verify `FAST2SMS_API_KEY` if live SMS OTP/notifications are required (otherwise falls back to `SYSTEM_LOG_STUB`).

---

## 2. Deferred Business & Product Inputs

1. **Payment Gateway (Deferred):** Razorpay/gateway integration remains on hold pending company registration and KYC (`COD` and `PAYMENT_PENDING` active).
2. **Brand Identity:** Final brand name, logo, colour palette, and domain names (can be finalized separately).
3. **Initial Catalog:** Final 4–5 product names, SKUs, pack sizes, prices, and ~1,000-bottle initial inventory counts (entered via Admin after Production migration).
