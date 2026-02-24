# API Documentation

**Document**: API Documentation Overview
**Version**: 1.0.0
**Last Updated**: 2026-02-24
**API Version**: v1
**Base URL**: `https://api.prismatic-platform.com/v1`

## Overview

The Prismatic Platform provides comprehensive RESTful APIs for all platform capabilities. Our APIs are designed with developer experience in mind, featuring:

- **OpenAPI 3.0 Specifications** - Complete, machine-readable API documentation
- **Auto-Introspecting Architecture** - APIs automatically discover and expose platform capabilities
- **Interactive Documentation** - SwaggerUI for live API testing
- **SDKs and Libraries** - Official SDKs in multiple programming languages
- **Rate Limiting** - Fair usage policies with generous limits
- **Authentication** - Secure token-based authentication

## API Endpoints Overview

### Platform API (`localhost:4004`)

The main API gateway that automatically exposes all platform capabilities:

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/v1/health` | GET | Health check and status |
| `/api/v1/endpoints` | GET | List all available endpoints |
| `/api/v1/:app/:action` | GET/POST | Generic endpoint dispatch |
| `/api/openapi` | GET | OpenAPI 3.0 specification |
| `/api/swaggerui` | GET | Interactive API documentation |

### Web Platform (`localhost:4000`)

LiveView-based web interface with API endpoints:

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/osint/*` | POST | OSINT tool execution |
| `/api/agents/*` | GET/POST | Agent management |
| `/api/analytics/*` | GET | Analytics and reporting |
| `/api/cases/*` | GET/POST/PUT | Investigation case management |

## Core API Categories

### 1. OSINT API - [Full Documentation](osint/OSINT_API.md)

Execute intelligence gathering operations across 127+ tools.

**Quick Example:**
```bash
POST /api/v1/osint/shodan
{
  "query": "example.com"
}
```

### 2. Agent Management API - [Full Documentation](agents/AGENT_API.md)

Manage and interact with 530+ AI agents.

**Quick Example:**
```bash
GET /api/v1/agents
POST /api/v1/agents/intelligence-analyst/interact
```

### 3. Analytics API - [Full Documentation](analytics/ANALYTICS_API.md)

Access platform analytics and reporting capabilities.

**Quick Example:**
```bash
GET /api/v1/analytics/investigations
GET /api/v1/analytics/performance
```

### 4. Storage API - [Full Documentation](storage/STORAGE_API.md)

Interact with the multi-adapter storage system.

**Quick Example:**
```bash
POST /api/v1/storage/entities
GET /api/v1/storage/search
```

## Authentication Methods

### API Key (Recommended)
```bash
curl -H "Authorization: Bearer ***REMOVED***" \
     https://api.prismatic-platform.com/v1/agents
```

### JWT Token
```bash
curl -H "Authorization: Bearer jwt-token" \
     https://api.prismatic-platform.com/v1/cases
```

### OAuth 2.0 (Enterprise)
```bash
curl -H "Authorization: Bearer ***REMOVED***" \
     https://api.prismatic-platform.com/v1/osint/shodan
```

## Quick Start Examples

### Python SDK
```python
from prismatic import PrismaticClient

client = PrismaticClient(api_key="***REMOVED***")
result = client.osint.execute("shodan", {"query": "example.com"})
```

### JavaScript SDK
```javascript
const client = new PrismaticClient({ apiKey: '***REMOVED***' });
const result = await client.osint.execute('shodan', { query: 'example.com' });
```

### cURL
```bash
curl -X POST https://api.prismatic-platform.com/v1/osint/shodan \
     -H "Authorization: Bearer ***REMOVED***" \
     -H "Content-Type: application/json" \
     -d '{"query": "example.com"}'
```

## Interactive Documentation

Access our live API documentation:

- **Local Development**: `http://localhost:4004/api/swaggerui`
- **Production**: `https://api.prismatic-platform.com/swaggerui`

## Rate Limiting

| Plan | Requests/Hour | Concurrent |
|------|---------------|------------|
| **Free** | 1,000 | 5 |
| **Professional** | 10,000 | 25 |
| **Enterprise** | 100,000 | 100 |

## Error Handling

Standard error format:
```json
{
  "error": "error_code",
  "message": "Human-readable description",
  "request_id": "req-123-456-789",
  "timestamp": "2026-02-24T10:30:00Z"
}
```

## Support

- **Documentation**: Complete API reference guides
- **SDKs**: Official libraries in Python, JavaScript, Go
- **Community**: GitHub discussions and Discord
- **Enterprise**: 24/7 professional support

---

## Detailed API Documentation

### Core APIs
- **[OSINT API](osint/OSINT_API.md)** - Intelligence gathering (127+ tools)
- **[Agent API](agents/AGENT_API.md)** - AI agent management (530+ agents)
- **[Analytics API](analytics/ANALYTICS_API.md)** - Platform analytics and reporting
- **[Storage API](storage/STORAGE_API.md)** - Multi-adapter storage system

### Security & Authentication
- **[Authentication Guide](AUTHENTICATION.md)** - Security and access control
- **[Rate Limiting](RATE_LIMITING.md)** - Usage limits and best practices
- **[Error Handling](ERROR_HANDLING.md)** - Error responses and handling

### Integration Resources
- **[Webhooks](WEBHOOKS.md)** - Event-driven integrations
- **[SDKs](SDKS.md)** - Official SDK documentation
- **[Postman Collection](POSTMAN.md)** - API testing collection

**Ready to start?** Check out the [Quick Start Guide](../quick-start/QUICK_START.md) or explore the [interactive documentation](http://localhost:4004/api/swaggerui).
