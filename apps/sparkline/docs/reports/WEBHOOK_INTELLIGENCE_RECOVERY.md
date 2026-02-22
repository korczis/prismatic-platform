# Webhook Intelligence & Payment Recovery System

## Overview

This document describes the comprehensive webhook processing system with smart lookup strategies and Dodo API payment recovery implemented for the Sparkline billing system.

## Features Implemented

### 1. Enhanced Webhook Signature + Extraction Logging

**Location**: `lib/sparkline_web/controllers/api/v1/billing_controller.ex` (lines 972-977)

After signature verification, the system now logs extracted webhook data:
- `payment_id` - Payment identifier from webhook data
- `checkout_session_id` - Checkout session identifier from webhook data
- `env` - Current environment (test/production)
- `webhook_type` - Event type (e.g., "payment.succeeded")

**Example Log Output**:
```
[info] 📥 Webhook data extracted payment_id=pay_123 checkout_session_id=cs_456 env=test webhook_type=payment.succeeded
```

### 2. Smart PaymentIntent Lookup Strategy Logging

**Location**: `lib/sparkline_web/controllers/api/v1/billing_controller.ex` (lines 992-1002)

The system logs the lookup strategy being used:
- `"lookup_by_payment_id"` - When payment_id is present
- `"lookup_by_checkout_session_id"` - When only session_id is present
- `"lookup_failed_missing_both"` - When neither identifier is present

**Example Log Output**:
```
[info] 🔎 PaymentIntent lookup strategy lookup_method=payment_id
```

### 3. Enhanced PaymentIntent Lookup Result Logging

**Location**:
- `lib/sparkline_web/controllers/api/v1/billing_controller.ex` (lines 1053-1058)
- `lib/sparkline/billing/payment_intent.ex` (lines 106-152)

When PaymentIntent is found:
- Logs `intent.id`
- Logs `intent.status` (before update)
- Logs `lookup_method_used` ("payment_id" or "checkout_session_id")

When PaymentIntent is not found:
- Logs the attempted lookup values
- Triggers recovery mechanism

**Example Log Output**:
```
[info] 📋 PaymentIntent found intent_id=789 status=pending lookup_method_used=payment_id
```

### 4. Dodo API Payment Recovery System

**Location**:
- `lib/sparkline/billing/providers/dodo_client.ex` (lines 286-330) - New `get_payment/1` function
- `lib/sparkline_web/controllers/api/v1/billing_controller.ex` (lines 1258-1320) - Recovery logic

When webhook has payment_id but our intent only has checkout_session_id:
1. Calls Dodo API to fetch payment details: `GET /payments/{payment_id}`
2. Extracts `checkout_session_id` from payment details
3. Retries PaymentIntent lookup with extracted session_id
4. Logs the recovery attempt and result

**Example Log Output**:
```
[info] 🔄 Payment recovery needed payment_id=pay_123 reason=intent_lookup_failed
[info] 🔍 Fetching payment details from Dodo API payment_id=pay_123 environment=test
[info] ✅ Payment recovery success fetched_checkout_session_id=cs_456 payment_id=pay_123
```

### 5. Credit Application Logging

**Location**: `lib/sparkline_web/controllers/api/v1/billing_controller.ex` (lines 1087-1095)

Comprehensive logging for credit operations:
- Logs when credits are successfully added with all relevant details
- Logs when duplicate prevention kicks in (intent already credited)
- Shows intent_id, workspace_id, credits_added, new_balance, new_status

**Example Log Output**:
```
[info] 💰 Credits applied successfully intent_id=789 workspace_id=ws_123 credits_added=2000 new_balance=2500 new_status=credited
[info] ✅ Payment already credited - duplicate prevention active intent_id=789 workspace_id=ws_123
```

## New Functions Added

### DodoClient.get_payment/1

```elixir
@doc """
Retrieve payment details by payment ID from Dodo API.
Used for webhook recovery when payment_id is known but checkout_session_id is needed.
"""
def get_payment(payment_id) when is_binary(payment_id)
```

**Purpose**: Fetches complete payment details from Dodo API to recover missing checkout_session_id.

