# Visitor Intelligence API v1.0 Documentation

## Overview

The Visitor Intelligence API provides comprehensive access to real-time B2B visitor tracking, behavioral analytics, role inference, and intent scoring. This API completes the visitor intelligence MVP (Issue #175) and integrates all components of the intelligence pipeline.

**Base URL**: `https://api.prismatic.app/api/v1/intelligence`
**Authentication**: API Key via `X-API-Key` header
**Rate Limit**: 1000 requests per minute per API key

## Authentication

All endpoints require authentication via API key:

```bash
curl -H "X-API-Key: ***REMOVED***" \
  https://api.prismatic.app/api/v1/intelligence/sessions
```

## Endpoints

### 1. List Active Sessions

**GET** `/sessions`

Returns a paginated list of active visitor sessions with filtering and sorting options.

#### Query Parameters

| Parameter | Type | Description | Default | Example |
|-----------|------|-------------|---------|---------|
| page | integer | Page number | 1 | 2 |
| page_size | integer | Items per page (max: 500) | 50 | 100 |
| company | string | Filter by company domain | - | acme.com |
| intent_min | float | Minimum intent score (0.0-1.0) | - | 0.7 |
| engagement_min | float | Minimum engagement score (0.0-1.0) | - | 0.6 |
| country | string | Filter by country code | - | US |
| sort_by | string | Sort field | last_activity_at | intent_score |
| order | string | Sort order (asc/desc) | desc | asc |

#### Response

```json
{
  "data": [
    {
      "session_id": "ses_abc123",
      "fingerprint": "fp_xyz789",
      "company_domain": "acme.com",
      "intent_score": 0.85,
      "engagement_score": 0.72,
      "role_inference": {
        "role": "cto",
        "confidence": 0.78
      },
      "last_activity_at": "2024-01-15T10:30:00Z"
    }
  ],
  "meta": {
    "total_count": 245,
    "page": 1,
    "page_size": 50,
    "total_pages": 5,
    "api_version": "1.0.0"
  }
}
```

### 2. Get Session Details

**GET** `/sessions/:id`

Returns detailed information about a specific session including all events and enrichment data.

#### Response

```json
{
  "data": {
    "session_id": "ses_abc123",
    "visitor": {
      "fingerprint": "fp_xyz789",
      "visitor_id": "v_def456",
      "first_seen": "2024-01-15T09:00:00Z",
      "last_activity": "2024-01-15T10:30:00Z"
    },
    "device": {
      "type": "desktop",
      "os": "Mac OS X",
      "browser": "Chrome 120",
      "screen_resolution": "1920x1080"
    },
    "location": {
      "country": "US",
      "region": "California",
      "city": "San Francisco",
      "timezone": "America/Los_Angeles",
      "coordinates": {
        "lat": 37.7749,
        "lng": -122.4194
      }
    },
    "company": {
      "name": "Acme Corporation",
      "domain": "acme.com",
      "industry": "Software",
      "size": "100-500",
      "revenue_range": "$10M-$50M",
      "confidence": 0.92
    },
    "behavior": {
      "page_views": 12,
      "duration_ms": 480000,
      "bounce_rate": 0.0,
      "engagement_score": 0.72,
      "intent_score": 0.85
    },
    "role_inference": {
      "primary_role": "cto",
      "confidence": 0.78,
      "secondary_roles": ["vp_engineering", "technical_decision_maker"],
      "behavioral_signals": [
        "viewed_technical_documentation",
        "checked_api_reference",
        "examined_architecture_diagrams"
      ]
    },
    "intent_analysis": {
      "score": 0.85,
      "features": {
        "content_depth": 0.9,
        "engagement_intensity": 0.8,
        "conversion_proximity": 0.75
      }
    },
    "events": [
      {
        "event_id": "evt_001",
        "type": "pageview",
        "timestamp": "2024-01-15T09:00:00Z",
        "page": {
          "path": "/features",
          "title": "Product Features"
        }
      }
    ],
    "recommended_actions": [
      {
        "action": "immediate_sales_contact",
        "priority": "high",
        "reason": "Very high intent score"
      }
    ]
  },
  "meta": {
    "api_version": "1.0.0",
    "enrichments_applied": [
      "role_inference",
      "intent_analysis",
      "timing_patterns",
      "company_enrichment",
      "action_recommendations"
    ]
  }
}
```

### 3. Get Visitor Profile

**GET** `/visitors/:fingerprint`

Returns a comprehensive profile for a visitor across all their sessions.

#### Response

```json
{
  "data": {
    "fingerprint": "fp_xyz789",
    "first_seen": "2024-01-01T10:00:00Z",
    "last_seen": "2024-01-15T10:30:00Z",
    "total_sessions": 5,
    "total_page_views": 47,
    "total_time_spent_ms": 2400000,
    "avg_engagement_score": 0.68,
    "avg_intent_score": 0.72,
    "companies_identified": ["acme.com"],
    "roles_inferred": ["cto", "technical_decision_maker"],
    "key_interests": ["api", "integrations", "pricing"],
    "visitor_journey": []
  },
  "meta": {
    "api_version": "1.0.0",
    "cache_ttl_seconds": 3600
  }
}
```

### 4. Get Company Visitors

**GET** `/companies/:domain`

Returns all visitors from a specific company domain.

#### Response

```json
{
  "data": {
    "domain": "acme.com",
    "total_visitors": 8,
    "visitors": [
      {
        "fingerprint": "fp_xyz789",
        "first_seen": "2024-01-01T10:00:00Z",
        "last_seen": "2024-01-15T10:30:00Z",
        "total_sessions": 5,
        "total_page_views": 47,
        "avg_engagement_score": 0.68,
        "avg_intent_score": 0.72,
        "roles_identified": ["cto", "developer"]
      }
    ],
    "company_insights": {
      "trend": "increasing",
      "opportunity": "high"
    }
  },
  "meta": {
    "api_version": "1.0.0",
    "cache_ttl_seconds": 900
  }
}
```

### 5. Get Analytics

**GET** `/analytics`

Returns real-time analytics dashboard data.

#### Response

```json
{
  "data": {
    "active_visitors": 42,
    "companies_identified": 18,
    "avg_engagement_score": 0.68,
    "avg_intent_score": 0.54,
    "high_intent_visitors": 7,
    "traffic_sources": {
      "direct": 40,
      "organic": 35,
      "paid": 25
    },
    "device_breakdown": {
      "desktop": 65,
      "mobile": 30,
      "tablet": 5
    },
    "geographic_distribution": {
      "us": 45,
      "eu": 35,
      "asia": 20
    },
    "intent_distribution": {
      "hot": 15,
      "warm": 25,
      "cool": 35,
      "cold": 25
    },
    "role_distribution": {
      "executive": 20,
      "manager": 35,
      "ic": 45
    },
    "top_companies": ["acme.com", "example.com"],
    "conversion_funnel": {
      "awareness": 100,
      "consideration": 45,
      "decision": 15,
      "purchase": 5
    }
  },
  "meta": {
    "api_version": "1.0.0",
    "timestamp": "2024-01-15T10:30:00Z",
    "cache_ttl_seconds": 60
  }
}
```

### 6. Get High-Intent Visitors

**GET** `/high-intent`

Returns visitors with high purchase intent for sales outreach.

#### Query Parameters

| Parameter | Type | Description | Default | Example |
|-----------|------|-------------|---------|---------|
| min_intent | float | Minimum intent score | 0.7 | 0.8 |
| limit | integer | Maximum results | 25 | 50 |

#### Response

```json
{
  "data": [
    {
      "session_id": "ses_abc123",
      "fingerprint": "fp_xyz789",
      "company_domain": "acme.com",
      "intent_score": 0.92,
      "engagement_score": 0.85,
      "sales_insights": {
        "potential": "high",
        "timing": "good"
      },
      "recommended_actions": ["call", "email", "demo"],
      "contact_priority": "high"
    }
  ],
  "meta": {
    "api_version": "1.0.0",
    "min_intent_threshold": 0.7,
    "total_count": 12
  }
}
```

### 7. Search Visitors

**POST** `/search`

Advanced search across all visitor intelligence data.

#### Request Body

```json
{
  "query": "pricing",
  "filters": {
    "company": "acme.com",
    "role": "cto",
    "intent_min": 0.6,
    "date_from": "2024-01-01",
    "date_to": "2024-12-31"
  },
  "include": ["events", "role_inference", "company_data"],
  "sort_by": "relevance",
  "page": 1,
  "page_size": 50
}
```

#### Response

```json
{
  "data": [...],
  "meta": {
    "query": "pricing",
    "filters": {...},
    "total_count": 45,
    "page": 1,
    "page_size": 50,
    "total_pages": 1,
    "api_version": "1.0.0"
  }
}
```

### 8. Get Role Inference

**GET** `/roles/:session_id`

Returns detailed role inference analysis for a session.

#### Response

```json
{
  "data": {
    "session_id": "ses_abc123",
    "primary_role": "cto",
    "confidence": 0.78,
    "secondary_roles": ["vp_engineering", "technical_decision_maker"],
    "behavioral_signals": [
      "viewed_technical_documentation",
      "checked_api_reference",
      "examined_architecture_diagrams"
    ],
    "role_indicators": {
      "technical_depth": 0.9,
      "decision_authority": 0.7,
      "budget_interest": 0.6
    },
    "recommendations": []
  },
  "meta": {
    "api_version": "1.0.0",
    "inference_version": "2.0",
    "model": "behavioral_pattern_v2"
  }
}
```

### 9. Get Intent Analysis

**GET** `/intent/:session_id`

Returns detailed intent analysis for a session.

#### Response

```json
{
  "data": {
    "overall_score": 0.85,
    "intent_level": "hot",
    "signals": {
      "content_depth": 0.9,
      "engagement_intensity": 0.8,
      "conversion_proximity": 0.75,
      "research_behavior": 0.7,
      "comparison_behavior": 0.6
    },
    "buying_stage": "decision",
    "next_best_actions": [],
    "conversion_probability": 0.72
  },
  "meta": {
    "api_version": "1.0.0",
    "analysis_timestamp": "2024-01-15T10:30:00Z",
    "feature_count": 12
  }
}
```

### 10. Get Timing Patterns

**GET** `/timing/:session_id`

Returns timing pattern analysis for a session.

#### Response

```json
{
  "data": {
    "visit_time": {
      "hour": 10,
      "day_of_week": "Monday",
      "is_business_hours": true,
      "timezone_inferred": "America/Los_Angeles"
    },
    "engagement_patterns": {
      "total_duration_ms": 480000,
      "avg_time_per_page": 40000,
      "bounce_risk": 0.1,
      "engagement_velocity": 0.8
    },
    "urgency_signals": {
      "visit_frequency": "first_time",
      "return_visitor": false,
      "urgency_score": 0.6,
      "decision_timeline": "30-60 days"
    },
    "behavioral_insights": []
  },
  "meta": {
    "api_version": "1.0.0",
    "analysis_timestamp": "2024-01-15T10:30:00Z"
  }
}
```

### 11. Health Check

**GET** `/health`

Returns API health status and component availability.

#### Response

```json
{
  "status": "healthy",
  "api_version": "1.0.0",
  "components": {
    "database": "healthy",
    "cache": "healthy",
    "broadway_pipeline": "healthy",
    "ipinfo_client": "healthy",
    "role_engine": "operational",
    "intent_extractor": "operational",
    "timing_extractor": "operational"
  },
  "metrics": {
    "active_sessions": 42,
    "requests_per_minute": 234,
    "avg_response_time_ms": 45,
    "cache_hit_rate": 0.78
  },
  "timestamp": "2024-01-15T10:30:00Z"
}
```

## Error Responses

All endpoints use standard HTTP status codes and return error details in JSON:

```json
{
  "error": "Session not found",
  "session_id": "ses_invalid",
  "status": 404
}
```

### Status Codes

- `200 OK` - Request successful
- `400 Bad Request` - Invalid request parameters
- `401 Unauthorized` - Missing or invalid API key
- `404 Not Found` - Resource not found
- `429 Too Many Requests` - Rate limit exceeded
- `500 Internal Server Error` - Server error
- `503 Service Unavailable` - Service temporarily unavailable

## Rate Limiting

The API enforces rate limiting at 1000 requests per minute per API key. Rate limit information is included in response headers:

```
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 998
X-RateLimit-Reset: 1705315200
```

## Webhooks

Configure webhooks to receive real-time notifications for:

- High-intent visitor detection
- Company identification
- Role inference completion
- Conversion events

## SDK Support

Official SDKs are planned for:

- JavaScript/TypeScript
- Python
- Ruby
- Go
- PHP

## Support

For API support, contact:
- Email: api-support@prismatic.app
- Documentation: https://docs.prismatic.app/api/visitor-intelligence
- Status: https://status.prismatic.app

---

**API Version**: 1.0.0
**Last Updated**: 2024-12-15
**Issue**: #175 - Feature API endpoint for visitor intelligence

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
