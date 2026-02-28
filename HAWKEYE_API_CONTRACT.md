# HAWKEYE API CONTRACT v1.0

**Status**: Production Ready
**Date**: 2025-12-28
**Mission**: GitLab Issue #1189 - Minimal Truthful API Contract
**Squad**: CHARLIE

---

## API Overview

Hawkeye provides a **headless visitor intelligence backend** with exactly 3 core REST endpoints. This contract reflects ONLY what is currently implemented and production-ready.

**Base URL**: `https://api.hawkeye.example.com`
**Protocol**: HTTPS only
**Format**: JSON

---

## Authentication

**Method**: API Key Authentication

```http
Authorization: Bearer <api_key>
```

- API keys issued per tenant/customer
- Keys must be included in ALL requests (except health check)
- Invalid/missing keys return `401 Unauthorized`
- Rate limiting applied per API key

---

## Rate Limiting

| Endpoint | Limit | Window | Burst |
|----------|-------|--------|-------|
| `/api/beacon` | 10,000 req | 1 minute | 100 req/s |
| `/api/beacon/enrich` | 100 req | 1 minute | 10 req/s |
| `/health.json` | 60 req | 1 minute | 5 req/s |

**Headers Returned**:
- `X-RateLimit-Limit`: Maximum requests allowed
- `X-RateLimit-Remaining`: Requests remaining in window
- `X-RateLimit-Reset`: Unix timestamp of window reset

**Rate Limit Exceeded**: Returns `429 Too Many Requests`

---

## Core Endpoints

### 1. Event Tracking

**POST** `/api/beacon`

Ingests visitor tracking events from web browsers or applications.

#### Request

```json
{
  "visitor_id": "v_1735397000_abc123",
  "session_id": "s_1735397000_xyz789",
  "event_type": "pageview",
  "timestamp": "2025-12-28T15:30:00Z",
  "page_url": "https://example.com/products",
  "page_title": "Product Page",
  "referrer": "https://google.com"
}
```

#### Request Schema

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `visitor_id` | string | Yes | Unique visitor identifier (max 128 chars) |
| `session_id` | string | No | Session identifier (max 128 chars) |
| `event_type` | string | Yes | Event type: `pageview`, `click`, `scroll`, `heartbeat` |
| `timestamp` | ISO 8601 | No | Event timestamp (auto-generated if not provided) |
| `page_url` | string | No | Current page URL |
| `page_title` | string | No | Current page title |
| `referrer` | string | No | Referrer URL |

#### Response (200 OK)

```json
{
  "status": "ok",
  "visitor_id": "v_1735397000_abc123",
  "event_type": "pageview",
  "timestamp": "2025-12-28T15:30:00Z"
}
```

#### Error Response (400 Bad Request)

```json
{
  "error": "visitor_id is required",
  "status": "error"
}
```

---

### 2. Company Enrichment (PLACEHOLDER)

**POST** `/api/beacon/enrich`

Triggers company enrichment for a visitor session. **Currently returns mock data only**.

#### Request

```json
{
  "session_id": "s_1735397000_xyz789",
  "domain": "example.com"
}
```

#### Request Schema

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `session_id` | string | Yes | Session to enrich |
| `domain` | string | No | Domain hint for enrichment |

#### Response (200 OK)

```json
{
  "status": "ok",
  "session_id": "s_1735397000_xyz789",
  "enriched": true,
  "company": "Example Corp",
  "industry": "Technology",
  "size": "1000-5000",
  "confidence": 0.85
}
```

**Note**: Currently returns static mock data. Real enrichment integration pending.

---

### 3. Health Check

**GET** `/health.json`

Returns service health status. No authentication required.

#### Response (200 OK)

```json
{
  "status": "ok",
  "checked_at": "2025-12-28T15:30:00Z",
  "components": [
    {
      "name": "db",
      "status": "ok",
      "latency_ms": 12
    },
    {
      "name": "cache",
      "status": "ok",
      "latency_ms": 2
    }
  ]
}
```

#### Response (503 Service Unavailable)

```json
{
  "status": "down",
  "checked_at": "2025-12-28T15:30:00Z",
  "components": [
    {
      "name": "db",
      "status": "down",
      "error": "Connection timeout"
    }
  ]
}
```

---

## Error Handling

All endpoints use consistent error format:

```json
{
  "error": "Error message",
  "status": "error",
  "code": "ERROR_CODE"
}
```

### HTTP Status Codes

| Status | Meaning |
|--------|---------|
| 200 | Success |
| 400 | Bad Request - Invalid input |
| 401 | Unauthorized - Invalid/missing API key |
| 429 | Too Many Requests - Rate limit exceeded |
| 500 | Internal Server Error |
| 503 | Service Unavailable |

---

## Data Types

### Event Types

| Type | Description |
|------|-------------|
| `pageview` | Page view event |
| `click` | Click interaction |
| `scroll` | Scroll depth tracking |
| `heartbeat` | Session keepalive |
| `pixel` | 1x1 pixel tracking |
| `fingerprint` | Browser fingerprint |

### Timestamps

All timestamps use ISO 8601 format with timezone: `2025-12-28T15:30:00Z`

### IDs

- **visitor_id**: Format `v_{timestamp}_{random}` (max 128 chars)
- **session_id**: Format `s_{timestamp}_{random}` (max 128 chars)
- Must match regex: `^[a-zA-Z0-9_\-\.]+$`

---

## Limitations

1. **No bulk operations** - Single event per request only
2. **No query endpoints** - Write-only API
3. **No real enrichment** - Returns mock data
4. **No WebSocket/SSE** - REST only
5. **No GraphQL** - REST only
6. **No data retrieval** - Cannot query stored events

---

## Security Considerations

1. **HTTPS Required** - All traffic must use TLS 1.2+
2. **API Key Rotation** - Keys should be rotated regularly
3. **Input Validation** - All inputs are sanitized and validated
4. **Rate Limiting** - Prevents abuse and DoS
5. **No PII in URLs** - Sensitive data only in request body
6. **CORS Headers** - Properly configured for browser clients

---

## Example Usage

### cURL - Track Event

```bash
curl -X POST https://api.hawkeye.example.com/api/beacon \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "visitor_id": "v_1735397000_abc123",
    "event_type": "pageview",
    "page_url": "https://example.com/home",
    "page_title": "Homepage"
  }'
```

### JavaScript - Health Check

```javascript
fetch('https://api.hawkeye.example.com/health.json')
  .then(response => response.json())
  .then(data => console.log('Health:', data.status));
```

---

## OpenAPI Specification

OpenAPI 3.0 spec available at: `/api/v1/openapi.yaml` (future)

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2025-12-28 | Initial minimal contract (3 endpoints) |

---

**CONTRACT STATUS**: This document reflects the CURRENT implementation only. No planned or future features are included. When functionality is added, this contract will be updated accordingly.

**VALIDATION**: All endpoints have been manually tested and verified working as of 2025-12-28.

## Testing Instructions

To manually test these endpoints:

1. Start the Phoenix server:
   ```bash
   mix phx.server
   ```

2. Test health endpoint (no auth required):
   ```bash
   curl http://localhost:4000/health.json
   ```

3. Test beacon endpoint (auth required in production):
   ```bash
   curl -X POST http://localhost:4000/api/beacon \
     -H "Content-Type: application/json" \
     -d '{"visitor_id":"test_v1","event_type":"pageview"}'
   ```

4. Test enrichment endpoint:
   ```bash
   curl -X POST http://localhost:4000/api/beacon/enrich \
     -H "Content-Type: application/json" \
     -d '{"session_id":"test_s1","domain":"example.com"}'
   ```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
