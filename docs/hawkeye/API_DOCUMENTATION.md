# HAWKEYE API Documentation

**Version**: 1.0.0-beta
**Base URL**: `https://prismatic-prod.fly.dev/api/hawkeye`
**Authentication**: API Key + Secret via headers

---

## Authentication

All API requests require authentication using your API credentials:

```http
X-API-Key: {your_api_key}
X-API-Secret: {your_api_secret}
```

### Example Request

```bash
curl -X GET "https://prismatic-prod.fly.dev/api/hawkeye/sessions" \
  -H "X-API-Key: hk_xxxxxxxxxxxxx" \
  -H "X-API-Secret: hks_xxxxxxxxxxxxxx"
```

---

## Rate Limiting

Rate limits are enforced per customer tier:

| Tier | Per Minute | Per Hour | Per Day | Headers |
|------|------------|----------|---------|---------|
| Starter | 30 | 500 | 5,000 | X-RateLimit-* |
| Growth | 60 | 1,000 | 10,000 | X-RateLimit-* |
| Enterprise | 300 | 5,000 | 100,000 | X-RateLimit-* |

Rate limit headers:
- `X-RateLimit-Limit`: Maximum requests allowed
- `X-RateLimit-Remaining`: Requests remaining
- `X-RateLimit-Reset`: Unix timestamp when limit resets

---

## Endpoints

### Health Check

#### `GET /health`

Check API availability and customer status.

**Response:**
```json
{
  "status": "healthy",
  "customer": {
    "name": "Your Company",
    "tier": "growth",
    "api_key": "hk_xxxxx"
  },
  "timestamp": "2025-12-17T10:30:00Z"
}
```

---

### Sessions

#### `GET /sessions`

List visitor sessions with optional filters.

**Query Parameters:**
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| limit | integer | 100 | Max results (1-500) |
| offset | integer | 0 | Pagination offset |
| from_date | ISO 8601 | 7 days ago | Start date |
| to_date | ISO 8601 | now | End date |
| status | string | all | active/ended/all |
| enriched | boolean | all | Filter by enrichment |
| company_domain | string | - | Filter by company |

**Response:**
```json
{
  "sessions": [
    {
      "session_id": "550e8400-e29b-41d4-a716-446655440000",
      "fingerprint": "abc123def456",
      "visitor_id": "550e8400-e29b-41d4-a716-446655440001",
      "ip_address": "203.0.113.42",
      "country_code": "US",
      "region": "California",
      "city": "San Francisco",
      "device_type": "desktop",
      "os": "Mac OS X",
      "browser": "Chrome 120",
      "page_views": 5,
      "total_duration_ms": 125000,
      "engagement_score": 0.78,
      "company_name": "Example Corp",
      "company_domain": "example.com",
      "company_confidence": 0.92,
      "first_seen_at": "2025-12-17T10:00:00Z",
      "last_activity_at": "2025-12-17T10:02:05Z",
      "is_active": false
    }
  ],
  "total": 247,
  "limit": 100,
  "offset": 0
}
```

#### `GET /sessions/{session_id}`

Get detailed information about a specific session.

**Response:**
```json
{
  "session": {
    "session_id": "550e8400-e29b-41d4-a716-446655440000",
    "fingerprint": "abc123def456",
    "visitor_id": "550e8400-e29b-41d4-a716-446655440001",
    "ip_address": "203.0.113.42",
    "user_agent": "Mozilla/5.0 ...",
    "country_code": "US",
    "region": "California",
    "city": "San Francisco",
    "latitude": 37.7749,
    "longitude": -122.4194,
    "timezone": "America/Los_Angeles",
    "device_type": "desktop",
    "os": "Mac OS X",
    "browser": "Chrome 120",
    "screen_resolution": "2560x1440",
    "page_views": 5,
    "total_duration_ms": 125000,
    "bounce_rate": 0.0,
    "engagement_score": 0.78,
    "intent_score": 0.65,
    "intent_classification": "high_interest",
    "company_profile": {
      "name": "Example Corp",
      "domain": "example.com",
      "industry": "Technology",
      "size": "51-200",
      "revenue_range": "$10M-$50M",
      "confidence": 0.92
    },
    "utm_params": {
      "source": "google",
      "medium": "cpc",
      "campaign": "brand-2025"
    },
    "referrer_url": "https://google.com",
    "traffic_source": "search",
    "enrichment_status": "completed",
    "abstention_state": null,
    "tags": ["qualified", "tech-buyer"],
    "first_seen_at": "2025-12-17T10:00:00Z",
    "last_activity_at": "2025-12-17T10:02:05Z"
  }
}
```

#### `POST /sessions/{session_id}/enrich`

