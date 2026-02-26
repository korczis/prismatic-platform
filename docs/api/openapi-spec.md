# OpenAPI 3.0 Specification

**Version**: 3.0.0
**API Version**: 1.0.0
**Last Updated**: 2026-02-26
**Enterprise Ready**: ✅

---

## Overview

The Prismatic Platform provides a comprehensive OpenAPI 3.0 specification that is automatically generated from Elixir typespecs and module documentation. This specification serves as the single source of truth for all API operations, schemas, and authentication methods.

## Specification Access Points

### Live Specification URLs

| Environment | OpenAPI JSON | OpenAPI YAML | Swagger UI |
|-------------|--------------|-------------|------------|
| **Production** | https://api.prismatic-platform.com/openapi.json | https://api.prismatic-platform.com/openapi.yaml | https://api.prismatic-platform.com/swagger |
| **Staging** | https://staging-api.prismatic-platform.com/openapi.json | https://staging-api.prismatic-platform.com/openapi.yaml | https://staging-api.prismatic-platform.com/swagger |
| **Local** | http://localhost:4004/api/openapi.json | http://localhost:4004/api/openapi.yaml | http://localhost:4004/swagger |

### Download Specifications

```bash
# Download production specification
curl -O https://api.prismatic-platform.com/openapi.json
curl -O https://api.prismatic-platform.com/openapi.yaml

# Validate specification
swagger-codegen validate -i openapi.json
```

---

## Specification Overview

### API Information

```yaml
openapi: 3.0.3
info:
  title: Prismatic Platform API
  version: 1.0.0
  description: |
    Enterprise-grade REST API for the Prismatic Platform providing comprehensive
    intelligence gathering, AI agent management, and security analysis capabilities.

    ## Features
    - Auto-discovery of 766+ endpoints
    - Type-safe requests and responses
    - Comprehensive security controls
    - Real-time monitoring and telemetry
    - Multi-tenant architecture

  contact:
    name: Prismatic Platform Support
    url: https://docs.prismatic-platform.com
    email: api-support@prismatic-platform.com
  license:
    name: GitHub Limited License
    url: https://github.com/korczis/prismatic-platform/blob/main/LICENSE
  termsOfService: https://prismatic-platform.com/terms

servers:
  - url: https://api.prismatic-platform.com/v1
    description: Production API Server
  - url: https://staging-api.prismatic-platform.com/v1
    description: Staging API Server
  - url: http://localhost:4004/api/v1
    description: Local Development Server
```

### Authentication Schemes

```yaml
components:
  securitySchemes:
    ApiKeyAuth:
      type: apiKey
      in: header
      name: Authorization
      description: API Key authentication using Bearer token

    OAuth2:
      type: oauth2
      description: OAuth 2.0 authentication for enterprise customers
      flows:
        authorizationCode:
          authorizationUrl: https://auth.prismatic-platform.com/oauth/authorize
          tokenUrl: https://auth.prismatic-platform.com/oauth/token
          scopes:
            read: Read access to resources
            write: Write access to resources
            admin: Administrative access
            osint: OSINT tool execution
            agents: AI agent interaction

    OpenIdConnect:
      type: openIdConnect
      openIdConnectUrl: https://auth.prismatic-platform.com/.well-known/openid-configuration
      description: OpenID Connect for enterprise SSO integration

security:
  - ApiKeyAuth: []
  - OAuth2: [read, write]
  - OpenIdConnect: []
```

---

## Auto-Generated Endpoints

### Endpoint Categories

The OpenAPI specification includes all automatically discovered endpoints across the platform:

| Category | Endpoints | Auto-Generated | Status |
|----------|-----------|----------------|--------|
| **Core Platform** | 12 | ✅ | Production |
| **OSINT Tools** | 127 | ✅ | Production |
| **AI Agents** | 531 | ✅ | Production |
| **Academy Modules** | 20 | ✅ | Production |
| **Perimeter EASM** | 8 | ✅ | Production |
| **Labs Environment** | 15 | ✅ | Production |
| **Quality Assurance** | 18 | ✅ | Production |
| **Performance Monitoring** | 10 | ✅ | Production |
| **Administrative** | 25 | ✅ | Production |

