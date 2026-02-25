# API Endpoints Reference

**Generated**: 2026-02-24T10:45:00.000000Z
**Base URL**: http://localhost:4000/api/v1

## Authentication

All API endpoints require authentication using one of the following methods:

### Bearer Token
```bash
Authorization: Bearer ***REMOVED***
```

### API Key
```bash
Authorization: Bearer ***REMOVED***
```

## Core Endpoints

### Health Check

**GET** `/health`

Check API health and status.

```bash
curl -X GET http://localhost:4000/api/v1/health
```

**Response:**
```json
{
  "status": "healthy",
  "timestamp": "2026-02-24T10:30:00Z",
  "version": "1.0.0"
}
```

### OSINT Tools

**GET** `/osint/tools`

List all available OSINT tools.

```bash
curl -H "Authorization: Bearer ***REMOVED***" \
     http://localhost:4000/api/v1/osint/tools
```

**POST** `/osint/tools/{tool_slug}/execute`

Execute a specific OSINT tool.

```bash
curl -X POST http://localhost:4000/api/v1/osint/tools/shodan/execute \
     -H "Authorization: Bearer ***REMOVED***" \
     -H "Content-Type: application/json" \
     -d '{"query": "example.com"}'
```

### AI Agents

**GET** `/agents`

List all available AI agents.

```bash
curl -H "Authorization: Bearer ***REMOVED***" \
     http://localhost:4000/api/v1/agents
```

**POST** `/agents/{agent_id}/interact`

Interact with a specific AI agent.

```bash
curl -X POST http://localhost:4000/api/v1/agents/intelligence-analyst/interact \
     -H "Authorization: Bearer ***REMOVED***" \
     -H "Content-Type: application/json" \
     -d '{"message": "Analyze example.com"}'
```

## Error Responses

All endpoints return errors in the following format:

```json
{
  "error": "error_code",
  "message": "Human-readable error description",
  "details": {},
  "request_id": "req-123-456-789",
  "timestamp": "2026-02-24T10:30:00Z"
}
```

## Rate Limits

| Plan | Requests/Hour | Concurrent |
|------|---------------|------------|
| Free | 1,000 | 5 |
| Pro | 10,000 | 25 |
| Enterprise | 100,000 | 100 |

Rate limit headers are included in all responses:

```
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 999
X-RateLimit-Reset: 1640995200
```

---

For complete API documentation, see the [OpenAPI specification](openapi.yaml).