Manually trigger enrichment for a session (Growth/Enterprise only).

**Response:**
```json
{
  "status": "enrichment_started",
  "session_id": "550e8400-e29b-41d4-a716-446655440000",
  "estimated_completion": "2025-12-17T10:03:30Z"
}
```

---

### Events

#### `GET /sessions/{session_id}/events`

List all events for a session.

**Response:**
```json
{
  "events": [
    {
      "id": "evt_123456",
      "event_id": "evt_abc123",
      "event_type": "pageview",
      "page_url": "https://example.com/pricing",
      "page_path": "/pricing",
      "page_title": "Pricing - Example Corp",
      "referrer": "https://example.com/",
      "timestamp": "2025-12-17T10:00:15Z",
      "time_on_page_seconds": 45,
      "scroll_depth_percent": 75,
      "utm_params": {
        "source": "google",
        "medium": "cpc"
      }
    },
    {
      "id": "evt_123457",
      "event_type": "click",
      "click_target": "button.cta-signup",
      "page_url": "https://example.com/pricing",
      "timestamp": "2025-12-17T10:00:45Z"
    }
  ],
  "total": 12
}
```

#### `POST /events/track`

Track custom events via API.

**Request:**
```json
{
  "session_id": "550e8400-e29b-41d4-a716-446655440000",
  "event_type": "custom",
  "event_name": "demo_requested",
  "properties": {
    "product": "enterprise",
    "value": 50000
  }
}
```

---

### Visitor Intelligence

#### `GET /visitors/{visitor_id}`

Get aggregated intelligence for a visitor across sessions.

**Response:**
```json
{
  "visitor": {
    "visitor_id": "550e8400-e29b-41d4-a716-446655440001",
    "total_sessions": 3,
    "total_page_views": 27,
    "first_seen": "2025-12-10T14:00:00Z",
    "last_seen": "2025-12-17T10:02:05Z",
    "average_session_duration_ms": 180000,
    "company_profile": {
      "name": "Example Corp",
      "domain": "example.com",
      "industry": "Technology"
    },
    "behavioral_profile": {
      "primary_role": "decision_maker",
      "technical_depth": "medium",
      "buying_stage": "evaluation",
      "engagement_level": "high",
      "confidence": 0.87
    },
    "content_preferences": [
      "pricing",
      "features",
      "integrations"
    ]
  }
}
```

#### `GET /visitors/{visitor_id}/candidates`

Get identified candidate profiles (Growth/Enterprise only).

**Response:**
```json
{
  "candidates": [
    {
      "id": "cand_123",
      "email": "j***@example.com",
      "name": "John D***",
      "title": "VP of Engineering",
      "confidence": 0.85,
      "source_provider": "clearbit",
      "epistemic_state": "verified"
    }
  ]
}
```

---

### Company Intelligence

#### `GET /companies`

List identified companies (Growth/Enterprise only).

**Query Parameters:**
| Parameter | Type | Description |
|-----------|------|-------------|
| limit | integer | Max results |
| offset | integer | Pagination |
| industry | string | Filter by industry |
| size | string | Filter by company size |
| min_confidence | float | Min confidence score |

**Response:**
```json
{
  "companies": [
    {
      "domain": "example.com",
      "name": "Example Corp",
      "industry": "Technology",
      "size": "51-200",
      "revenue_range": "$10M-$50M",
      "total_sessions": 45,
      "unique_visitors": 12,
      "avg_engagement_score": 0.72,
      "last_visit": "2025-12-17T10:02:05Z"
    }
  ]
}
```

---

### Analytics

#### `GET /analytics/summary`

Get analytics summary for date range.

**Query Parameters:**
- `from_date`: Start date (ISO 8601)
- `to_date`: End date (ISO 8601)
- `granularity`: hour/day/week/month

**Response:**
```json
{
  "summary": {
    "total_sessions": 1234,
    "unique_visitors": 567,
    "page_views": 5678,
    "avg_session_duration_ms": 125000,
    "bounce_rate": 0.35,
    "top_pages": [
      {"path": "/", "views": 1234},
      {"path": "/pricing", "views": 567}
    ],
    "top_referrers": [
      {"domain": "google.com", "sessions": 456}
    ],
    "device_breakdown": {
      "desktop": 0.65,
      "mobile": 0.30,
      "tablet": 0.05
    }
  }
}
```

---

### Export

#### `POST /export`

Export data in various formats.

**Request:**
```json
{
  "format": "csv",
  "data_type": "sessions",
  "from_date": "2025-12-01",
  "to_date": "2025-12-17",
  "filters": {
    "enriched": true,
    "company_domain": "example.com"
  },
  "include_fields": [
    "session_id",
    "company_name",
    "engagement_score",
    "page_views"
  ]
}
```

