# Ingestion API v1.0 Documentation

## Overview

The Ingestion API provides production-grade endpoints for collecting visitor intelligence events with enterprise authentication and comprehensive rate limiting. This API is designed for high-throughput server-to-server integration and SDK/client implementations.

**Base URL**: `/api/v1/ingestion`

**Issue**: #137 (M1.4 - Phoenix ingestion endpoint with authentication)

## Authentication

The Ingestion API supports two authentication methods:

### HMAC-SHA256 (Recommended for Server-to-Server)

Required headers:
- `X-Signature-256`: HMAC-SHA256 signature with `sha256=` prefix
- `X-Timestamp`: Unix timestamp in milliseconds

The signature is computed as:
```
signature = HMAC-SHA256(site_secret, timestamp + "." + JSON(body))
```

**Example (JavaScript/Node.js)**:
```javascript
const crypto = require('crypto');

function generateSignature(secret, body) {
  const timestamp = Date.now();
  const payload = `${timestamp}.${JSON.stringify(body)}`;
  const signature = crypto
    .createHmac('sha256', secret)
    .update(payload)
    .digest('hex');

  return {
    'X-Signature-256': `sha256=${signature}`,
    'X-Timestamp': timestamp.toString()
  };
}
```

**Example (Python)**:
```python
import hmac
import hashlib
import json
import time

def generate_signature(secret: str, body: dict) -> dict:
    timestamp = str(int(time.time() * 1000))
    payload = f"{timestamp}.{json.dumps(body)}"
    signature = hmac.new(
        secret.encode(),
        payload.encode(),
        hashlib.sha256
    ).hexdigest()

    return {
        'X-Signature-256': f'sha256={signature}',
        'X-Timestamp': timestamp
    }
```

**Example (Elixir)**:
```elixir
def generate_signature(secret, body) do
  timestamp = System.system_time(:millisecond) |> Integer.to_string()
  payload = "#{timestamp}.#{Jason.encode!(body)}"
  signature = :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)

  %{
    "X-Signature-256" => "sha256=#{signature}",
    "X-Timestamp" => timestamp
  }
end
```

### Bearer Token (For SDK/Client Integration)

Required header:
- `Authorization`: Bearer <api_key>

**Example**:
```bash
curl -X POST https://api.example.com/api/v1/ingestion/events \
  -H "Authorization: Bearer your_api_key_here" \
  -H "Content-Type: application/json" \
  -d '{"site_id": "site_abc", "type": "pageview", "url": "/pricing", "timestamp": "2024-01-15T10:30:00Z"}'
```

## Rate Limiting

| Limit Type | Rate | Window |
|------------|------|--------|
| Per Site | 10,000 events | 1 minute |
| Per IP | 100 events | 1 minute |
| Per API Key | Configurable (default 1000) | 1 minute |
| Batch Size | 1,000 events | per request |

Rate limit headers in response:
- `X-Rate-Limit-Limit`: Maximum requests allowed
- `X-Rate-Limit-Remaining`: Remaining requests
- `X-Rate-Limit-Reset`: Unix timestamp when limit resets
- `Retry-After`: Seconds to wait before retrying (on 429)

## Endpoints

### POST /api/v1/ingestion/events

Ingest a single visitor event.

**Request Body**:
```json
{
  "site_id": "site_abc123",
  "type": "pageview",
  "url": "https://example.com/pricing",
  "timestamp": "2024-01-15T10:30:00Z",
  "visitor_id": "visitor_xyz",
  "session_id": "session_123",
  "user_agent": "Mozilla/5.0...",
  "referrer": "https://google.com",
  "ip_address": "203.0.113.42",
  "utm_source": "google",
  "utm_medium": "cpc",
  "utm_campaign": "winter_sale",
  "custom_data": {
    "pricing_tier_viewed": "enterprise",
    "scroll_depth": 75
  }
}
```

**Required Fields**:
- `site_id`: Your site identifier
- `type`: Event type (`pageview`, `click`, `form_submit`, `custom`)
- `url`: Page URL
- `timestamp`: ISO8601 string or Unix timestamp (milliseconds)

