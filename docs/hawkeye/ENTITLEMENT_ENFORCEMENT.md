# Hawkeye Entitlement Enforcement System

## Overview

The Hawkeye platform implements **runtime entitlement enforcement** for all enrichment API calls. This system ensures that only users with active subscriptions and within their usage limits can access premium enrichment services.

## Key Features

- **Pre-call Authorization**: Every enrichment request is checked BEFORE processing
- **Hard Limits**: No grace periods or soft limits - binary allow/deny decisions
- **Clear Error Messages**: Proper HTTP status codes (402/403) with actionable messages
- **Zero Enrichment Without Entitlement**: Strict enforcement with no exceptions

## Architecture

### Components

1. **EntitlementEnforcer** (`apps/prismatic/lib/hawkeye/billing/entitlement_enforcer.ex`)
   - Core enforcement logic
   - Subscription status verification
   - Usage limit checking
   - Error response generation

2. **EntitlementCheck Plug** (`apps/prismatic_web/lib/prismatic_web/plugs/entitlement_check.ex`)
   - HTTP layer enforcement
   - Automatic workspace detection
   - Request blocking for unauthorized users

3. **EnrichmentController** (`apps/prismatic_web/lib/prismatic_web/controllers/api/enrichment_controller.ex`)
   - API endpoints for enrichment
   - Usage reporting endpoints
   - Entitlement status checking

4. **IpinfoClient** (Updated)
   - Integrated entitlement checking
   - Usage tracking for billing
   - Workspace-aware enrichment

## HTTP Status Codes

| Status | Reason | Description |
|--------|--------|-------------|
| **200** | Success | Enrichment allowed and processed |
| **402** | Payment Required | No subscription or expired subscription |
| **403** | Forbidden | Usage limit exceeded or suspended account |
| **503** | Service Unavailable | Unable to verify entitlements (fail closed) |

## Denial Reasons

### 402 Payment Required
- `:no_subscription` - No active subscription found
- `:subscription_expired` - Subscription has expired
- `:subscription_cancelled` - Subscription was cancelled

### 403 Forbidden
- `:limit_exceeded` - Monthly usage limit reached
- `:subscription_suspended` - Account suspended (payment issues)

### 503 Service Unavailable
- `:subscription_check_failed` - Cannot verify subscription status
- `:usage_check_failed` - Cannot verify usage limits

## API Endpoints

### Enrichment Endpoints

#### POST /api/enrichment/ip
Enrich an IP address with geolocation and organization data.

**Request:**
```json
{
  "ip_address": "8.8.8.8",
  "workspace_id": "workspace_123"
}
```

**Success Response (200):**
```json
{
  "data": {
    "ip": "8.8.8.8",
    "city": "Mountain View",
    "region": "California",
    "country": "US",
    "org": "AS15169 Google LLC"
  },
  "metadata": {
    "enrichment_type": "ip_info",
    "timestamp": "2025-12-28T10:00:00Z"
  }
}
```

**Payment Required Response (402):**
```json
{
  "error": "payment_required",
  "message": "Active subscription required for enrichment services",
  "details": {
    "reason": "subscription_expired",
    "workspace_id": "workspace_123",
    "subscribe_url": "https://app.hawkeye.io/billing/subscribe",
    "plans_url": "https://app.hawkeye.io/pricing"
  }
}
```

**Forbidden Response (403):**
```json
{
  "error": "forbidden",
  "message": "Monthly usage limit exceeded - please upgrade your plan",
  "details": {
    "reason": "limit_exceeded",
    "workspace_id": "workspace_123",
    "upgrade_url": "https://app.hawkeye.io/billing/upgrade",
    "support_email": "support@hawkeye.io"
  }
}
```

### Usage Endpoints

#### GET /api/enrichment/usage
Get usage statistics for a workspace.

**Request:**
```
GET /api/enrichment/usage?workspace_id=workspace_123
```

**Response:**
```json
{
  "data": {
    "workspace_id": "workspace_123",
    "period": "2025-12",
    "usage": {
      "ip_info": {
        "used": 1250,
        "limit": 2000,
        "remaining": 750
      }
    },
    "subscription": {
      "tier": "pro",
      "status": "active"
    }
  }
}
```

#### GET /api/enrichment/entitlements
Check entitlement status for a specific enrichment type.

**Request:**
```
GET /api/enrichment/entitlements?workspace_id=workspace_123&enrichment_type=ip_info
```

**Allowed Response:**
```json
{
  "data": {
    "status": "allowed",
    "workspace_id": "workspace_123",
    "enrichment_type": "ip_info",
    "usage": {
      "used": 1250,
      "limit": 20000,
      "remaining": 18750
    }
  }
}
```

**Denied Response:**
```json
{
  "data": {
    "status": "denied",
    "reason": "limit_exceeded",
    "workspace_id": "workspace_123",
    "enrichment_type": "ip_info",
    "usage": {
      "used": 2100,
      "limit": 2000,
      "exceeded_by": 100
    },
    "upgrade_url": "https://app.hawkeye.io/billing/upgrade"
  }
}
```

## Implementation Flow

### Request Flow

