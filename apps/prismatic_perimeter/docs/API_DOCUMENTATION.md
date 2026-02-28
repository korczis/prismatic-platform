# Prismatic Perimeter API Documentation

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-12-27

---

## Table of Contents

1. [Overview](#overview)
2. [Quick Start](#quick-start)
3. [Authentication](#authentication)
4. [Rate Limiting](#rate-limiting)
5. [Endpoints](#endpoints)
6. [Response Formats](#response-formats)
7. [Error Handling](#error-handling)
8. [Webhooks](#webhooks)
9. [SDKs](#sdks)
10. [Examples](#examples)

---

## Overview

Prismatic Perimeter provides enterprise-grade External Attack Surface Management (EASM) through a comprehensive REST API. Our platform offers feature parity with industry leaders like BitSight, Black Kite, and SecurityScorecard.

### Key Features

✅ **Attack Surface Discovery** - Comprehensive asset discovery and enumeration
✅ **Security Ratings** - Industry-standard A-F security grades
✅ **Risk Scoring** - Evidence-based unified risk assessment
✅ **Compliance Assessment** - NIS2 Directive and Czech ZKB 264/2025
✅ **CVE Inference** - Passive vulnerability detection
✅ **Breach Detection** - Privacy-preserving breach monitoring
✅ **Continuous Monitoring** - Real-time attack surface monitoring

### Competitive Advantages

| Feature | BitSight | Black Kite | SecurityScorecard | Prismatic Perimeter |
|---------|----------|------------|-------------------|---------------------|
| Security Ratings | ✅ | ✅ | ✅ | ✅ |
| Attack Surface Discovery | ✅ | ✅ | ✅ | ✅ |
| NIS2 Native Support | ❌ | ❌ | ❌ | ✅ |
| Czech ZKB Compliance | ❌ | ❌ | ❌ | ✅ |
| 120+ OSINT Sources | ❌ | ❌ | ❌ | ✅ |
| On-Premise Deployment | ❌ | ❌ | ❌ | ✅ |
| API-First Architecture | ✅ | ✅ | ✅ | ✅ |

---

## Quick Start

### 1. Interactive API Documentation

Visit our Swagger UI for interactive API exploration:

**Production**: https://api.prismatic.com/api/perimeter/docs
**Staging**: https://api-staging.prismatic.com/api/perimeter/docs

### 2. Get Your API Key

Contact your administrator or sign up at: https://prismatic.com/signup

### 3. Make Your First Request

```bash
curl -X GET "https://api.prismatic.com/api/perimeter/health" \
  -H "X-API-Key: ***REMOVED***"
```

**Response**:
```json
{
  "status": "ok",
  "service": "prismatic-perimeter",
  "version": "1.0.0",
  "timestamp": "2025-12-27T10:00:00Z"
}
```

### 4. Discover Your First Attack Surface

```bash
curl -X POST "https://api.prismatic.com/api/perimeter/discover" \
  -H "X-API-Key: ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{
    "domain": "example.com",
    "depth": "standard"
  }'
```

---

## Authentication

All API requests require authentication using an API key.

### API Key Authentication

Include your API key in the `X-API-Key` header:

```http
X-API-Key: ***REMOVED***
```

### Example

```bash
curl -X GET "https://api.prismatic.com/api/perimeter/rating/example.com" \
  -H "X-API-Key: ***REMOVED***"
```

### API Key Security Best Practices

⚠️ **NEVER** commit API keys to version control
⚠️ **NEVER** expose API keys in client-side code
⚠️ **NEVER** share API keys publicly

✅ Store API keys in environment variables
✅ Rotate API keys regularly
✅ Use different keys for staging and production
✅ Implement IP whitelisting when possible

---

## Rate Limiting

Rate limits protect our API infrastructure and ensure fair usage.

### Rate Limit Tiers

| Endpoint Type | Limit | Window |
|--------------|-------|--------|
| **Discovery** | 10 requests | per hour |
| **Monitoring** | 1000 requests | per hour |
| **Standard** | 100 requests | per minute |
| **Health** | 1000 requests | per minute |

### Rate Limit Headers

Every API response includes rate limit information:

```http
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1672502400
```

- **X-RateLimit-Limit** - Maximum requests allowed in current window
- **X-RateLimit-Remaining** - Requests remaining in current window
- **X-RateLimit-Reset** - Unix timestamp when limit resets

### Handling Rate Limits

When you exceed the rate limit, you'll receive:

```json
{
  "success": false,
  "error": "Rate limit exceeded",
  "code": "RATE_LIMIT_EXCEEDED",
  "details": {
    "retry_after": 60,
    "limit": 100,
    "window": "minute"
  }
}
```

**HTTP Status**: `429 Too Many Requests`
**Retry-After Header**: Number of seconds to wait

### Best Practices

✅ Implement exponential backoff
✅ Cache responses when appropriate
✅ Use webhooks for real-time updates
✅ Batch requests when possible
✅ Monitor rate limit headers

---

## Endpoints

### Base URL

**Production**: `https://api.prismatic.com/api/perimeter`
**Staging**: `https://api-staging.prismatic.com/api/perimeter`

### Discovery Endpoints

#### `POST /discover`

Discover external attack surface for a domain.

**Rate Limit**: 10 requests/hour

**Request**:
```json
{
  "domain": "example.com",
  "depth": "deep",
  "include": ["domains", "ips", "certs", "cloud"],
  "timeout": 120
}
```

**Response**: See [Discovery Response Schema](#discovery-response)

---

### Rating Endpoints

#### `GET /rating/{domain}`

Get security rating (A-F scale) for a domain.

**Rate Limit**: 100 requests/minute

**Example**:
```bash
GET /rating/example.com
```

**Response**:
```json
{
  "success": true,
  "data": {
    "grade": "B",
    "score": 780,
    "breakdown": {
      "network_security": 820,
      "application_security": 750,
      "patching_cadence": 790
    },
    "industry_percentile": 72,
    "trend": "improving"
  }
}
```

---

### Risk Assessment Endpoints

#### `GET /risk/{domain}`

Assess unified risk score for a domain.

**Rate Limit**: 100 requests/minute

**Response**:
```json
{
  "success": true,
  "data": {
    "score": 0.42,
    "level": "medium",
    "factors": [
      {
        "category": "vulnerabilities",
        "weight": 0.3,
        "score": 0.6,
        "evidence": ["CVE-2023-44487", "Outdated SSL"]
      }
    ],
    "confidence": 0.87,
    "trend": "improving"
  }
}
```

---

### Compliance Endpoints

#### `POST /compliance/{domain}`

Assess compliance against regulatory frameworks.

**Rate Limit**: 100 requests/minute

**Request**:
```json
{
  "frameworks": ["nis2", "zkb"],
  "include_recommendations": true
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "domain": "example.com",
    "frameworks": {
      "nis2": {
        "compliant": true,
        "score": 0.85,
        "controls": [...]
      },
      "zkb": {
        "compliant": false,
        "score": 0.68,
        "controls": [...]
      }
    },
    "assessed_at": "2025-12-27T10:00:00Z"
  }
}
```

---

### Monitoring Endpoints

#### `POST /monitoring/{domain}/start`

Start continuous monitoring for a domain.

**Rate Limit**: 1000 requests/hour

**Request**:
```json
{
  "check_interval": 60,
  "alert_threshold": "medium",
  "webhook_url": "https://example.com/webhooks/perimeter"
}
```

**Response**:
```json
{
  "success": true,
  "data": {
    "monitor_id": "mon_abc123def456",
    "domain": "example.com",
    "status": "active"
  }
}
```

#### `GET /monitoring/{monitor_id}/status`

Get monitoring status.

**Response**:
```json
{
  "success": true,
  "data": {
    "monitor_id": "mon_abc123def456",
    "domain": "example.com",
    "status": "active",
    "last_check": "2025-12-27T09:55:00Z",
    "next_check": "2025-12-27T10:55:00Z",
    "alerts_sent": 3
  }
}
```

#### `DELETE /monitoring/{monitor_id}/stop`

Stop monitoring.

**Response**:
```json
{
  "success": true,
  "message": "Monitoring stopped"
}
```

---

### Analysis Endpoints

#### `GET /exposure/{domain}`

Analyze exposure and configuration issues.

**Response**:
```json
{
  "success": true,
  "data": {
    "domain": "example.com",
    "ssl_tls": {
      "grade": "B",
      "protocol_version": "TLS 1.3",
      "vulnerabilities": []
    },
    "headers": {
      "present": ["X-Content-Type-Options", "X-Frame-Options"],
      "missing_critical": ["Strict-Transport-Security", "Content-Security-Policy"],
      "score": 0.33
    },
    "dns_email": {
      "spf": true,
      "dkim": true,
      "dmarc": true,
      "dnssec": false
    },
    "overall_score": 72.5
  }
}
```

#### `GET /cve/{domain}`

Infer potential CVEs through passive analysis.

**Response**:
```json
{
  "success": true,
  "data": {
    "domain": "example.com",
    "detected_technologies": [
      {
        "name": "nginx",
        "version": "1.24.0",
        "confidence": 0.95
      }
    ],
    "potential_cves": [
      {
        "cve_id": "CVE-2023-44487",
        "severity": "high",
        "cvss": 7.5,
        "epss": 0.42,
        "in_kev": true,
        "technology": "nginx",
        "confidence": 0.75
      }
    ],
    "risk_summary": {
      "total_cves": 1,
      "critical": 0,
      "high": 1,
      "medium": 0,
      "low": 0
    }
  }
}
```

#### `GET /breaches/{domain}`

Detect credential breaches and dark web mentions.

**Response**:
```json
{
  "success": true,
  "data": {
    "domain": "example.com",
    "breach_summary": {
      "total_breaches": 0,
      "total_exposed_accounts": 0,
      "most_recent": null
    },
    "breaches": [],
    "risk_assessment": {
      "level": "minimal",
      "score": 0.1,
      "recommended_actions": []
    }
  }
}
```

---

## Response Formats

All API responses follow a consistent structure.

### Success Response

```json
{
  "success": true,
  "data": { ... },
  "timestamp": "2025-12-27T10:00:00Z"
}
```

### Error Response

```json
{
  "success": false,
  "error": "Invalid domain format",
  "code": "INVALID_DOMAIN",
  "details": {
    "field": "domain",
    "message": "Domain must be a valid FQDN"
  }
}
```

### HTTP Status Codes

| Code | Meaning | Description |
|------|---------|-------------|
| `200` | OK | Request successful |
| `201` | Created | Resource created |
| `400` | Bad Request | Invalid request parameters |
| `401` | Unauthorized | Invalid/missing API key |
| `403` | Forbidden | Insufficient permissions |
| `404` | Not Found | Resource not found |
| `429` | Too Many Requests | Rate limit exceeded |
| `500` | Internal Server Error | Server error |
| `503` | Service Unavailable | Temporary unavailability |

---

## Error Handling

### Error Response Structure

```json
{
  "success": false,
  "error": "Human-readable error message",
  "code": "ERROR_CODE",
  "details": {
    "additional": "context"
  }
}
```

### Error Codes

| Code | HTTP Status | Description |
|------|-------------|-------------|
| `INVALID_API_KEY` | 401 | API key is invalid or expired |
| `INVALID_DOMAIN` | 400 | Domain format is invalid |
| `RATE_LIMIT_EXCEEDED` | 429 | Rate limit exceeded |
| `RESOURCE_NOT_FOUND` | 404 | Requested resource not found |
| `INTERNAL_ERROR` | 500 | Internal server error |
| `TIMEOUT` | 504 | Request timeout |

### Best Practices

1. **Always check `success` field** before processing data
2. **Log error codes** for debugging
3. **Implement retries** with exponential backoff
4. **Handle rate limits** gracefully
5. **Monitor error rates** in your application

---

## Webhooks

Receive real-time alerts and updates via webhooks.

### Configuration

Set webhook URL when starting monitoring:

```json
{
  "webhook_url": "https://example.com/webhooks/perimeter"
}
```

### Webhook Events

#### Finding Detected

```json
{
  "event": "finding_detected",
  "severity": "high",
  "domain": "example.com",
  "finding": {
    "type": "exposed_service",
    "port": 22,
    "service": "ssh",
    "details": "SSH service exposed to internet"
  },
  "timestamp": "2025-12-27T10:00:00Z"
}
```

#### Monitoring Alert

```json
{
  "event": "monitoring_alert",
  "severity": "critical",
  "domain": "example.com",
  "alert": {
    "type": "new_cve_detected",
    "cve_id": "CVE-2025-12345",
    "cvss": 9.8
  },
  "timestamp": "2025-12-27T10:00:00Z"
}
```

#### Compliance Violation

```json
{
  "event": "compliance_violation",
  "severity": "high",
  "domain": "example.com",
  "framework": "nis2",
  "control": "incident_reporting",
  "details": "Incident reporting capability not detected",
  "timestamp": "2025-12-27T10:00:00Z"
}
```

### Webhook Security

All webhook requests include signature verification:

```http
X-Perimeter-Signature: sha256=abc123def456...
```

Verify signature using HMAC-SHA256:

```python
import hmac
import hashlib

def verify_signature(payload, signature, secret):
    expected = hmac.new(
        secret.encode(),
        payload,
        hashlib.sha256
    ).hexdigest()

    return hmac.compare_digest(expected, signature)
```

---

## SDKs

Official SDKs available for popular languages.

### Python

```bash
pip install prismatic-perimeter
```

```python
from prismatic_perimeter import PerimeterClient

client = PerimeterClient(api_key="***REMOVED***")

# Discover attack surface
surface = client.discover("example.com", depth="deep")

# Get security rating
rating = client.rating("example.com")
print(f"Grade: {rating.grade}, Score: {rating.score}")
```

### Node.js

```bash
npm install @prismatic/perimeter
```

```javascript
const { PerimeterClient } = require('@prismatic/perimeter');

const client = new PerimeterClient({ apiKey: '***REMOVED***' });

// Discover attack surface
const surface = await client.discover('example.com', { depth: 'deep' });

// Get security rating
const rating = await client.rating('example.com');
console.log(`Grade: ${rating.grade}, Score: ${rating.score}`);
```

### Ruby

```bash
gem install prismatic-perimeter
```

```ruby
require 'prismatic/perimeter'

client = Prismatic::Perimeter::Client.new(api_key: '***REMOVED***')

# Discover attack surface
surface = client.discover('example.com', depth: 'deep')

# Get security rating
rating = client.rating('example.com')
puts "Grade: #{rating.grade}, Score: #{rating.score}"
```

### Go

```bash
go get github.com/prismatic/perimeter-go
```

```go
import "github.com/prismatic/perimeter-go"

client := perimeter.NewClient("***REMOVED***")

// Discover attack surface
surface, err := client.Discover("example.com", &perimeter.DiscoverOptions{
    Depth: "deep",
})

// Get security rating
rating, err := client.Rating("example.com")
fmt.Printf("Grade: %s, Score: %d\n", rating.Grade, rating.Score)
```

---

## Examples

For comprehensive code examples in multiple languages, see:

📖 **[API Examples Documentation](./API_EXAMPLES.md)**

Includes:
- Authentication examples
- Discovery workflows
- Security rating analysis
- Risk assessment
- Compliance checking
- Monitoring setup
- Error handling
- Rate limiting
- Webhook integration
- Complete workflow examples

---

## Support

### Documentation

- **API Reference**: https://docs.prismatic.com/perimeter/api
- **Developer Guide**: https://docs.prismatic.com/perimeter/guide
- **Integration Examples**: https://docs.prismatic.com/perimeter/examples

### Support Channels

- **Email**: api-support@prismatic.com
- **Slack**: https://prismatic-community.slack.com
- **GitHub Issues**: https://github.com/prismatic/perimeter/issues
- **Emergency**: +1-555-PERIMETER

### Service Status

Check real-time service status: https://status.prismatic.com

---

## Changelog

### Version 1.0.0 (2025-12-27)

Initial production release:

- ✅ Attack surface discovery
- ✅ Security ratings (A-F)
- ✅ Risk scoring
- ✅ NIS2/ZKB compliance
- ✅ CVE inference
- ✅ Breach detection
- ✅ Continuous monitoring
- ✅ Webhook support
- ✅ Official SDKs (Python, Node.js, Ruby, Go)

---

**Built with precision. Secured with excellence.**

*© 2025 Prismatic Platform. All rights reserved.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
