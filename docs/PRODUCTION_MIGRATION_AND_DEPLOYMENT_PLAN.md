# Production Migration & Deployment Plan (Direct Production Launch)

> **Precondition:** Do **NOT** execute any step below until the Production Supabase backup is verified and explicit owner approval is granted for each step.

---

## Step 1: Production Database Backup & Verification (Owner Required)
1. In Supabase Dashboard for project `SALADOVA` (`tyahfdbidcmwhkphicsk`), create a manual backup / `pg_dump` using Production `DIRECT_URL`:
   ```bash
   pg_dump "$PROD_DIRECT_URL" -Fc -f saladova_prod_pre_ecommerce_$(date +%Y%m%d_%H%M%S).dump
   ```
2. Verify archive integrity (`pg_restore --list <file>.dump | head`) and record file size, timestamp, and storage location.
3. Optional verification: restore into a temporary isolated local DB (`createdb verify_restore && pg_restore -d verify_restore <file>.dump`) and check row counts for `products`, `orders`, `customers`, `inventory_items`, and media/banners.

---

## Step 2: Git Checkpoint (Pending Owner Approval)
```bash
cd /Users/macbook/Desktop/SALADOVA
git status
# After owner approval:
git add -A
git commit -m "Transform platform to Natural Products E-commerce with Shipping Zones, Coupons, COD/Payment-Pending, Returns & QA"
git push origin main
```

---

## Step 3: Production Database Migration (Pending Owner Approval)
```bash
cd /Users/macbook/Desktop/SALADOVA/backend
DIRECT_URL="$PROD_DIRECT_URL" DATABASE_URL="$PROD_DATABASE_URL" npx prisma migrate status
DIRECT_URL="$PROD_DIRECT_URL" DATABASE_URL="$PROD_DATABASE_URL" npx prisma migrate deploy
npx prisma generate
```
- **Rollback Plan:** Execute the reverse DDL in `backend/prisma/migrations/20261216100000_ecommerce_shipping_coupons_returns/migration.sql` or restore the verified `pg_dump` backup.

---

## Step 4: Production Environment & Deployment (Pending Owner Approval)
1. **Verify `saladova-api` Vercel Production Env:**
   - Ensure `NODE_ENV=production`
   - Ensure `ADMIN_OTP_QA_MODE` is `false` or unset
   - Ensure `CORS_ORIGIN` allows Production `saladova-web` and `saladova-admin` origins
2. **Deploy `saladova-api`** (`backend/`) to Vercel Production.
3. **Deploy `saladova-admin`** (`apps/saladova_admin/build/web` built with `--dart-define=API_BASE_URL=<PROD_API_URL> --dart-define=API_ORIGIN=<PROD_API_ORIGIN> --dart-define=CUSTOMER_WEB_ORIGIN=<PROD_WEB_ORIGIN>`).
4. **Deploy `saladova-web`** (`apps/saladova_customer/build/web` built with `--dart-define=API_BASE_URL=<PROD_API_URL>`).

---

## Step 5: Post-Deployment Owner Setup & Smoke Test
1. Log into `saladova-admin` -> create default `ShippingZone` (e.g., `PAN_INDIA`, `isDefault: true`).
2. Create initial 4–5 Natural Products, pack sizes, prices, and ~1,000-bottle inventory counts.
3. Verify Promotional & Hero Banners render on `saladova-web`.
4. Place a test `COD` and `PAYMENT_PENDING` order, verify stock reservation, AWB tracking update, and cancel/restock flow.