**Response:**
```json
{
  "export_id": "exp_123456",
  "status": "processing",
  "download_url": null,
  "estimated_completion": "2025-12-17T10:35:00Z"
}
```

#### `GET /export/{export_id}`

Check export status and get download URL.

**Response:**
```json
{
  "export_id": "exp_123456",
  "status": "completed",
  "download_url": "https://prismatic-prod.fly.dev/downloads/exp_123456.csv",
  "expires_at": "2025-12-18T10:35:00Z",
  "file_size_bytes": 125678
}
```

---

### Webhooks (Enterprise Only)

#### `POST /webhooks`

Create webhook subscription.

**Request:**
```json
{
  "url": "https://your-domain.com/webhook",
  "events": [
    "session.started",
    "session.enriched",
    "company.identified",
    "high_intent.detected"
  ],
  "secret": "your_webhook_secret",
  "active": true
}
```

#### `GET /webhooks`

List webhook subscriptions.

#### `DELETE /webhooks/{webhook_id}`

Delete webhook subscription.

---

## Webhook Events

### Event Types

| Event | Description | Payload |
|-------|-------------|---------|
| session.started | New session began | Session object |
| session.ended | Session ended | Session summary |
| session.enriched | Enrichment completed | Enrichment data |
| company.identified | Company identified | Company profile |
| visitor.identified | Visitor candidates found | Candidate profiles |
| high_intent.detected | High buying intent detected | Intent analysis |
| threshold.exceeded | Usage threshold exceeded | Threshold details |

### Webhook Payload

```json
{
  "event": "session.enriched",
  "timestamp": "2025-12-17T10:30:00Z",
  "customer_id": "cust_123",
  "data": {
    "session_id": "550e8400-e29b-41d4-a716-446655440000",
    "company": {
      "name": "Example Corp",
      "domain": "example.com"
    }
  },
  "signature": "sha256=abcdef123456..."
}
```

### Signature Verification

Verify webhook signatures using HMAC-SHA256:

```python
import hmac
import hashlib

def verify_webhook(payload, signature, secret):
    expected = hmac.new(
        secret.encode(),
        payload.encode(),
        hashlib.sha256
    ).hexdigest()

    return hmac.compare_digest(
        signature.replace('sha256=', ''),
        expected
    )
```

---

## Error Responses

### Error Format

```json
{
  "error": {
    "code": "rate_limit_exceeded",
    "message": "API rate limit exceeded. Please retry after 60 seconds.",
    "details": {
      "limit": 60,
      "remaining": 0,
      "reset_at": "2025-12-17T10:31:00Z"
    }
  }
}
```

### Common Error Codes

| Code | Status | Description |
|------|--------|-------------|
| invalid_credentials | 401 | Invalid API key or secret |
| insufficient_tier | 403 | Feature not available in your tier |
| rate_limit_exceeded | 429 | Rate limit exceeded |
| not_found | 404 | Resource not found |
| validation_error | 400 | Invalid request parameters |
| server_error | 500 | Internal server error |

---

## SDKs and Libraries

### JavaScript/TypeScript

```bash
npm install @hawkeye/sdk
```

```javascript
import { HawkeyeClient } from '@hawkeye/sdk';

const client = new HawkeyeClient({
  apiKey: 'YOUR_API_KEY',
  apiSecret: 'YOUR_API_SECRET'
});

const sessions = await client.sessions.list({
  limit: 10,
  status: 'active'
});
```

### Python

```bash
pip install hawkeye-sdk
```

```python
from hawkeye import Client

client = Client(
    api_key='YOUR_API_KEY',
    api_secret='YOUR_API_SECRET'
)

sessions = client.sessions.list(
    limit=10,
    status='active'
)
```

### Ruby

```bash
gem install hawkeye-sdk
```

```ruby
require 'hawkeye'

client = Hawkeye::Client.new(
  api_key: 'YOUR_API_KEY',
  api_secret: 'YOUR_API_SECRET'
)

sessions = client.sessions.list(
  limit: 10,
  status: 'active'
)
```

---

## Best Practices

1. **Cache responses** when appropriate to reduce API calls
2. **Use pagination** for large data sets
3. **Implement exponential backoff** for rate limit errors
4. **Store webhook secrets** securely
5. **Validate webhook signatures** before processing
6. **Use appropriate granularity** for analytics queries
7. **Filter by date ranges** to improve performance

---

## Changelog

### v1.0.0-beta (2025-12-17)
- Initial beta release
- Core session tracking
- Company enrichment (Growth/Enterprise)
- Visitor intelligence
- Export functionality
- Webhook support (Enterprise)

---

*For support, contact hawkeye-beta@prismatic.ai*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
