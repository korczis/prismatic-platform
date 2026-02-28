# Dodo Webhook Integration

## Overview
This document describes the secure webhook processing implementation for Dodo payment provider in the Sparkline platform.

## Endpoint
```
POST /api/v1/billing/webhooks/dodo
```

## Security Features

### 1. HMAC-SHA256 Signature Verification
- All webhooks are verified using HMAC-SHA256 signature
- Signature is expected in `X-Dodo-Signature` header
- Secret key is configured via `DODO_WEBHOOK_SECRET` environment variable
- Uses constant-time comparison to prevent timing attacks

### 2. Idempotency Protection
- Duplicate payments are automatically detected and ignored
- Uses `payment_id` as unique identifier
- Prevents double-crediting of accounts

### 3. Raw Body Capture
- Raw request body is captured before parsing for signature verification
- Implemented via `SparklineWeb.Plugs.CaptureRawBody` plug
- Applied to all webhook endpoints via `:webhook` pipeline

## Supported Events

### payment.succeeded
Credits the appropriate amount to the workspace based on the product purchased:
- **starter**: 6 credits ($10)
- **pro**: 25 credits ($30)

Expected payload:
```json
{
  "event_type": "payment.succeeded",
  "payment_id": "pay_unique_id",
  "product_id": "pdt_0NVgfw3xekACXtEBDfnWf",
  "customer_id": "workspace_uuid",
  "amount_cents": 1000,
  "metadata": {
    "workspace_id": "workspace_uuid",
    "package_id": "starter"
  }
}
```

### payment.failed
Logs the payment failure for audit purposes.

Expected payload:
```json
{
  "event_type": "payment.failed",
  "payment_id": "pay_unique_id",
  "workspace_id": "workspace_uuid",
  "failure_reason": "Card declined"
}
```

### payment.refunded
Processes refunds by crediting back the appropriate amount.

Expected payload:
```json
{
  "event_type": "payment.refunded",
  "payment_id": "refund_id",
  "original_payment_id": "pay_original",
  "workspace_id": "workspace_uuid",
  "amount_cents": 1000,
  "metadata": {
    "reason": "Customer request"
  }
}
```

## Product Mapping

The system maps Dodo product IDs to internal package IDs:

| Package ID | Product ID | Credits | Price |
|------------|------------|---------|-------|
| starter | pdt_0NVgfw3xekACXtEBDfnWf | 6 | $10 |
| pro | pdt_0NW0UkePdYk623AZeRwpZ | 25 | $30 |

Configuration can be customized per environment via:
```elixir
config :sparkline, :dodo,
  products: %{
    test: %{
      "starter" => "pdt_test_starter",
      "pro" => "pdt_test_pro"
    },
    production: %{
      "starter" => "pdt_prod_starter",
      "pro" => "pdt_prod_pro"
    }
  }
```

## Credit Application

Credits are applied using the `LedgerIntegration` module which:
1. Maintains double-entry bookkeeping for accuracy
2. Records all transactions with metadata
3. Supports idempotency keys to prevent duplicates
4. Provides atomic operations with database transactions

## Testing

### Component Test
Run the component test to verify configuration:
```bash
mix run scripts/test_dodo_webhook_simple.exs
```

### Full Test Suite
Run webhook-specific tests:
```bash
mix test test/sparkline_web/controllers/api/v1/billing_controller_webhook_test.exs
```

### Manual Testing with cURL
```bash
# Generate test signature
PAYLOAD='{"event_type":"payment.succeeded","payment_id":"test_123","product_id":"pdt_0NVgfw3xekACXtEBDfnWf","customer_id":"workspace_id"}'
SIGNATURE=$(echo -n "$PAYLOAD" | openssl dgst -sha256 -hmac "$DODO_WEBHOOK_SECRET" | cut -d' ' -f2)

# Send webhook
curl -X POST http://localhost:4000/api/v1/billing/webhooks/dodo \
  -H "Content-Type: application/json" \
  -H "X-Dodo-Signature: $SIGNATURE" \
  -d "$PAYLOAD"
```

## Error Handling

### Invalid Signature
- Returns 401 Unauthorized
- Logs warning with details

### Missing Required Fields
- Returns 422 Unprocessable Entity
- Provides specific error message

### Unknown Product ID
- Returns 422 Unprocessable Entity
- Includes list of valid products

### Already Processed Payment
- Returns 200 OK with status "already_processed"
- Prevents duplicate processing

## Configuration

Required environment variables:
```bash
DODO_WEBHOOK_SECRET=your_webhook_secret_here
DODO_API_KEY=your_api_key_here
DODO_PRODUCT_TEST_STARTER=pdt_test_starter_id
DODO_PRODUCT_TEST_PRO=pdt_test_pro_id
DODO_PRODUCT_PROD_STARTER=pdt_prod_starter_id
DODO_PRODUCT_PROD_PRO=pdt_prod_pro_id
```

## Security Best Practices

1. **Always verify signatures** before processing any webhook data
2. **Use idempotency keys** to prevent duplicate processing
3. **Log all webhook attempts** for audit purposes
4. **Validate workspace ownership** before applying credits
5. **Use atomic database transactions** for credit operations
6. **Implement rate limiting** on webhook endpoints (if needed)
7. **Monitor for unusual patterns** in webhook traffic

## Implementation Files

- **Controller**: `lib/sparkline_web/controllers/api/v1/billing_controller.ex`
- **Product Mapping**: `lib/sparkline/billing/providers/dodo/product_mapping.ex`
- **Ledger Integration**: `lib/sparkline/billing/ledger_integration.ex`
- **Raw Body Capture**: `lib/sparkline_web/plugs/capture_raw_body.ex`
- **Router Configuration**: `lib/sparkline_web/router.ex`
- **Tests**: `test/sparkline_web/controllers/api/v1/billing_controller_webhook_test.exs`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