1. **Request Received**: API endpoint receives enrichment request
2. **Plug Check**: `EntitlementCheck` plug extracts workspace_id
3. **Subscription Check**: Verify subscription status via Dodo
4. **Usage Check**: Verify usage limits via UsageTracker
5. **Decision**: Binary allow/deny decision
6. **Response**: Either process enrichment or return error

### Enforcement Points

```mermaid
graph TD
    A[API Request] --> B[EntitlementCheck Plug]
    B --> C{Workspace ID?}
    C -->|No| D[Deny - 402]
    C -->|Yes| E[Check Subscription]
    E --> F{Active?}
    F -->|No| D
    F -->|Yes| G[Check Usage]
    G --> H{Within Limits?}
    H -->|No| I[Deny - 403]
    H -->|Yes| J[Allow Enrichment]
    J --> K[Track Usage]
    K --> L[Return Data]
```

## Configuration

### Environment Variables

```bash
# Dodo Payments Configuration
DODO_PAYMENTS_API_KEY="dodo_live_..."
DODO_PAYMENTS_ENVIRONMENT="live_mode"  # or "test_mode"

# Hawkeye Configuration
HAWKEYE_APP_BASE_URL="https://app.hawkeye.io"
HAWKEYE_ALLOW_FREE_ENRICHMENT="false"  # Set to true for development
```

### Application Configuration

```elixir
# config/config.exs
config :hawkeye,
  dodo_payments_api_key: System.get_env("DODO_PAYMENTS_API_KEY"),
  dodo_payments_environment: System.get_env("DODO_PAYMENTS_ENVIRONMENT", "test_mode"),
  app_base_url: System.get_env("HAWKEYE_APP_BASE_URL", "https://app.hawkeye.io"),
  allow_free_enrichment: false  # Strict enforcement in production
```

## Testing Scenarios

### Test Cases

1. **Active Subscription Within Limits**: Should allow enrichment
2. **No Subscription**: Should return 402 Payment Required
3. **Expired Subscription**: Should return 402 Payment Required
4. **Exceeded Limits**: Should return 403 Forbidden
5. **Suspended Account**: Should return 403 Forbidden
6. **Service Failure**: Should return 503 and deny (fail closed)

### Manual Testing

```bash
# Test with valid subscription
curl -X POST https://app.hawkeye.io/api/enrichment/ip \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{"ip_address": "8.8.8.8", "workspace_id": "workspace_123"}'

# Test entitlement check
curl -G https://app.hawkeye.io/api/enrichment/entitlements \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d workspace_id=workspace_123 \
  -d enrichment_type=ip_info

# Check usage
curl -G https://app.hawkeye.io/api/enrichment/usage \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d workspace_id=workspace_123
```

## Integration with Billing

### Dodo Payments Integration

The system integrates with Dodo Payments for:
- Real-time subscription status verification
- Usage reporting for metered billing
- Subscription tier determination

### Usage Tracking

Every successful enrichment:
1. Tracks usage via `EnrichmentUsage.track_usage/3`
2. Reports to Dodo for billing
3. Updates monthly usage counters
4. Triggers limit events when approaching/exceeding

## Security Considerations

### Fail Closed

The system follows a **fail-closed** security model:
- If subscription check fails → Deny
- If usage check fails → Deny
- If any error occurs → Deny
- No exceptions or overrides

### Workspace Detection

Multiple methods to detect workspace:
1. Authenticated user's workspace
2. Request parameters
3. HTTP headers (API key auth)

### Rate Limiting

Additional rate limiting applied:
- Per-workspace limits
- Per-IP limits
- Global API limits

## Monitoring and Alerting

### Key Metrics

- **Entitlement Check Rate**: Number of checks per minute
- **Denial Rate**: Percentage of denied requests
- **Denial Reasons**: Breakdown by reason
- **Response Times**: Entitlement check latency

### Logging

All entitlement decisions are logged:
- Debug logs for successful checks
- Warning logs for denials
- Error logs for system failures

### Alerts

Configure alerts for:
- High denial rates (>10%)
- Subscription check failures
- Usage tracking failures
- Service unavailability

## Migration Guide

### For Existing Integrations

1. **Add workspace_id**: Include workspace_id in all enrichment requests
2. **Handle 402/403**: Update error handling for payment/limit errors
3. **Monitor usage**: Use `/api/enrichment/usage` endpoint
4. **Check entitlements**: Pre-check with `/api/enrichment/entitlements`

### Error Handling

```javascript
// Example JavaScript error handling
try {
  const response = await fetch('/api/enrichment/ip', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${apiKey}`
    },
    body: JSON.stringify({
      ip_address: '8.8.8.8',
      workspace_id: workspaceId
    })
  });

  if (response.status === 402) {
    // Payment required - redirect to billing
    window.location.href = '/billing/subscribe';
  } else if (response.status === 403) {
    // Limit exceeded - show upgrade prompt
    showUpgradePrompt();
  } else if (response.ok) {
    // Success - process data
    const data = await response.json();
    processEnrichmentData(data);
  }
} catch (error) {
  console.error('Enrichment failed:', error);
}
```

## Support

For questions or issues with entitlement enforcement:
- Email: support@hawkeye.io
- Billing issues: billing@hawkeye.io
- Documentation: https://docs.hawkeye.io/entitlements

---

**Last Updated**: December 28, 2025
**Version**: 1.0.0
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
