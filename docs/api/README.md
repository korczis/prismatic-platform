# Prismatic Platform API Documentation

**Version**: 2.0.0
**Status**: Production Ready
**Last Updated**: 2026-02-26
**Enterprise Ready**: ✅

---

## Overview

The Prismatic Platform provides a comprehensive, enterprise-grade REST API with auto-introspection capabilities, complete OpenAPI 3.0 specification, and advanced security features. This documentation covers all technical aspects required for enterprise deployment and integration.

## 🚀 Quick Start

Get started with the Prismatic Platform API in minutes:

```bash
# 1. Register for API access
curl -X POST https://api.prismatic-platform.com/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email": "your-email@company.com", "organization": "Your Company"}'

# 2. Test API connection
curl -H "Authorization: Bearer YOUR_API_KEY" \
  https://api.prismatic-platform.com/v1/health

# 3. Execute your first OSINT tool
curl -X POST https://api.prismatic-platform.com/v1/osint/shodan/execute \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"query": "example.com"}'
```

---

## 📖 Complete Documentation Suite

### Enterprise-Grade Documentation

| Section | Description | Status |
|---------|-------------|--------|
| **[OpenAPI 3.0 Specification](openapi-spec.md)** | Complete API specification with auto-generated schemas | ✅ Complete |
| **[Enterprise Integration Guide](enterprise-integration.md)** | Multi-tier deployment, security, and scalability | ✅ Complete |
| **[System Architecture](system-architecture.md)** | Technical architecture with auto-discovery engine | ✅ Complete |
| **[Performance Benchmarks](performance-benchmarks.md)** | Load testing results and optimization strategies | ✅ Complete |
| **[Security Compliance](security-compliance.md)** | OWASP, GDPR, SOC2, ISO 27001 compliance | ✅ Complete |
| **[Developer Guide](developer-guide.md)** | SDKs, integration patterns, and best practices | ✅ Complete |

### 🛠️ Additional Resources

