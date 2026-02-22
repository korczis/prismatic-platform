# SPARKLINE API Documentation

## Overview

SPARKLINE provides a production-ready epistemic content analysis API that evaluates social media content for viral potential and engagement quality. The API uses the CORE engine exclusively for all analysis.

- **CORE Engine**: Full epistemic analysis with Monte Carlo simulations, platform gates, and counterfactual scenarios (~8s processing)
- **No Mode Switching**: All requests use CORE - there are no mode parameters or fallback options
- **Internal Baseline**: LITE exists only internally for validation (not exposed via API)

## Authentication

All API endpoints (except health checks) require authentication via API key.

### Getting an API Key

1. Run database setup: `mix ecto.setup`
2. Generate test key: `mix run priv/repo/seeds.exs`
3. The API key will be displayed and saved to `.test_api_key`

### Using the API Key

Include the API key in the `Authorization` header:

```bash
curl -H "Authorization: Bearer ***REMOVED***" \
  http://localhost:4000/api/v1/analyze
```

## Endpoints

### POST /api/v1/analyze

Main analysis endpoint for content evaluation using CORE engine.

**Request:**
```json
{
  "content": "Your social media content here",
  "platform": "x"  // Options: x, instagram, tiktok, linkedin, facebook, threads
  // Note: No mode field - always uses CORE engine
}
```

**Response (202 Accepted):**
```json
{
  "data": {
    "id": "uuid",
    "status": "pending",
    "platform": "x",
    "input": {
      "type": "text",
      "content": "Your content...",
      "character_count": 150,
      "word_count": 25
    },
    "created_at": "2024-01-01T00:00:00Z",
    "engine": "core"  // Always CORE - informational only
  }
}
```

### GET /api/v1/analyses/:id

Retrieve analysis results.

**Response (200 OK):**
```json
{
  "data": {
    "id": "uuid",
    "status": "completed",
    "result": {
      "confidence_score": 0.75,
      "viral_potential": 0.65,
      "engine": "core",
      "top_signals": [
        {
          "type": "positive",
          "confidence": 0.8,
          "description": "Strong emotional hook"
        }
      ],
      "recommendations": {
        "platform": "x",
        "optimization_suggestions": [
          "Add an image for 30-50% more engagement",
          "Post during peak hours (9-10am or 7-9pm)"
        ],
        "predicted_performance": {
          "score": 0.72,
          "level": "good",
          "expected_reach": "Above average"
        }
      },
      "epistemic_analysis": {
        "confidence": 0.75,
        "uncertainty": 0.25,
        "signal_strength": "strong"
      }
    }
  }
}
```

### GET /api/v1/analyses

List all analyses for the workspace.

**Query Parameters:**
- `page` (default: 1)
- `per_page` (default: 20, max: 100)

**Response:**
```json
{
  "data": [...],
  "metadata": {
    "page": 1,
    "per_page": 20,
    "total_pages": 5,
    "total_entries": 95
  }
}
```

### DELETE /api/v1/analyses/:id

Archive (soft delete) an analysis.

**Response:** 204 No Content

### POST /api/v1/analyses/:id/retry

Retry a failed analysis.

**Response:** 202 Accepted (returns updated analysis)

### GET /api/v1/analyses/stats

Get workspace analysis statistics.

**Response:**
```json
{
  "data": {
    "total_analyses": 100,
    "completed": 95,
    "failed": 3,
    "processing": 2,
    "average_processing_time_ms": 1250
  }
}
```

## Platform-Specific Features

### X (Twitter)
- Character limit: 280
- Optimal hashtags: 1-2
- Thread detection and suggestions
- Peak posting times analysis

### Instagram
- Character limit: 2200
- Optimal hashtags: 8-15
- Carousel recommendations
- Link-in-bio optimization

### TikTok
- Hook effectiveness (first 3 seconds)
- Trending sound detection
- Optimal video length suggestions

### LinkedIn
- Professional tone analysis
- B2B engagement optimization
- Industry-specific recommendations

## Rate Limiting

Default limits per API key:
- 60 requests per minute
- 1000 requests per hour

When rate limited, the API returns:
- Status: 429 Too Many Requests
- Header: `Retry-After: 60`

## Error Responses

### 400 Bad Request
```json
{
  "error": "Invalid analysis ID format"
}
```

### 401 Unauthorized
```json
{
  "error": "Invalid API key"
}
```

### 404 Not Found
```json
{
  "error": "Analysis not found"
}
```

### 429 Too Many Requests
```json
{
  "error": "Rate limit exceeded. Please try again later"
}
```

## Epistemic Framework

The analysis engine uses an epistemic framework that:

1. **Evidence Aggregation**: Collects signals from multiple sources
2. **Uncertainty Quantification**: Measures confidence in predictions
3. **Weak Signal Detection**: Identifies emerging patterns
4. **Platform Adaptation**: Customizes recommendations per platform

## Testing

### Quick Test

```bash
# 1. Setup and seed database
mix ecto.setup

# 2. Start the server
mix phx.server

# 3. Run test script (in another terminal)
./test_api.sh
```

### Manual Testing

```bash
# Get API key from .test_api_key
export API_KEY=$(cat .test_api_key)

# Test analysis (always uses CORE engine)
curl -X POST http://localhost:4000/api/v1/analyze \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Amazing new product launch! 🚀 #startup",
    "platform": "x"
  }' | jq .
```

## Environment Variables

For Pro mode with Claude integration:
```bash
export CLAUDE_API_KEY="your-claude-api-key"
```

## Performance Benchmarks

- **Lite Mode**: <100ms response time
- **Pro Mode**: <5s with Claude integration
- **Fallback**: Automatic Pro→Lite on Claude failure

## Implementation Status

✅ Complete:
- Core API endpoints
- Epistemic analysis engine
- Platform-specific adapters
- Weak signal detection
- Rate limiting
- Authentication via API keys
- Comprehensive test suite

🚧 TODO:
- User authentication endpoints
- Workspace management
- Billing integration
- WebSocket real-time updates
- Batch analysis endpoint
- Export functionality

## Architecture

```
┌─────────────────┐
│   API Layer     │
│  (Controllers)  │
└────────┬────────┘
         │
┌────────▼────────┐
│ Analysis Engine │
│  (Epistemic)    │
└────────┬────────┘
         │
    ┌────┴────┐
    │         │
┌───▼───┐ ┌──▼────┐
│  Lite │ │  Pro  │
│ Engine│ │(Claude)│
└───────┘ └───────┘

Platform Adapters:
├── X/Twitter
├── Instagram
├── TikTok
├── LinkedIn
└── Facebook
```

## Contact

For API access or questions, please contact the SPARKLINE team.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
