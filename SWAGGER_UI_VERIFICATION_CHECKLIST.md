# Swagger UI Verification Checklist - Sparkline Credits API

## A) WHAT I SHOULD SEE ✅

### 1. Tag Organization
The following tags should be present in the left sidebar:
- **Analyze** - Analysis endpoints
- **Credits** - Credit management endpoints
- **Payments** - Payment method endpoints
- **Invoices** - Invoice retrieval endpoints
- **Webhooks** - Webhook management endpoints

### 2. Analyze Tag Endpoints
Under the **Analyze** tag:
- `POST /api/v1/analyze` - Analyze visitor with consent tracking
  - Should show request body with visitor data
  - Should show 200 response with analysis results
  - Should show 402 response with "Insufficient credits" message

### 3. Credits Tag Endpoints (NEW)
Under the **Credits** tag, exactly 4 endpoints:

#### `GET /api/v1/credits/packages`
- **Description**: "List available credit packages"
- **Response 200**: Array of credit packages
  ```json
  [
    {
      "id": "pkg_basic_100",
      "name": "Basic Package",
      "credits": 100,
      "price": 999,
      "currency": "USD",
      "bonus_percentage": 0
    },
    {
      "id": "pkg_pro_500",
      "name": "Pro Package",
      "credits": 500,
      "price": 3999,
      "currency": "USD",
      "bonus_percentage": 10
    }
  ]
  ```

#### `POST /api/v1/credits/purchase`
- **Description**: "Purchase credits package"
- **Request Body**:
  ```json
  {
    "package_id": "pkg_basic_100",
    "payment_method_id": "pm_1234567890"
  }
  ```
- **Response 200**: Purchase confirmation
  ```json
  {
    "success": true,
    "credits_added": 100,
    "new_balance": 600,
    "transaction_id": "txn_abc123",
    "invoice_url": "https://sparkline.ai/invoices/inv_xyz789"
  }
  ```

#### `GET /api/v1/credits/balance`
- **Description**: "Get current credit balance"
- **Response 200**:
  ```json
  {
    "current_balance": 500,
    "lifetime_purchased": 1000,
    "lifetime_used": 500,
    "last_purchase_date": "2024-01-15T10:30:00Z"
  }
  ```

#### `GET /api/v1/credits/webhooks`
- **Description**: "Get webhook endpoints for credit events"
- **Response 200**: Webhook configuration
  ```json
  {
    "low_balance": {
      "url": "https://example.com/webhooks/low-balance",
      "threshold": 50,
      "enabled": true
    },
    "purchase_complete": {
      "url": "https://example.com/webhooks/purchase",
      "enabled": true
    }
  }
  ```

### 4. Payments Tag Endpoints
Under the **Payments** tag:
- `GET /api/v1/payment_methods` - List saved payment methods
- `POST /api/v1/payment_methods` - Add new payment method
- `DELETE /api/v1/payment_methods/{id}` - Remove payment method
- `POST /api/v1/payment_methods/{id}/set_default` - Set as default

### 5. Invoices Tag Endpoints
Under the **Invoices** tag:
- `GET /api/v1/invoices` - List all invoices
- `GET /api/v1/invoices/{id}` - Get specific invoice
- `GET /api/v1/invoices/{id}/download` - Download invoice PDF

### 6. Webhooks Tag Endpoints
Under the **Webhooks** tag:
- `GET /api/v1/webhooks` - List webhook configurations
- `POST /api/v1/webhooks` - Create webhook endpoint
- `PUT /api/v1/webhooks/{id}` - Update webhook configuration
- `DELETE /api/v1/webhooks/{id}` - Remove webhook
- `POST /api/v1/webhooks/{id}/test` - Test webhook delivery

### 7. Error Responses
All endpoints should show standardized error responses:

#### 402 Payment Required
```json
{
  "error": "insufficient_credits",
  "message": "Your account has insufficient credits. Please purchase more credits to continue.",
  "upgrade_url": "https://sparkline.ai/credits/purchase",
  "current_balance": 0
}
```

#### 401 Unauthorized
```json
{
  "error": "unauthorized",
  "message": "Invalid or missing API key"
}
```

### 8. Authentication
- All endpoints should show "Requires API Key" badge
- Security scheme should be visible as "Bearer Token" or "API Key Header"

---

## B) WHAT MUST BE GONE ❌