**Optional Fields**:
- `visitor_id`: Unique visitor identifier
- `session_id`: Session identifier
- `user_agent`: Browser user agent
- `referrer`: Referrer URL
- `ip_address`: Client IP address
- `utm_source`, `utm_medium`, `utm_campaign`, `utm_term`, `utm_content`: UTM parameters
- `custom_data`: Custom key-value pairs

**Response (202 Accepted)**:
```json
{
  "status": "accepted",
  "event_id": "evt_abc123xyz",
  "meta": {
    "api_version": "1.0.0",
    "queued_at": "2024-01-15T10:30:00.123Z"
  }
}
```

### POST /api/v1/ingestion/batch

Ingest multiple events in a single request (up to 1000 events).

**Request Body**:
```json
{
  "site_id": "site_abc123",
  "events": [
    {
      "type": "pageview",
      "url": "/pricing",
      "timestamp": "2024-01-15T10:30:00Z"
    },
    {
      "type": "pageview",
      "url": "/features",
      "timestamp": "2024-01-15T10:31:00Z"
    },
    {
      "type": "click",
      "url": "/pricing",
      "timestamp": "2024-01-15T10:32:00Z",
      "custom_data": {
        "element": "cta_button",
        "label": "Start Free Trial"
      }
    }
  ]
}
```

**Response (202 Accepted)**:
```json
{
  "status": "accepted",
  "accepted": 3,
  "denied": 0,
  "total": 3,
  "meta": {
    "api_version": "1.0.0",
    "queued_at": "2024-01-15T10:30:00.123Z"
  }
}
```

### GET /api/v1/ingestion/health

Health check endpoint (no authentication required).

**Response (200 OK)**:
```json
{
  "status": "healthy",
  "api_version": "1.0.0",
  "components": {
    "pipeline": "running",
    "cache": "healthy",
    "rate_limiter": "operational"
  },
  "timestamp": "2024-01-15T10:30:00.000Z"
}
```

## Response Codes

| Code | Description |
|------|-------------|
| 202 | Accepted - Events queued for processing |
| 400 | Bad Request - Invalid event format |
| 401 | Unauthorized - Missing or invalid authentication |
| 413 | Payload Too Large - Batch exceeds 1000 events |
| 429 | Too Many Requests - Rate limit exceeded |
| 451 | Unavailable For Legal Reasons - Consent required |
| 503 | Service Unavailable - Pipeline not running |

## Error Response Format

All error responses follow a consistent format:

```json
{
  "error": "Human-readable error message",
  "code": "ERROR_CODE",
  "details": "Additional context (optional)"
}
```

### Error Codes

| Code | Description |
|------|-------------|
| `AUTH_REQUIRED` | Authentication headers missing |
| `AUTH_INVALID_SIGNATURE` | HMAC signature verification failed |
| `AUTH_UNKNOWN_SITE` | Site ID not recognized |
| `AUTH_MISSING_TIMESTAMP` | X-Timestamp header missing |
| `AUTH_EXPIRED_TIMESTAMP` | Timestamp outside 5-minute window |
| `AUTH_INVALID_API_KEY` | Bearer token not valid |
| `INVALID_EVENT` | Event missing required fields |
| `INVALID_BATCH` | Batch format invalid |
| `BATCH_TOO_LARGE` | Batch exceeds 1000 events |
| `RATE_LIMITED` | Rate limit exceeded |
| `CONSENT_REQUIRED` | User consent required for processing |

## Event Types

### pageview

Track page visits.

```json
{
  "type": "pageview",
  "url": "https://example.com/pricing",
  "timestamp": "2024-01-15T10:30:00Z"
}
```

### click

Track element clicks.

```json
{
  "type": "click",
  "url": "https://example.com/pricing",
  "timestamp": "2024-01-15T10:30:00Z",
  "custom_data": {
    "element": "button",
    "element_id": "cta-demo",
    "element_text": "Request Demo"
  }
}
```

### form_submit

Track form submissions.

```json
{
  "type": "form_submit",
  "url": "https://example.com/contact",
  "timestamp": "2024-01-15T10:30:00Z",
  "custom_data": {
    "form_id": "contact-form",
    "fields_completed": 5,
    "submission_success": true
  }
}
```

