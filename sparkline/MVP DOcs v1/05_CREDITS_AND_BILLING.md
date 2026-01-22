# Sparkline Credits and Billing System

## Overview

Sparkline uses a credit-based billing system with Dodo as the payment provider. Users purchase credits which are consumed when performing vision analyses.

## Credit System

### Credit Packages

**Location**: `lib/sparkline_web/controllers/api/v1/credits_controller.ex`

Available packages:
- **Starter**: 100 credits - $10
- **Growth**: 500 credits - $45 (10% discount)
- **Professional**: 1000 credits - $80 (20% discount)
- **Enterprise**: 5000 credits - $350 (30% discount)

### Credit Consumption

**Location**: `lib/sparkline/billing/credit_ledger.ex`

Each analysis consumes credits based on:
- Base cost: 1 credit per analysis
- OCR processing: +1 credit
- High-resolution images: +2 credits
- Complex structured extraction: +3 credits

### Credit Ledger

**Location**: `lib/sparkline/billing/schemas/credit_transaction.ex`

Transaction types:
- `purchase` - Credits bought
- `grant` - Free credits given
- `consumption` - Credits used
- `refund` - Credits returned
- `expiration` - Credits expired

### Welcome Credits

**Location**: `lib/sparkline/billing/welcome_credits.ex`

New users receive 10 free credits on registration:

```elixir
def grant_welcome_credits(user_id, workspace_id) do
  CreditLedger.add_transaction(%{
    workspace_id: workspace_id,
    user_id: user_id,
    type: "grant",
    amount: 10,
    description: "Welcome credits",
    metadata: %{source: "registration"}
  })
end
```

## Billing Provider Integration

### Dodo Configuration

**Location**: `config/billing_providers.exs`

```elixir
config :sparkline, :billing,
  provider: :dodo,
  dodo_api_key: System.get_env("DODO_API_KEY"),
  dodo_webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  dodo_api_url: "https://api.dodo.ac",
  webhook_endpoint: "/webhooks/dodo"
```

### Payment Flow

1. **User initiates purchase** via `/api/v1/credits/purchase`
2. **Create Dodo checkout session**
3. **User completes payment** on Dodo
4. **Webhook received** at `/webhooks/dodo`
5. **Credits added** to user's balance
6. **Confirmation sent** to user

## API Endpoints

### Credit Endpoints

**Location**: Router lines 349-354

#### GET /api/v1/credits/packages
**Auth**: JWT + Workspace
Get available credit packages.

```bash
curl https://api.sparkline.com/api/v1/credits/packages \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

Response:
```json
{
  "packages": [
    {
      "id": "starter",
      "name": "Starter",
      "credits": 100,
      "price": 1000,  // in cents
      "currency": "USD",
      "discount": 0
    },
    {
      "id": "growth",
      "name": "Growth",
      "credits": 500,
      "price": 4500,
      "currency": "USD",
      "discount": 10
    }
  ]
}
```

#### GET /api/v1/credits/balance
**Auth**: JWT + Workspace
Get current credit balance.

```bash
curl https://api.sparkline.com/api/v1/credits/balance \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

Response:
```json
{
  "balance": 250,
  "pending": 0,
  "expires_at": "2024-12-31T23:59:59Z"
}
```

#### POST /api/v1/credits/purchase
**Auth**: JWT + Workspace
Purchase credits.

```bash
curl -X POST https://api.sparkline.com/api/v1/credits/purchase \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "package_id": "growth",
    "payment_method_id": "pm_123"
  }'
```

Response:
```json
{
  "checkout_url": "https://checkout.dodo.ac/session/cs_123",
  "session_id": "cs_123",
  "expires_at": "2024-01-21T11:00:00Z"
}
```

### Billing Endpoints

**Location**: Router lines 356-379

#### GET /api/v1/billing/subscription
**Auth**: JWT + Workspace
Get subscription details.

```bash
curl https://api.sparkline.com/api/v1/billing/subscription \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

#### POST /api/v1/billing/checkout
**Auth**: JWT + Workspace
Create checkout session.

```bash
curl -X POST https://api.sparkline.com/api/v1/billing/checkout \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "plan": "professional",
    "return_url": "https://app.sparkline.com/billing/success",
    "cancel_url": "https://app.sparkline.com/billing/cancel"
  }'
```

#### GET /api/v1/billing/usage
**Auth**: JWT + Workspace
Get usage statistics.

```bash
curl https://api.sparkline.com/api/v1/billing/usage \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

Response:
```json
{
  "period_start": "2024-01-01T00:00:00Z",
  "period_end": "2024-01-31T23:59:59Z",
  "credits_used": 150,
  "analyses_count": 145,
  "daily_breakdown": [
    {
      "date": "2024-01-21",
      "credits": 12,
      "analyses": 10
    }
  ]
}
```

#### GET /api/v1/billing/invoices
**Auth**: JWT + Workspace
Get invoice history.

```bash
curl https://api.sparkline.com/api/v1/billing/invoices \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

#### GET /api/v1/billing/quota/:event_type
**Auth**: JWT + Workspace
Check quota for specific event type.

```bash
curl https://api.sparkline.com/api/v1/billing/quota/analysis \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

Response:
```json
{
  "event_type": "analysis",
  "remaining": 250,
  "limit": 1000,
  "resets_at": "2024-02-01T00:00:00Z"
}
```

## Webhook Handling

### Dodo Webhooks

**Location**: `lib/sparkline_web/controllers/webhook_controller.ex`
**Route**: Line 174 in router.ex

Webhook endpoint: `POST /webhooks/dodo`