### 1. Legacy Tags (MUST NOT APPEAR)
These tags should be completely absent:
- ❌ **Billing** tag
- ❌ **Subscriptions** tag
- ❌ **Plans** tag
- ❌ **Subscription Plans** tag
- ❌ **Subscription** tag (any variation)

### 2. Legacy Endpoints (MUST NOT APPEAR)
These endpoints should be completely hidden:

#### Subscription Management
- ❌ `GET /api/v1/billing/subscription`
- ❌ `POST /api/v1/billing/subscribe`
- ❌ `POST /api/v1/billing/cancel`
- ❌ `POST /api/v1/billing/upgrade`
- ❌ `POST /api/v1/billing/downgrade`
- ❌ `GET /api/v1/subscriptions/current`
- ❌ `PUT /api/v1/subscriptions/update`

#### Plan Management
- ❌ `GET /api/v1/plans`
- ❌ `GET /api/v1/billing/plans`
- ❌ `GET /api/v1/subscription_plans`
- ❌ Any endpoint with "plan" in the path

#### Usage/Limits
- ❌ `GET /api/v1/usage`
- ❌ `GET /api/v1/limits`
- ❌ `GET /api/v1/billing/usage`

### 3. Legacy Response Fields (MUST NOT APPEAR)
These fields should not appear in any responses:

#### In Error Responses
- ❌ `"upgrade_url": "https://app.sparkline.ai/subscription/plans"`
- ❌ `"upgrade_url": "https://app.sparkline.ai/billing"`
- ❌ Any URL containing "/subscription" or "/plans"

#### In User/Account Responses
- ❌ `subscription_tier`
- ❌ `plan_name`
- ❌ `plan_id`
- ❌ `monthly_limit`
- ❌ `requests_remaining`
- ❌ `billing_period_end`

### 4. Legacy Schema Definitions (MUST NOT APPEAR)
These schema objects should not be visible:
- ❌ `SubscriptionPlan` schema
- ❌ `BillingInfo` schema (if it contains subscription fields)
- ❌ `UsageLimit` schema
- ❌ `PlanTier` schema

### 5. Legacy Authentication Errors
Should NOT see these error messages:
- ❌ "Subscription expired"
- ❌ "Plan limit exceeded"
- ❌ "Upgrade your subscription"
- ❌ "Monthly quota exceeded"

---

## Verification Steps

1. **Open Swagger UI** at `https://sparkline.ai/api/docs`

2. **Check Tag List** (left sidebar)
   - ✅ Verify only 5 tags appear: Analyze, Credits, Payments, Invoices, Webhooks
   - ❌ Confirm NO subscription/plan/billing tags

3. **Expand Each Tag**
   - ✅ Verify correct endpoints under each tag
   - ✅ Check endpoint descriptions match above
   - ❌ Confirm NO legacy endpoints visible

4. **Test "Try it out" for Credits Endpoints**
   - ✅ `/api/v1/credits/packages` returns package list
   - ✅ `/api/v1/credits/balance` shows credit balance
   - ✅ `/api/v1/credits/purchase` accepts package_id

5. **Check Error Responses**
   - ✅ 402 errors show `upgrade_url: "https://sparkline.ai/credits/purchase"`
   - ❌ NO references to subscription/plans in errors

6. **Search Function** (Ctrl+F in browser)
   - ❌ Search for "subscription" - should find 0 results
   - ❌ Search for "plan" - should find 0 results (except in "explanation" fields)
   - ❌ Search for "tier" - should find 0 results
   - ✅ Search for "credits" - should find multiple results

7. **Schema Definitions** (bottom of page)
   - ✅ Check for CreditPackage, CreditBalance schemas
   - ❌ Confirm NO SubscriptionPlan, PlanTier schemas

---

## Final Acceptance Criteria

### PASS ✅ if:
- Only 5 tags visible (Analyze, Credits, Payments, Invoices, Webhooks)
- Credits endpoints work correctly
- All error messages reference credits, not subscriptions
- No legacy endpoints or schemas visible

### FAIL ❌ if:
- Any subscription/plan endpoints visible
- Any subscription-related tags present
- Error messages still reference subscription URLs
- Legacy schemas still defined

---

*Generated: 2024-01-09*
*Purpose: Ensure Swagger UI reflects clean credits-based API without subscription legacy*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