**Total**: 766 automatically documented endpoints

### Schema Generation

All schemas are automatically generated from Elixir typespecs:

```yaml
# Example: OSINT Tool Execution Request
components:
  schemas:
    OSINTExecutionRequest:
      type: object
      required: [query]
      properties:
        query:
          type: string
          description: Search query or target identifier
          example: "example.com"
          minLength: 1
          maxLength: 1000
        options:
          type: object
          description: Tool-specific options
          additionalProperties: true
        timeout:
          type: integer
          description: Execution timeout in milliseconds
          default: 30000
          minimum: 1000
          maximum: 300000
        format:
          type: string
          enum: [json, xml, csv]
          default: json
          description: Response format preference

    OSINTExecutionResponse:
      type: object
      required: [status, data, metadata]
      properties:
        status:
          type: string
          enum: [success, error, timeout]
          description: Execution status
        data:
          type: object
          description: Tool execution results
        metadata:
          $ref: '#/components/schemas/ExecutionMetadata'
        errors:
          type: array
          items:
            $ref: '#/components/schemas/ErrorDetail'

    ExecutionMetadata:
      type: object
      required: [execution_time, tool_version]
      properties:
        execution_time:
          type: integer
          description: Execution time in milliseconds
        tool_version:
          type: string
          description: Tool version used
        rate_limit_remaining:
          type: integer
          description: Remaining API calls
        request_id:
          type: string
          format: uuid
          description: Unique request identifier
```

---

## Advanced Features

### Request/Response Validation

All requests and responses are automatically validated against the OpenAPI schema:

```yaml
# Validation example for agent interaction
paths:
  /agents/{agent_id}/interact:
    post:
      summary: Interact with AI Agent
      parameters:
        - name: agent_id
          in: path
          required: true
          schema:
            type: string
            pattern: '^[a-z0-9-]+$'
            example: intelligence-analyst
      requestBody:
        required: true
        content:
          application/json:
            schema:
              $ref: '#/components/schemas/AgentInteractionRequest'
            examples:
              analysis_request:
                summary: Intelligence Analysis Request
                value:
                  message: "Analyze the security posture of example.com"
                  context:
                    investigation_id: "inv-123"
                    priority: "high"
      responses:
        '200':
          description: Agent interaction successful
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/AgentInteractionResponse'
        '400':
          $ref: '#/components/responses/BadRequest'
        '401':
          $ref: '#/components/responses/Unauthorized'
        '429':
          $ref: '#/components/responses/RateLimitExceeded'
```

### Error Response Standards

Standardized error responses across all endpoints:

```yaml
components:
  responses:
    BadRequest:
      description: Invalid request parameters
      content:
        application/json:
          schema:
            $ref: '#/components/schemas/ErrorResponse'
          example:
            error: "validation_failed"
            message: "Request validation failed"
            details:
              field_errors:
                query: "Field is required"
            request_id: "req-abc123"
            timestamp: "2026-02-26T10:30:00Z"

    Unauthorized:
      description: Authentication required or failed
      content:
        application/json:
          schema:
            $ref: '#/components/schemas/ErrorResponse'
          example:
            error: "unauthorized"
            message: "Valid API key required"
            request_id: "req-def456"
            timestamp: "2026-02-26T10:30:00Z"

    RateLimitExceeded:
      description: Rate limit exceeded
      headers:
        X-RateLimit-Limit:
          description: Total rate limit
          schema:
            type: integer
        X-RateLimit-Remaining:
          description: Remaining requests
          schema:
            type: integer
        X-RateLimit-Reset:
          description: Rate limit reset time (Unix timestamp)
          schema:
            type: integer
      content:
        application/json:
          schema:
            $ref: '#/components/schemas/ErrorResponse'
```

---

## Code Generation Support

### Supported Languages

The OpenAPI specification supports code generation for multiple programming languages:

| Language | Generator | Status | SDK Available |
|----------|-----------|--------|---------------|
| **Python** | openapi-generator | ✅ | ✅ Official |
| **JavaScript/TypeScript** | openapi-generator | ✅ | ✅ Official |
| **Go** | openapi-generator | ✅ | ✅ Official |
| **Java** | openapi-generator | ✅ | 🚧 Community |
| **C#** | openapi-generator | ✅ | 🚧 Community |
| **PHP** | openapi-generator | ✅ | 🚧 Community |
| **Ruby** | openapi-generator | ✅ | 🚧 Community |
| **Rust** | openapi-generator | ✅ | 🚧 Community |

