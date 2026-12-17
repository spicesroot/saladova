# Real PostgreSQL Integration Testing Plan

> **Purpose:** Validate transactional concurrency, row locking, atomic coupon limits, and rollback behavior against an **isolated local or staging PostgreSQL instance** (never production).

---

## 1. Test Environment Setup

- **Database:** Local Docker PostgreSQL (`postgresql://postgres:postgres@localhost:5432/ecommerce_test`) or dedicated Staging Supabase DB.
- **Setup Commands:**
  ```bash
  cd backend
  DATABASE_URL="postgresql://postgres:postgres@localhost:5432/ecommerce_test" npx prisma migrate deploy
  ```
- **Preconditions:** Clean test seed with:
  - 1 Customer (`cust-test-1`) + 1 Address (`postalCode: '560038'`)
  - 1 `ShippingZone` (`KA_STD`, prefix `['560']`, `shippingFee: 50`, `freeShippingThreshold: 500`) + 1 default zone (`PAN_INDIA`)
  - 1 `Product` linked via active `ProductRecipe` + `ProductRecipeIngredient` to 1 `InventoryItem` (`currentStock: 5`, `reservedStock: 0`, `availableStock: 5`, unit `pcs`)
  - 1 `Coupon` (`LIMITED1`, `PERCENTAGE`, `10%`, `usageLimit: 1`, `usedCount: 0`)

---

## 2. Integration Test Matrix

### Case A: Inventory Row Locking (`SELECT ... FOR UPDATE`) & Concurrent Checkout
- **Scenario:** `InventoryItem` has `availableStock = 5`. Fire 2 concurrent `POST /api/v1/orders` requests (`Promise.all`) each ordering `quantity = 3`.
- **Expected Result:**
  - Exactly **1** request succeeds (`201 Created`), setting `reservedStock = 3`, `availableStock = 2`.
  - The **2nd** request fails with `400 Bad Request` (`Insufficient stock...`).
  - `availableStock` never becomes negative; total `reservedStock` equals `3`.

### Case B: Insufficient Stock & Transaction Rollback
- **Scenario:** Order `quantity = 10` when `availableStock = 5`, with valid coupon `LIMITED1`.
- **Expected Result:**
  - `OrdersService.createOrder` throws `BadRequestException` inside `$transaction`.
  - **Zero** `Order` or `OrderItem` rows are persisted.
  - `coupon.usedCount` remains `0` (rolled back atomically).
  - `inventory_items.reserved_stock` remains unchanged.

### Case C: Concurrent Coupon Usage Limit Enforcement
- **Scenario:** `Coupon` has `usageLimit = 1`, `usedCount = 0`, and `availableStock = 10`. Fire 2 concurrent `createOrder` requests both applying `LIMITED1`.
- **Expected Result:**
  - `tx.coupon.updateMany({ where: { id, isActive: true, usedCount: { lt: usageLimit } }, data: { usedCount: { increment: 1 } } })` succeeds for **1** request (`count === 1`) and returns `count === 0` for the **2nd**.
  - Exactly **1** order is created with `usedCount = 1`; the **2nd** rolls back (`Coupon has reached its maximum usage limit`).
  - `usedCount` never exceeds `usageLimit`.

### Case D: Customer Pre-Dispatch Cancellation & Stock Release
- **Scenario:** Customer cancels an order in `CONFIRMED` + `PENDING_DISPATCH` via `POST /api/v1/orders/:id/cancel`.
- **Expected Result:**
  - `order.status` transitions to `CANCELLED`, `cancellationReason` & `cancelledAt` recorded.
  - `InventoryService.releaseOrderInventory` restores `reservedStock` and `availableStock` atomically and creates a traceable `InventoryMovement` record.
  - Attempting to cancel a `SHIPPED` or `DELIVERED` order is rejected (`400 Bad Request`).

### Case E: Return Request & Admin Restock
- **Scenario:** Customer calls `POST /api/v1/orders/:id/return-request` on a `DELIVERED` order; Admin calls `PATCH /api/v1/admin/orders/:id/return` with `returnStatus = 'RECEIVED_RESTOCKED'` and `restockInventory = true`.
- **Expected Result:**
  - `order.returnStatus` updates to `RECEIVED_RESTOCKED`, `returnResolvedAt` is set.
  - Linked `InventoryItem` stock increments and `InventoryMovement` is recorded.