Supported events:
- `payment.succeeded` - Payment completed
- `payment.failed` - Payment failed
- `subscription.created` - Subscription started
- `subscription.updated` - Subscription changed
- `subscription.cancelled` - Subscription ended
- `refund.created` - Refund issued

### Webhook Security

**Location**: `lib/sparkline_web/plugs/capture_raw_body.ex`

Signature verification:
```elixir
def verify_dodo_signature(payload, signature, secret) do
  expected = :crypto.mac(:hmac, :sha256, secret, payload)
    |> Base.encode16(case: :lower)

  Plug.Crypto.secure_compare(signature, "sha256=" <> expected)
end
```

### Credit Webhook

**Location**: Router line 193
**Endpoint**: `POST /api/v1/credits/webhooks/credits`

Internal webhook for credit system events.

## Payment Methods

### Managing Payment Methods

**Location**: Router lines 371-375

#### GET /api/v1/billing/payment_methods
List saved payment methods.

#### POST /api/v1/billing/payment_methods
Add new payment method.

```bash
curl -X POST https://api.sparkline.com/api/v1/billing/payment_methods \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "card",
    "card": {
      "number": "4242424242424242",
      "exp_month": 12,
      "exp_year": 2025,
      "cvc": "123"
    }
  }'
```

#### DELETE /api/v1/billing/payment_methods/:id
Remove payment method.

#### PUT /api/v1/billing/payment_methods/:id/default
Set default payment method.

## Development/Testing

### Test Credit Granting

**Location**: `lib/sparkline_web/controllers/api/v1/dev/credits_controller.ex`
**Routes**: Lines 469-473 in router.ex

In development/staging only:

```bash
curl -X POST https://api-staging.sparkline.com/api/v1/dev/credits/grant \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "amount": 100,
    "reason": "Testing"
  }'
```

### Test Cards

**Location**: Lines 458-463 in router.ex

```bash
# Get test card numbers
curl https://api-staging.sparkline.com/api/v1/dev/billing/test_cards

# Simulate payment
curl -X POST https://api-staging.sparkline.com/api/v1/dev/billing/simulate_payment \
  -H "Content-Type: application/json" \
  -d '{
    "amount": 1000,
    "card": "4242424242424242"
  }'
```

## Billing Reconciliation

### Reconciliation Report

**Location**: Router line 365

```bash
curl https://api.sparkline.com/api/v1/billing/reconciliation \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

Returns detailed reconciliation data:
- Credit purchases vs deliveries
- Failed transactions
- Pending settlements
- Refunds and disputes

## Credit Expiration

Credits expire after 365 days if unused. Expiration is handled by a daily job:

**Location**: `lib/sparkline/billing/credit_expiration_job.ex`

```elixir
def expire_old_credits do
  cutoff_date = DateTime.utc_now()
    |> DateTime.add(-365, :day)

  CreditTransaction
  |> where([t], t.type == "purchase" or t.type == "grant")
  |> where([t], t.inserted_at < ^cutoff_date)
  |> where([t], t.expired == false)
  |> Repo.update_all(set: [expired: true])
end
```

## Ledger Integration

**Location**: `lib/sparkline/billing/ledger_integration.ex`

The credit system maintains a double-entry ledger:

```elixir
def record_purchase(workspace_id, amount, credits) do
  Multi.new()
  |> Multi.insert(:debit, %LedgerEntry{
    account: "revenue",
    type: "debit",
    amount: amount,
    workspace_id: workspace_id
  })
  |> Multi.insert(:credit, %LedgerEntry{
    account: "credits_liability",
    type: "credit",
    amount: credits,
    workspace_id: workspace_id
  })
  |> Repo.transaction()
end
```

## Environment Configuration

```bash
# Dodo Configuration
DODO_API_KEY=dodo_live_xxx
DODO_WEBHOOK_SECRET=whsec_xxx
DODO_API_URL=https://api.dodo.ac

# Credit System
WELCOME_CREDITS=10
CREDIT_EXPIRATION_DAYS=365
MIN_CREDIT_PURCHASE=10
MAX_CREDIT_PURCHASE=10000

# Pricing (in cents)
CREDIT_PRICE_BASE=10  # $0.10 per credit
CREDIT_BULK_DISCOUNT_500=10  # 10% off
CREDIT_BULK_DISCOUNT_1000=20  # 20% off
CREDIT_BULK_DISCOUNT_5000=30  # 30% off

# Webhook Security
WEBHOOK_TOLERANCE_SECONDS=300
WEBHOOK_REPLAY_PROTECTION=true
```

## Error Handling

### Insufficient Credits

```json
{
  "error": {
    "code": "insufficient_credits",
    "message": "Not enough credits for this operation",
    "details": {
      "required": 5,
      "available": 3
    }
  }
}
```

### Payment Failed

```json
{
  "error": {
    "code": "payment_failed",
    "message": "Payment could not be processed",
    "details": {
      "reason": "card_declined",
      "decline_code": "insufficient_funds"
    }
  }
}
```

### Webhook Signature Invalid

```json
{
  "error": {
    "code": "invalid_signature",
    "message": "Webhook signature verification failed"
  }
}
```

## Monitoring and Alerts

### Key Metrics

- Credit purchase rate
- Credit consumption rate
- Average credits per analysis
- Payment success rate
- Webhook processing time
- Credit expiration rate

### Alerts

- Credit balance < 10% of average daily usage
- Payment failure rate > 5%
- Webhook processing failures
- Large credit purchases (potential fraud)
- Unusual consumption patterns