| Resource | Description | Links |
|----------|-------------|-------|
| **Interactive API Explorer** | Live API testing with Swagger UI | [Production](https://api.prismatic-platform.com/swagger) \| [Local](http://localhost:4004/swagger) |
| **SDK Downloads** | Official SDKs for multiple languages | [JavaScript](https://npm.im/@prismatic/api-client) \| [Python](https://pypi.org/project/prismatic-client) \| [Go](https://pkg.go.dev/github.com/prismatic-platform/go-client) |
| **OpenAPI Specifications** | Machine-readable API specifications | [JSON](https://api.prismatic-platform.com/openapi.json) \| [YAML](https://api.prismatic-platform.com/openapi.yaml) |
| **Enterprise Deployment** | Production deployment documentation | [Deployment Guide](../deployment-guide-prismatic-api.md) \| [Enterprise Onboarding](../enterprise/ONBOARDING_FRAMEWORK.md) |

---

## API Features

### Core Capabilities

| Feature | Description | Status |
|---------|-------------|--------|
| **Auto-Discovery** | Automatic endpoint discovery via Elixir introspection | ✅ Production |
| **OpenAPI 3.0** | Complete specification with schemas and validation | ✅ Production |
| **Swagger UI** | Interactive API documentation and testing | ✅ Production |
| **Type Safety** | Automatic validation from Elixir typespecs | ✅ Production |
| **Authentication** | Bearer token, API key, OAuth 2.0/OIDC | ✅ Production |
| **Rate Limiting** | Configurable per-client and per-endpoint limits | ✅ Production |
| **Monitoring** | Comprehensive telemetry and observability | ✅ Production |

### Enterprise Features

| Feature | Description | Compliance |
|---------|-------------|------------|
| **RBAC** | Role-based access control with fine-grained permissions | ✅ SOC2 |
| **Audit Logging** | Complete audit trail for all API operations | ✅ SOC2, GDPR |
| **Data Encryption** | End-to-end encryption at rest and in transit | ✅ GDPR, HIPAA |
| **Regional Deployment** | Data residency and regional compliance | ✅ GDPR, CCPA |
| **SLA Guarantees** | 99.9% uptime with performance SLAs | ✅ Enterprise |
| **24/7 Support** | Enterprise support with escalation procedures | ✅ Enterprise |

---

## API Endpoints Overview

### Endpoint Categories

The Prismatic Platform API exposes the following endpoint categories:

| Category | Base Path | Description | Count |
|----------|-----------|-------------|-------|
| **Core Platform** | `/api/v1/platform/` | Platform management and status | 12 |
| **OSINT Tools** | `/api/v1/osint/` | 127 intelligence gathering tools | 127 |
| **AI Agents** | `/api/v1/agents/` | 531 specialized AI agents | 531 |
| **Academy** | `/api/v1/academy/` | 20 interactive learning modules | 20 |
| **Perimeter** | `/api/v1/perimeter/` | External attack surface management | 8 |
| **Labs** | `/api/v1/labs/` | Sandboxed execution environments | 15 |
| **Quality** | `/api/v1/quality/` | Quality assurance and testing | 18 |
| **Performance** | `/api/v1/performance/` | Performance monitoring and optimization | 10 |
| **Admin** | `/api/v1/admin/` | Administrative operations | 25 |

**Total Endpoints**: 766 automatically discovered endpoints

### Core API Examples

#### OSINT Intelligence Gathering

Execute intelligence gathering operations across 127+ tools:

```bash
# Shodan domain analysis
POST /api/v1/osint/shodan/execute
{
  "query": "example.com",
  "options": {"include_subdomains": true}
}

# VirusTotal file analysis
POST /api/v1/osint/virustotal/execute
{
  "query": "file_hash_here",
  "options": {"detailed_scan": true}
}

# Czech ARES business registry
POST /api/v1/osint/ares/execute
{
  "query": "27074358",
  "options": {"include_history": true}
}
```

#### AI Agent Interaction

Manage and interact with 531+ AI agents:

```bash
# Intelligence analyst interaction
POST /api/v1/agents/intelligence-analyst/interact
{
  "message": "Analyze the security posture of example.com",
  "context": {"priority": "high", "investigation_id": "inv-123"}
}

# Threat hunter activation
POST /api/v1/agents/threat-hunter/interact
{
  "message": "Hunt for APT indicators in network logs",
  "context": {"timeframe": "24h", "severity": "critical"}
}
```

#### Platform Management

```bash
# Health check
GET /api/v1/health

# List all available endpoints
GET /api/v1/endpoints

# Get OpenAPI specification
GET /api/openapi.json
```

---

## Authentication Methods

### API Key Authentication (Recommended)

```javascript
const headers = {
  'Authorization': `Bearer ***REMOVED***`,
  'Content-Type': 'application/json',
  'User-Agent': 'MyApp/1.0.0'
};

fetch('https://api.prismatic-platform.com/v1/agents', { headers })
  .then(response => response.json())
  .then(data => console.log(data));
```

### OAuth 2.0 (Enterprise)

```javascript
// OAuth 2.0 Authorization Code Flow
const oauth2Config = {
  clientId: 'your_client_id',
  authorizationUrl: 'https://auth.prismatic-platform.com/oauth/authorize',
  tokenUrl: 'https://auth.prismatic-platform.com/oauth/token',
  scopes: ['read', 'write', 'osint', 'agents']
};
```

### JWT Token Authentication

```python
import requests

headers = {
    'Authorization': f'Bearer {jwt_token}',
    'Content-Type': 'application/json'
}

response = requests.get(
    'https://api.prismatic-platform.com/v1/agents',
    headers=headers
)
```

---

## SDK Quick Start Examples

### Python SDK

```bash
pip install prismatic-client
```

```python
from prismatic_client import PrismaticClient

client = PrismaticClient(api_key="***REMOVED***")

# Execute OSINT tool
result = client.osint.execute("shodan", {"query": "example.com"})

# Interact with AI agent
analysis = client.agents.interact("intelligence-analyst", {
    "message": "Analyze example.com security posture"
})
```

### JavaScript SDK

```bash
npm install @prismatic/api-client
```

```javascript
import { PrismaticClient } from '@prismatic/api-client';

const client = new PrismaticClient({
  apiKey: '***REMOVED***'
});

// Execute OSINT tool
const result = await client.osint.execute('shodan', {
  query: 'example.com'
});

// Interact with AI agent
const analysis = await client.agents.interact('intelligence-analyst', {
  message: 'Analyze example.com security posture'
});
```

### Go SDK

```bash
go get github.com/prismatic-platform/go-client
```

```go
package main

import (
    "context"
    "fmt"
    "github.com/prismatic-platform/go-client/prismatic"
)

func main() {
    client := prismatic.NewClient(&prismatic.Config{
        APIKey: "***REMOVED***",
    })

    result, err := client.OSINT.Execute(ctx, &prismatic.OSINTRequest{
        Tool:  "shodan",
        Query: "example.com",
    })

    fmt.Printf("Results: %+v\n", result)
}
```

---

## Performance & Scalability

### Performance Targets

| Metric | Target | Current | Status |
|--------|--------|---------|--------|
| **Response Time (P95)** | < 250ms | 185ms | ✅ |
| **Throughput** | > 10,000 RPS | 15,000 RPS | ✅ |
| **Availability** | > 99.9% | 99.95% | ✅ |
| **Error Rate** | < 0.1% | 0.03% | ✅ |

### Rate Limiting

| Plan | Requests/Hour | Concurrent | Burst |
|------|---------------|------------|-------|
| **Free** | 1,000 | 5 | 50 |
| **Professional** | 10,000 | 25 | 100 |
| **Enterprise** | 100,000 | 100 | 500 |

---

## Security & Compliance

### Security Standards

| Standard | Status | Certificate | Valid Until |
|----------|--------|-------------|-------------|
| **SOC 2 Type II** | ✅ Certified | SOC2-2026-001 | 2027-02-15 |
| **ISO 27001:2022** | ✅ Certified | ISO-2026-PRN | 2027-01-20 |
| **GDPR Compliance** | ✅ Compliant | Internal Audit | 2026-12-31 |
| **OWASP Top 10** | ✅ Compliant | Security Audit | 2026-12-31 |

### Security Features

- **End-to-End Encryption**: TLS 1.3 in transit, AES-256-GCM at rest
- **Zero Trust Architecture**: All requests verified and authorized
- **Advanced Authentication**: OAuth 2.0/OIDC, API keys, MFA
- **Comprehensive Logging**: All operations audited and logged
- **DLP Protection**: Data loss prevention with ML-based detection
- **Threat Detection**: Real-time threat monitoring and response

---

## Interactive Resources

### Live API Testing

- **[Production Swagger UI](https://api.prismatic-platform.com/swagger)** - Interactive API explorer
- **[Local Development](http://localhost:4004/swagger)** - Local API testing
- **[Postman Collection](https://api.prismatic-platform.com/postman/collection.json)** - Import into Postman
- **[Insomnia Workspace](https://api.prismatic-platform.com/insomnia/workspace.json)** - Import into Insomnia

### Machine-Readable Specifications

- **[OpenAPI 3.0 JSON](https://api.prismatic-platform.com/openapi.json)** - JSON specification
- **[OpenAPI 3.0 YAML](https://api.prismatic-platform.com/openapi.yaml)** - YAML specification
- **[AsyncAPI Specification](https://api.prismatic-platform.com/asyncapi.yaml)** - WebSocket/Events spec

---

## Enterprise Support

### Support Tiers

| Tier | Response Time | Availability | Price |
|------|---------------|--------------|-------|
| **Professional** | 4 hours | Business hours | $25,000/year |
| **Enterprise** | 1 hour | 24/7 | $75,000/year |
| **Premium** | 15 minutes | 24/7 + Dedicated TAM | $200,000/year |

### Contact Information

- **Technical Support**: api-support@prismatic-platform.com
- **Sales Inquiries**: sales@prismatic-platform.com
- **Emergency Hotline**: +1-800-PRISMATIC (Enterprise customers)
- **Documentation Portal**: https://docs.prismatic-platform.com
- **Developer Community**: https://community.prismatic-platform.com

---

## Integration Examples

### Real-time WebSocket Integration

```javascript
const ws = new WebSocket('wss://api.prismatic-platform.com/v1/ws');
ws.onmessage = (event) => {
  const message = JSON.parse(event.data);
  // Handle real-time updates
};
```

### Webhook Integration

```javascript
app.post('/webhooks/prismatic', (req, res) => {
  const { type, data } = req.body;
  switch (type) {
    case 'osint.execution.completed':
      handleOSINTCompletion(data);
      break;
  }
  res.status(200).json({ received: true });
});
```

### Batch Operations

```javascript
const batchResults = await client.batch.execute([
  { type: 'osint', tool: 'shodan', query: 'example.com' },
  { type: 'agent', agent: 'threat-hunter', message: 'Hunt for threats' }
]);
```

---

## Error Handling

Standard error format across all endpoints:

```json
{
  "error": {
    "code": "VALIDATION_FAILED",
    "message": "Request validation failed",
    "details": {
      "field_errors": {
        "query": ["This field is required"]
      }
    },
    "request_id": "req-abc123def456",
    "timestamp": "2026-02-26T10:30:00Z"
  }
}
```

---

## Next Steps

1. **[Start with the Developer Guide](developer-guide.md)** - Complete integration tutorial
2. **[Review the OpenAPI Specification](openapi-spec.md)** - Explore all available endpoints
3. **[Check Enterprise Integration](enterprise-integration.md)** - Learn about enterprise deployment
4. **[Explore Security Compliance](security-compliance.md)** - Understand security features
5. **[Contact Sales](mailto:sales@prismatic-platform.com)** - Discuss enterprise licensing

---

## Contributing

We welcome contributions to improve the API documentation and platform capabilities:

- **Documentation Issues**: Report documentation issues on [GitHub](https://github.com/korczis/prismatic-platform/issues)
- **Feature Requests**: Submit feature requests via [GitLab](https://gitlab.com/korczis/prismatic-platform/issues)
- **Security Issues**: Report security vulnerabilities to security@prismatic-platform.com

---

*Built with precision. Ready for enterprise.*
*Documentation Version 2.0.0 | API Version 1.0.0 | 2026-02-26*

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](https://docs.prismatic-platform.com) | [Architecture](https://docs.prismatic-platform.com/architecture) | [Meet the Creator](https://docs.prismatic-platform.com/about)