### Client Generation Examples

```bash
# Generate Python client
openapi-generator generate \
  -i https://api.prismatic-platform.com/openapi.json \
  -g python \
  -o ./prismatic-python-client \
  --additional-properties=packageName=prismatic_client

# Generate TypeScript client
openapi-generator generate \
  -i https://api.prismatic-platform.com/openapi.json \
  -g typescript-fetch \
  -o ./prismatic-ts-client \
  --additional-properties=npmName=@prismatic/api-client

# Generate Go client
openapi-generator generate \
  -i https://api.prismatic-platform.com/openapi.json \
  -g go \
  -o ./prismatic-go-client \
  --additional-properties=packageName=prismatic
```

---

## Validation and Testing

### Specification Validation

```bash
# Validate OpenAPI specification
swagger-codegen validate -i openapi.json

# Lint specification
spectral lint openapi.yaml

# Test specification completeness
newman run prismatic-api-tests.postman_collection.json
```

### Automated Testing

The specification includes comprehensive test examples:

```yaml
# Test case examples in OpenAPI
components:
  examples:
    successful_osint_execution:
      summary: Successful OSINT Tool Execution
      value:
        status: success
        data:
          results: [...]
          count: 15
        metadata:
          execution_time: 2340
          tool_version: "1.2.3"

    rate_limit_error:
      summary: Rate Limit Exceeded
      value:
        error: "rate_limit_exceeded"
        message: "API rate limit exceeded. Retry after 60 seconds."
        request_id: "req-xyz789"
        timestamp: "2026-02-26T10:30:00Z"
```

---

## Version Management

### API Versioning Strategy

| Version | Status | Deprecation | End of Life |
|---------|--------|-------------|-------------|
| **v1.0** | Current | - | - |
| **v1.1** | Development | - | - |
| **v2.0** | Planned | - | - |

### Version Headers

```yaml
# Version negotiation
headers:
  API-Version:
    description: Requested API version
    schema:
      type: string
      default: "1.0"
      example: "1.0"
  X-API-Version:
    description: Actual API version served
    schema:
      type: string
      example: "1.0"
```

---

## Enterprise Features

### Multi-Tenant Support

```yaml
# Tenant isolation
components:
  parameters:
    TenantId:
      name: X-Tenant-ID
      in: header
      description: Tenant identifier for multi-tenant deployments
      schema:
        type: string
        format: uuid
      example: "550e8400-e29b-41d4-a716-446655440000"
```

### Audit Logging

```yaml
# Audit headers
components:
  parameters:
    AuditContext:
      name: X-Audit-Context
      in: header
      description: Additional audit context
      schema:
        type: object
        properties:
          user_id:
            type: string
          session_id:
            type: string
          client_ip:
            type: string
```

---

## Integration Examples

### Postman Collection

Download the complete Postman collection:
- [Production Collection](https://api.prismatic-platform.com/postman/collection.json)
- [Staging Collection](https://staging-api.prismatic-platform.com/postman/collection.json)

### Insomnia Workspace

Import the Insomnia workspace:
- [Production Workspace](https://api.prismatic-platform.com/insomnia/workspace.json)

---

## Support and Resources

### Documentation Resources

- **[Interactive API Explorer](https://api.prismatic-platform.com/swagger)** - Live API testing
- **[API Reference Guide](API_REFERENCE.md)** - Detailed endpoint documentation
- **[SDK Documentation](../sdks/)** - Official SDK guides
- **[Integration Examples](../integration/)** - Sample implementations

### Technical Support

- **Email**: api-support@prismatic-platform.com
- **Documentation**: https://docs.prismatic-platform.com
- **Community**: https://community.prismatic-platform.com
- **Emergency**: +1-800-PRISMATIC (Enterprise customers)

---

*Enterprise-grade OpenAPI specification with automatic type safety and validation.*
*Specification Version 3.0.0 | API Version 1.0.0 | 2026-02-26*

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)