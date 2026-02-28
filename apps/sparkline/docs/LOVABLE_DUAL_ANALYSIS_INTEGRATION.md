# Lovable Integration: Dual Analysis API

**Feature**: A/B Testing - Compare two posts
**Credits**: 2 credits per analysis
**Base URL**: `https://sparkline.fly.dev`

---

## API Endpoints

### 1. POST `/api/v1/analyze_jwt_dual`

Submit two posts for comparison.

**Request**:
```http
POST /api/v1/analyze_jwt_dual
Authorization: Bearer YOUR_JWT_TOKEN
Content-Type: application/json

{
  "post_a": {
    "content": "First post text...",
    "platform": "linkedin",
    "image_url": "https://example.com/image.jpg"
  },
  "post_b": {
    "content": "Second post text...",
    "platform": "twitter",
    "image_url": "https://example.com/image2.jpg"
  },
  "wait": false
}
```

**Required Fields**:
- `post_a.content` (string, min 10 chars)
- `post_a.platform` (`"linkedin"` | `"twitter"` | `"facebook"`)
- `post_b.content` (string, min 10 chars)
- `post_b.platform` (`"linkedin"` | `"twitter"` | `"facebook"`)

**Optional Fields**:
- `post_a.image_url` (string)
- `post_b.image_url` (string)
- `wait` (boolean, default: `false`)

**Response (async mode, wait=false)**:
```json
{
  "id": "abc-123-def-456",
  "status": "pending",
  "message": "Dual analysis queued successfully",
  "meta": {
    "credits_consumed": 2,
    "input_type": "dual_comparison"
  }
}
```

**Response (sync mode, wait=true)**:
Returns full comparison result (see history response format below).

---

### 2. GET `/api/v1/analyze_jwt_dual/history`

Get list of dual analyses.

**Request**:
```http
GET /api/v1/analyze_jwt_dual/history?page=1&limit=20
Authorization: Bearer YOUR_JWT_TOKEN
```

**Query Parameters**:
- `page` (integer, default: 1)
- `limit` (integer, default: 20, max: 100)

**Response**:
```json
{
  "analyses": [
    {
      "id": "abc-123",
      "status": "completed",
      "created_at": "2026-01-26T12:00:00Z",
      "comparison": {
        "winner": "post_a",
        "confidence": 0.87,
        "confidence_level": "high",
        "primary_driver_metric": "analysis_traits.virality_scores.viral_potential",
        "reason_short": "Post A demonstrates strong viral potential...",
        "recommendation": {
          "headline": "Deploy Post A for superior viral potential",
          "details": [
            "Clear performance advantage identified",
            "Post A shows stronger viral potential"
          ]
        },
        "metrics": {
          "analysis.score": {
            "post_a": 0.85,
            "post_b": 0.62,
            "difference": 0.23,
            "difference_percent": 37.1,
            "advantage": "post_a"
          }
        },
        "strengths": {
          "post_a": ["Strong viral potential", "High engagement"],
          "post_b": ["Good share score", "Authentic tone"]
        },
        "tradeoffs": [
          "Post A is more aggressive, Post B is conversational"
        ],
        "summary": {
          "total_metrics_compared": 5,
          "post_a_wins": 4,
          "post_b_wins": 1,
          "ties": 0
        }
      },
      "post_a": {
        "content": "First post...",
        "platform": "linkedin",
        "image_url": null
      },
      "post_b": {
        "content": "Second post...",
        "platform": "linkedin",
        "image_url": null
      }
    }
  ],
  "pagination": {
    "page": 1,
    "limit": 20,
    "total": 5,
    "total_pages": 1
  }
}
```

---

## Authentication

Use same JWT token as single analysis endpoint.

```javascript
headers: {
  'Authorization': `Bearer ${token}`,
  'Content-Type': 'application/json'
}
```

---

## Error Responses

| Code | Meaning |
|------|---------|
| 200 | Success |
| 202 | Accepted (queued) |
| 400 | Bad request |
| 401 | Invalid/missing JWT |
| 402 | Insufficient credits |
| 422 | Invalid content |
| 500 | Server error |

**Error Format**:
```json
{
  "error": {
    "code": "insufficient_credits",
    "message": "You need 2 credits...",
    "upgrade_url": "https://sparkline.fly.dev/billing/upgrade"
  }
}
```

---

## Comparison to Single Analysis

| | Single | Dual |
|-|--------|------|
| Endpoint | `/api/v1/analyze_jwt` | `/api/v1/analyze_jwt_dual` |
| Credits | 1 | 2 |
| Input | 1 post | 2 posts |
| Output | Analysis traits | Comparison + winner |

---

## Test Account

**Email**: `nguyen+5@linh.cz`
**Credits**: 500 (production)

---

**Production URL**: `https://sparkline.fly.dev`
**OpenAPI**: `https://sparkline.fly.dev/api/openapi`
**Swagger**: `https://sparkline.fly.dev/swaggerui`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