### attempt_payment_recovery/2 (Private)

```elixir
defp attempt_payment_recovery(payment_id, _checkout_session_id) when is_binary(payment_id)
```

**Purpose**: Attempts to recover PaymentIntent using Dodo API when initial lookup fails.

### process_recovered_intent/3 (Private)

```elixir
defp process_recovered_intent(conn, intent, params)
```

**Purpose**: Processes recovered PaymentIntent with appropriate logging and credit application.

## Logging Format Examples

```
[info] 📥 Webhook data extracted payment_id=pay_123 checkout_session_id=cs_456 env=test webhook_type=payment.succeeded
[info] 🔎 PaymentIntent lookup strategy lookup_method=payment_id
[info] 📋 PaymentIntent found intent_id=789 status=pending lookup_method_used=payment_id
[info] 🔄 Payment recovery needed payment_id=pay_123 reason=intent_lookup_failed
[info] ✅ Payment recovery success fetched_checkout_session_id=cs_456 payment_id=pay_123
[info] 💰 Credits applied successfully intent_id=789 credits_added=2000 new_balance=2500 new_status=credited
```

## Recovery Flow Diagram

```
Webhook Received
    ↓
Extract payment_id & checkout_session_id
    ↓
Log extraction details
    ↓
Attempt PaymentIntent lookup
    ↓
Found? → Process normally
    ↓
Not Found? → Attempt Recovery
    ↓
Call Dodo API with payment_id
    ↓
Get checkout_session_id from response
    ↓
Retry PaymentIntent lookup
    ↓
Found? → Process with recovery logging
    ↓
Still Not Found? → Log failure & return error
```

## Error Handling

The system handles various error scenarios:

1. **Missing Identifiers**: Returns `MISSING_PAYMENT_ID` error code
2. **Intent Not Found**: Attempts recovery via Dodo API
3. **Recovery Failed**: Returns `INTENT_NOT_FOUND` after recovery attempt
4. **Product Mismatch**: Returns `PRODUCT_MISMATCH` error code
5. **Credit Application Failed**: Returns `CREDIT_FAILED` with proper logging

## Benefits

1. **Enhanced Observability**: Comprehensive logging at every step of webhook processing
2. **Automatic Recovery**: Smart recovery mechanism using Dodo API
3. **Idempotency**: Prevents duplicate credit application
4. **Debugging**: Clear log trail for troubleshooting payment issues
5. **Resilience**: Handles edge cases where payment_id and checkout_session_id are out of sync

## Testing Considerations

When testing the webhook processing:

1. **Test with only payment_id**: Verify recovery mechanism triggers
2. **Test with only checkout_session_id**: Verify direct lookup works
3. **Test with both identifiers**: Verify payment_id takes precedence
4. **Test duplicate webhooks**: Verify idempotency protection
5. **Test recovery failures**: Verify proper error handling

## Deployment Notes

No configuration changes required. The system uses existing Dodo API credentials and automatically enables recovery when needed.

**Environment Variables Used**:
- `DODO_API_KEY` - For Dodo API authentication
- `DODO_WEBHOOK_SECRET` - For webhook signature verification

## Monitoring Recommendations

Monitor the following log patterns for operational health:

1. **Recovery Success Rate**: Track `"Payment recovery success"` vs `"Recovery failed"`
2. **Duplicate Prevention**: Monitor `"Payment already credited"` frequency
3. **Lookup Methods**: Analyze distribution of `lookup_by_payment_id` vs `lookup_by_checkout_session_id`
4. **Error Rates**: Track `INTENT_NOT_FOUND`, `PRODUCT_MISMATCH`, `CREDIT_FAILED`

## Related Files

- `lib/sparkline_web/controllers/api/v1/billing_controller.ex` - Main webhook handler
- `lib/sparkline/billing/providers/dodo_client.ex` - Dodo API client with recovery
- `lib/sparkline/billing/payment_intent.ex` - PaymentIntent lookup with logging
- `lib/sparkline/billing/ledger_integration.ex` - Credit application logic

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
