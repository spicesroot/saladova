# Staging Environment Setup Guide

> **Rule:** Staging must be **100% isolated** from existing production Supabase (`SALADOVA`) and Vercel (`saladova-admin`, `saladova-api`, `saladova-web`) projects.

---

## 1. Staging Database (New Supabase Project)

1. Create a new Supabase project (e.g., `natural-ecommerce-staging`) in the organization dashboard.
2. Copy its pooled `DATABASE_URL` and direct `DIRECT_URL` (never reuse production `SALADOVA` credentials).
3. Create a private/public storage bucket for product & banner media uploads (matching the existing `MediaModule` storage configuration).
4. Apply schema migrations cleanly on Staging:
   ```bash
   cd backend
   DATABASE_URL="<STAGING_DATABASE_URL>" DIRECT_URL="<STAGING_DIRECT_URL>" npx prisma migrate deploy
   ```
5. Seed initial Admin user + default `ShippingZone` (`PAN_INDIA`) on Staging.

---

## 2. Staging Backend API (New Vercel Project or Staging Branch)

1. Create a **new** Vercel project (e.g., `ecommerce-api-staging`) pointing to the `backend` root directory.
2. Configure Staging Environment Variables:
   - `DATABASE_URL` = Staging Supabase pooled URL
   - `DIRECT_URL` = Staging Supabase direct URL
   - `JWT_SECRET` / `ADMIN_JWT_SECRET` = Newly generated staging secrets (never copy production secrets)
   - `FAST2SMS_API_KEY` = Optional staging SMS key (if omitted, `NotificationsService` logs cleanly via `SYSTEM_LOG_STUB`)
   - `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` = Staging Supabase project keys
   - **Do NOT** add Razorpay or payment gateway credentials at this stage.
3. Verify `/api/v1/health` and `/api/v1/delivery/shipping-zones` on the Staging API URL.

---

## 3. Staging Admin & Customer Web (New Vercel Projects)

1. **Staging Admin Web (`ecommerce-admin-staging`):**
   - Build from `apps/saladova_admin` with `--dart-define`:
     - `API_BASE_URL=<STAGING_API_URL>`
     - `API_ORIGIN=<STAGING_API_URL>`
     - `CUSTOMER_WEB_ORIGIN=<STAGING_WEB_URL>`
2. **Staging Customer Web (`ecommerce-web-staging`):**
   - Build from `apps/saladova_customer` with `--dart-define`:
     - `API_BASE_URL=<STAGING_API_URL>`
3. Verify CORS on the Staging Backend allows `<STAGING_ADMIN_URL>` and `<STAGING_WEB_URL>`.

---

## 4. Staging Smoke Checklist

- [ ] Admin login, Product CRUD, Pack Size variants, and Inventory stock adjustment work on Staging.
- [ ] Admin Shipping Zones & Coupons CRUD work on Staging.
- [ ] Admin Promotional & Hero Banner upload, preview, ordering, and visibility toggles reflect on Customer Web Staging.
- [ ] Customer checkout places `COD` and `PAYMENT_PENDING` orders, deducts/reserves stock, applies coupons, and records `ShippingZone` fee.
- [ ] Admin updates courier/AWB/tracking URL; Customer sees tracking and can test pre-dispatch cancel + post-delivery return.
