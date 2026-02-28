# Dodo Webhook Payload Validation Fix

## Issue
HTTP 422 error: "missing required fields: event_type, payment_id" when processing real Dodo webhooks.

## Root Cause
The webhook validation logic was expecting fields in a flat structure (`event_type`, `payment_id`), but real Dodo webhooks use:
- `type` instead of `event_type`
- `payment_id` nested inside `data` object

## Solution

### 1. Updated Payload Validation
Modified `validate_webhook_payload/1` to handle real Dodo structure:
- Checks for `type` OR `event_type` (backward compatibility)
- Looks for `payment_id` in `data.payment_id` OR root level

### 2. Field Mapping in Processing
Added field normalization in `process_verified_webhook/1`:
- Maps `type` → `event_type`
- Extracts nested fields from `data` object
- Creates normalized params for handler functions

### 3. Handler Functions Updated
All payment handlers now extract from both locations:
- `handle_payment_success/2`
- `handle_payment_failure/2`
- `handle_payment_refund/2`

## Real Dodo Webhook Structure
```json
{
  "type": "payment.succeeded",
  "data": {
    "payment_id": "pay_123",
    "product_id": "prod_starter",
    "customer_id": "ws_456",
    "amount_cents": 1000,
    "metadata": {
      "workspace_id": "ws_789",
      "package_id": "starter"
    }
  },
  "webhook_id": "msg_123",
  "timestamp": 1736607600
}
```

## Backward Compatibility
The solution maintains backward compatibility with flat structure for testing:
```json
{
  "event_type": "payment.succeeded",
  "payment_id": "pay_123",
  "product_id": "prod_starter",
  "workspace_id": "ws_789"
}
```

## Files Modified
- `lib/sparkline_web/controllers/api/v1/billing_controller.ex`
  - `validate_webhook_payload/1` - Fixed field validation
  - `process_verified_webhook/2` - Added field mapping
  - `handle_payment_*` functions - Updated to extract nested data

## Testing
Created comprehensive tests in:
- `test/sparkline_web/dodo_webhook_payload_test.exs` - Unit tests for validation logic
- `test/sparkline_web/controllers/api/v1/dodo_webhook_test.exs` - Integration tests

All tests pass ✅

## Important Notes
- **Signature verification is working correctly** - DO NOT modify
- The fix handles both nested (real Dodo) and flat (legacy/test) structures
- All payment types (success, failure, refund) properly extract nested data

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
