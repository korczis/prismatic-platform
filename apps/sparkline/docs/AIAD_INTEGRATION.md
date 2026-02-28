# AIAD Integration Guide for SPARKLINE

## Overview

SPARKLINE provides comprehensive integration contracts for AI-Assisted Development (AIAD) systems. This guide covers the billing, usage tracking, and event schemas for external system integration.

## Event Schemas

All schemas are JSON Schema Draft-07 compliant and available at runtime via the API.

### Analysis Event Schema

Events emitted when visitor analysis is performed:

```json
POST /webhooks/aiad
Content-Type: application/json

{
  "event_id": "550e8400-e29b-41d4-a716-446655440000",
  "timestamp": "2025-12-29T10:00:00Z",
  "workspace_id": "workspace_uuid",
  "event_type": "analysis.completed",
  "analysis_type": "visitor_profile",
  "input": {
    "ip_address": "192.168.1.1",
    "user_agent": "Mozilla/5.0...",
    "session_id": "session_123"
  },
  "result": {
    "confidence_score": 0.95,
    "risk_score": 15,
    "patterns_detected": [
      {
        "pattern_type": "bot_behavior",
        "confidence": 0.85,
        "details": {}
      }
    ]
  },
  "epistemic_metadata": {
    "certainty_level": "high",
    "evidence_chain": [],
    "contradictions": [],
    "replay_compatible": true
  },
  "billing_metadata": {
    "billable": true,
    "unit_cost": 0.10,
    "currency": "USD",
    "subscription_plan": "professional"
  }
}
```

### Billing Event Schema

Events for billing lifecycle:

```json
{
  "event_id": "uuid",
  "timestamp": "2025-12-29T10:00:00Z",
  "workspace_id": "workspace_uuid",
  "event_type": "subscription.created",
  "subscription": {
    "id": "sub_123",
    "plan_id": "professional",
    "status": "active",
    "amount": 99.00,
    "currency": "USD",
    "interval": "month"
  }
}
```

Supported event types:
- `subscription.created`
- `subscription.updated`
- `subscription.canceled`
- `payment.succeeded`
- `payment.failed`
- `invoice.created`
- `invoice.paid`
- `quota.exceeded`
- `usage.recorded`

### Audit Trail Schema

Comprehensive audit events for compliance:

```json
{
  "audit_id": "uuid",
  "timestamp": "2025-12-29T10:00:00Z",
  "actor": {
    "type": "api_key",
    "id": "key_123",
    "ip_address": "192.168.1.1"
  },
  "action": "analysis.create",
  "resource": {
    "type": "analysis",
    "id": "analysis_123"
  },
  "result": {
    "success": true
  },
  "compliance_metadata": {
    "regulations": ["GDPR"],
    "retention_period": "7 years",
    "sensitivity_level": "confidential"
  }
}
```

## Billing API

### Check Subscription

```bash
GET /api/v1/billing/subscription
Authorization: Bearer <token>

Response:
{
  "subscription": {
    "id": "sub_123",
    "plan_id": "professional",
    "status": "active",
    "current_period_end": "2026-01-29T00:00:00Z",
    "amount": 99.00,
    "currency": "USD"
  }
}
```

### Check Quota

```bash
GET /api/v1/billing/quota/analysis
Authorization: Bearer <token>

Response:
{
  "status": "within_quota",
  "details": {
    "used": 450,
    "limit": 1000,
    "remaining": 550
  }
}
```

### Get Usage Summary

```bash
GET /api/v1/billing/usage?start_date=2025-12-01&end_date=2025-12-29
Authorization: Bearer <token>

Response:
{
  "workspace_id": "workspace_uuid",
  "period": {
    "start": "2025-12-01T00:00:00Z",
    "end": "2025-12-29T23:59:59Z"
  },
  "usage": {
    "analysis": {
      "total_quantity": 450,
      "total_cost": 45.00,
      "event_count": 450
    },
    "api_call": {
      "total_quantity": 12500,
      "total_cost": 12.50,
      "event_count": 12500
    }
  }
}
```

### Generate Reconciliation Report

```bash
GET /api/v1/billing/reconciliation?start_date=2025-12-01&end_date=2025-12-29
Authorization: Bearer <token>

Response:
{
  "workspace_id": "workspace_uuid",
  "period": {
    "start": "2025-12-01T00:00:00Z",
    "end": "2025-12-29T23:59:59Z"
  },
  "usage_summary": {...},
  "invoices": [...],
  "payments": [...],
  "audit_trail": [...],
  "revenue": 157.50
}
```