### custom

Track custom events.

```json
{
  "type": "custom",
  "url": "https://example.com/pricing",
  "timestamp": "2024-01-15T10:30:00Z",
  "custom_data": {
    "event_name": "pricing_comparison",
    "plans_compared": ["pro", "enterprise"],
    "time_spent_seconds": 120
  }
}
```

## Telemetry Events

The Ingestion API emits the following telemetry events:

| Event | Description |
|-------|-------------|
| `[:prismatic, :ingestion, :event_received]` | Single event ingested |
| `[:prismatic, :ingestion, :batch_received]` | Batch ingested |
| `[:prismatic, :ingestion, :auth_success]` | Authentication successful |
| `[:prismatic, :ingestion, :auth_failure]` | Authentication failed |
| `[:prismatic, :ingestion, :rate_limited]` | Rate limit exceeded |

## SDK Integration Examples

### JavaScript (Browser)

```javascript
class VisitorTracker {
  constructor(siteId, apiKey) {
    this.siteId = siteId;
    this.apiKey = apiKey;
    this.endpoint = '/api/v1/ingestion/events';
    this.buffer = [];
    this.flushInterval = 5000;

    setInterval(() => this.flush(), this.flushInterval);
  }

  track(type, data = {}) {
    this.buffer.push({
      type,
      url: window.location.href,
      timestamp: new Date().toISOString(),
      visitor_id: this.getVisitorId(),
      session_id: this.getSessionId(),
      user_agent: navigator.userAgent,
      referrer: document.referrer,
      ...data
    });

    if (this.buffer.length >= 10) {
      this.flush();
    }
  }

  async flush() {
    if (this.buffer.length === 0) return;

    const events = [...this.buffer];
    this.buffer = [];

    await fetch('/api/v1/ingestion/batch', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${this.apiKey}`
      },
      body: JSON.stringify({
        site_id: this.siteId,
        events
      })
    });
  }
}
```

### Python

```python
import requests
import hmac
import hashlib
import json
import time

class VisitorIntelligenceClient:
    def __init__(self, site_id: str, secret: str, base_url: str = "https://api.example.com"):
        self.site_id = site_id
        self.secret = secret
        self.base_url = base_url

    def _sign(self, body: dict) -> dict:
        timestamp = str(int(time.time() * 1000))
        payload = f"{timestamp}.{json.dumps(body)}"
        signature = hmac.new(
            self.secret.encode(),
            payload.encode(),
            hashlib.sha256
        ).hexdigest()

        return {
            'Content-Type': 'application/json',
            'X-Signature-256': f'sha256={signature}',
            'X-Timestamp': timestamp
        }

    def track(self, event_type: str, url: str, **kwargs):
        body = {
            'site_id': self.site_id,
            'type': event_type,
            'url': url,
            'timestamp': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
            **kwargs
        }

        response = requests.post(
            f"{self.base_url}/api/v1/ingestion/events",
            headers=self._sign(body),
            json=body
        )

        return response.json()

    def track_batch(self, events: list):
        body = {
            'site_id': self.site_id,
            'events': events
        }

        response = requests.post(
            f"{self.base_url}/api/v1/ingestion/batch",
            headers=self._sign(body),
            json=body
        )

        return response.json()
```

## Best Practices

1. **Use HMAC for server-side integration** - More secure than Bearer tokens for backend services
2. **Batch events when possible** - Reduces network overhead and improves throughput
3. **Implement retry logic** - Respect `Retry-After` header on 429 responses
4. **Buffer events client-side** - Flush periodically or when buffer reaches threshold
5. **Include session_id** - Enables better visitor journey tracking
6. **Use custom_data wisely** - Store relevant business context, but avoid PII

## Changelog

### v1.0.0 (2024-12-20)
- Initial release
- HMAC-SHA256 and Bearer token authentication
- Single event and batch ingestion
- Rate limiting per site, IP, and API key
- Health check endpoint

---

For questions or support, contact the API team or refer to the main documentation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