## Webhook Integration

### Webhook Endpoint

```
POST /webhooks/aiad
Content-Type: application/json
X-Webhook-Signature: <hmac_signature>
```

### Schema Validation

All webhook payloads are validated against the appropriate schema before processing. Invalid payloads receive a 400 Bad Request response with validation details.

### Event Subscription

Subscribe to events via PubSub:

```elixir
Phoenix.PubSub.subscribe(Sparkline.PubSub, "aiad:#{workspace_id}")

# Receive events
def handle_info({:aiad_event, event_type, data}, state) do
  # Process event
end
```

## Payment Provider Integration

SPARKLINE uses a provider-agnostic billing architecture. The current implementation uses Dodo as the payment provider.

### Provider Interface

All payment providers implement the `Sparkline.Billing.Provider` behaviour:

- Subscription management (create, update, cancel, pause, resume)
- Payment method management (add, remove, set default)
- Invoice management (create, list, void)
- Payment processing (charge, refund)
- Webhook processing
- Usage reporting

### Dodo Configuration

Configure Dodo in your environment:

```elixir
config :sparkline, :dodo,
  api_key: System.get_env("DODO_API_KEY"),
  webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
  environment: :production  # or :sandbox
```

### Webhook Security

Dodo webhooks are verified using HMAC signatures:

```
POST /webhooks/dodo
X-Dodo-Signature: <hmac_sha256_signature>
```

## Quota Enforcement

### Automatic Enforcement

The `QuotaEnforcer` plug automatically checks and enforces quotas:

```elixir
plug SparklineWeb.Plugs.QuotaEnforcer, event_type: "analysis"
```

### Manual Enforcement

```elixir
# Check quota
case Sparkline.Billing.check_usage_quota(workspace, "analysis") do
  {:ok, :within_quota, details} ->
    # Proceed with action
  {:error, :quota_exceeded, details} ->
    # Handle quota exceeded
end

# Enforce quota (raises exception if exceeded)
Sparkline.Billing.enforce_quota!(workspace, "analysis")
```

## Usage Tracking

### Automatic Tracking

Usage is automatically tracked when quota enforcement passes:

```elixir
# Recorded automatically by QuotaEnforcer plug
metadata = %{
  user_id: user.id,
  api_key_id: api_key.id,
  ip_address: "192.168.1.1",
  request_id: "req_123"
}
```

### Manual Recording

```elixir
Sparkline.Billing.record_usage(workspace, "analysis", %{
  quantity: 1,
  metadata: %{custom: "data"}
})
```

## Compliance & Audit

### Audit Trail

All billing events are logged to the audit trail:

```elixir
Sparkline.Billing.create_audit_log(workspace, "subscription.updated", %{
  old_plan: "starter",
  new_plan: "professional",
  user_id: user.id
})
```

### Data Retention

Audit trails are retained according to regulatory requirements:
- Financial records: 7 years
- GDPR-related: As per data retention policy
- General audit: 3 years

### Export Formats

Export audit data for compliance:

```bash
GET /api/v1/billing/audit/export?format=json&start_date=2025-01-01
```

## Error Handling

### Quota Exceeded

```json
{
  "error": "quota_exceeded",
  "message": "You have exceeded your analysis quota for this billing period",
  "details": {
    "used": 1001,
    "limit": 1000
  },
  "upgrade_url": "/billing/upgrade"
}
```

### Payment Failed

```json
{
  "error": "payment_failed",
  "message": "Payment method declined",
  "details": {
    "failure_reason": "insufficient_funds",
    "retry_at": "2025-12-30T00:00:00Z"
  }
}
```

## Testing

### Test Mode

Enable test mode for development:

```elixir
config :sparkline, :billing_provider, Sparkline.Billing.Providers.Test
```

### Test Webhooks

```bash
curl -X POST http://localhost:4000/webhooks/aiad \
  -H "Content-Type: application/json" \
  -d '{
    "event_type": "analysis.completed",
    "workspace_id": "test_workspace",
    "data": {...}
  }'
```

## Support

For integration support:
- Documentation: `/docs/api`
- Schema validation: `Sparkline.Billing.AIADContracts.validate/2`
- OpenAPI spec: `GET /api/v1/schemas/openapi`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
