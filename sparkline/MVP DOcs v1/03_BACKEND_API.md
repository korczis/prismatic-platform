# Sparkline Backend API Documentation

## Overview

The Sparkline API provides vision analysis services through RESTful endpoints. The API is versioned and uses both JWT authentication for user endpoints and API key authentication for service endpoints.

**Base URL**: `https://api.sparkline.com` (production)
**Staging URL**: `https://api-staging.sparkline.com`
**Local URL**: `http://localhost:4002`

## Authentication

### JWT Authentication

Used for user-facing endpoints. Tokens expire after 24 hours.

**Location**: `lib/sparkline_web/plugs/jwt_auth_with_cors.ex`

```bash
# Header format
Authorization: Bearer ***REMOVED***
```

### API Key Authentication

Used for service endpoints. Keys start with `sk_` prefix.

**Location**: `lib/sparkline_web/plugs/api_auth.ex` (lines 126-177)

```bash
# Multiple header formats supported:
Authorization: Bearer sk_YOUR_KEY
Authorization: ApiKey sk_YOUR_KEY
X-API-Key: sk_YOUR_KEY
```

### Development Bypass

In development only, set `SPARKLINE_DEV_BYPASS_AUTH=true` to bypass authentication.

## API Endpoints

### Health & Status

#### GET /health
**Auth Required**: No
**Location**: `lib/sparkline_web/controllers/health_controller.ex`

```bash
curl https://api.sparkline.com/health
```

Response:
```json
{
  "status": "ok",
  "version": "1.0.0",
  "environment": "production"
}
```

#### GET /health/ready
**Auth Required**: No
Checks database connectivity and service readiness.

#### GET /health/metrics
**Auth Required**: No
Returns Prometheus-compatible metrics.

### Authentication Endpoints

**Location**: `lib/sparkline_web/controllers/api/v1/auth_controller.ex`

#### POST /api/v1/auth/register
**Auth Required**: No

```bash
curl -X POST https://api.sparkline.com/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "email": "user@example.com",
    "password": "SecurePassword123!",
    "first_name": "John",
    "last_name": "Doe"
  }'
```

Response:
```json
{
  "access_token": "***REMOVED***",
  "refresh_token": "refresh_token_here",
  "user": {
    "id": "uuid",
    "email": "user@example.com",
    "first_name": "John",
    "last_name": "Doe"
  }
}
```

#### POST /api/v1/auth/login
**Auth Required**: No

```bash
curl -X POST https://api.sparkline.com/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "user@example.com",
    "password": "SecurePassword123!"
  }'
```

#### POST /api/v1/auth/refresh
**Auth Required**: No
Exchange refresh token for new access token.

```bash
curl -X POST https://api.sparkline.com/api/v1/auth/refresh \
  -H "Content-Type: application/json" \
  -d '{
    "refresh_token": "your_refresh_token"
  }'
```

#### POST /api/v1/auth/logout
**Auth Required**: JWT

```bash
curl -X POST https://api.sparkline.com/api/v1/auth/logout \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

### Analysis Endpoints

**Location**: `lib/sparkline_web/controllers/api/v1/analysis_controller.ex`

#### POST /api/v1/analyze_jwt
**Auth Required**: JWT
**Pipeline**: `jwt_auth` (line 318 in router.ex)

```bash
curl -X POST https://api.sparkline.com/api/v1/analyze_jwt \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "image": "base64_encoded_image_data",
    "parameters": {
      "extraction_type": "structured",
      "include_ocr": true,
      "confidence_threshold": 0.8
    }
  }'
```

Response:
```json
{
  "id": "analysis_uuid",
  "status": "completed",
  "result": {
    "text_content": "Extracted text...",
    "structured_data": {},
    "confidence": 0.95
  },
  "metadata": {
    "processing_time_ms": 1234,
    "provider": "anthropic",
    "model": "claude-3-haiku-20240307"
  }
}
```

#### GET /api/v1/analyses/:id
**Auth Required**: JWT
Retrieve specific analysis result.

```bash
curl https://api.sparkline.com/api/v1/analyses/uuid \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

#### POST /api/v1/analyze
**Auth Required**: API Key
**Pipeline**: `api_auth` (line 388 in router.ex)

```bash
curl -X POST https://api.sparkline.com/api/v1/analyze \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{
    "image": "base64_encoded_image_data",
    "extraction_type": "text"
  }'
```

### User Management

**Location**: `lib/sparkline_web/controllers/api/v1/user_controller.ex`

#### GET /api/v1/me
**Auth Required**: JWT
**Pipeline**: `jwt_auth` (line 324 in router.ex)

```bash
curl https://api.sparkline.com/api/v1/me \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

#### PUT /api/v1/me
**Auth Required**: JWT
Update user profile.

```bash
curl -X PUT https://api.sparkline.com/api/v1/me \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "first_name": "Jane",
    "last_name": "Smith"
  }'
```

#### PUT /api/v1/me/password
**Auth Required**: JWT
Change password.

```bash
curl -X PUT https://api.sparkline.com/api/v1/me/password \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "current_password": "OldPassword123!",
    "new_password": "NewPassword456!"
  }'
```

### Workspace Management

**Location**: `lib/sparkline_web/controllers/api/v1/workspace_controller.ex`
**Pipeline**: `jwt_auth_with_workspace` (lines 335-344 in router.ex)

#### GET /api/v1/workspaces
**Auth Required**: JWT + Workspace

```bash
curl https://api.sparkline.com/api/v1/workspaces \
  -H "Authorization: Bearer YOUR_JWT_TOKEN"
```

#### POST /api/v1/workspaces
**Auth Required**: JWT + Workspace
Create new workspace.

```bash
curl -X POST https://api.sparkline.com/api/v1/workspaces \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "My Workspace",
    "description": "Workspace for my team"
  }'
```

### API Key Management

**Location**: `lib/sparkline_web/controllers/api/v1/api_key_controller.ex`

#### POST /api/v1/sparkline_api_key
**Auth Required**: JWT + Workspace
**Pipeline**: Line 339 in router.ex
Simplified API key provisioning for Lovable integration.

```bash
curl -X POST https://api.sparkline.com/api/v1/sparkline_api_key \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Production Key",
    "permissions": ["analyze"]
  }'
```

Response:
```json
{
  "api_key": "***REMOVED***",
  "name": "Production Key",
  "created_at": "2024-01-21T10:00:00Z"
}
```

### Webhooks

**Location**: `lib/sparkline_web/controllers/webhook_controller.ex`
**Pipeline**: `webhook` (lines 172-180 in router.ex)

#### POST /webhooks/dodo
**Auth Required**: Signature verification
Dodo payment webhook endpoint.

#### POST /api/v1/billing/webhooks/dodo
**Auth Required**: Signature verification
**Location**: Line 186 in router.ex
Billing-specific webhook handler.

#### POST /api/v1/credits/webhooks/credits
**Auth Required**: Signature verification
**Location**: Line 193 in router.ex
Credits system webhook handler.

### Staging-Only Endpoints

#### GET /api/v1/staging/mint_token
**Auth Required**: No (environment-restricted)
**Location**: `lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex`
**Pipeline**: Line 313 in router.ex

Generate test JWT tokens in staging environment only.

```bash
curl https://api-staging.sparkline.com/api/v1/staging/mint_token?user_id=test_user
```

## Error Responses

All errors follow consistent format:

```json
{
  "error": {
    "code": "error_code",
    "message": "Human readable message",
    "details": {}
  }
}
```

Common error codes:
- `missing_api_key`: No API key provided (line 49 in api_auth.ex)
- `invalid_api_key`: Invalid or malformed key (line 61)
- `expired_api_key`: Key has expired (line 73)
- `revoked_api_key`: Key has been revoked (line 83)
- `rate_limit_exceeded`: Too many requests (line 95)
- `unauthorized`: JWT authentication failed
- `validation_failed`: Request validation error

## Rate Limiting

**Location**: `lib/sparkline_web/plugs/rate_limiter_plug.ex`
**Pipeline**: `security` and `api_security` (lines 137-148 in router.ex)

Default limits:
- API Key: 1000 requests/hour per key
- JWT: 100 requests/minute per user
- Unauthenticated: 20 requests/minute per IP

Headers returned:
```
X-RateLimit-Limit: 1000
X-RateLimit-Remaining: 999
X-RateLimit-Reset: 1705839600
Retry-After: 60 (on 429 errors)
```

## CORS Configuration

**Location**: `lib/sparkline_web/endpoint.ex` (line 21)
CORS is handled by `SparklineWeb.Plugs.JwtAuthWithCORS` for JWT endpoints.

Allowed origins:
- Production: `https://app.sparkline.com`
- Staging: `https://app-staging.sparkline.com`
- Development: `http://localhost:3000`

## OpenAPI Documentation

**Location**: `lib/sparkline_web/api_spec.ex`
**Router**: Lines 248-267 in router.ex

### Access Swagger UI
- Development: http://localhost:4002/api/swaggerui
- Staging: https://api-staging.sparkline.com/api/swaggerui (Basic Auth required)
- Production: https://api.sparkline.com/api/swaggerui (Basic Auth required)

### Get OpenAPI Spec
```bash
curl https://api.sparkline.com/api/openapi
```

## Security Headers

**Location**: `lib/sparkline_web/plugs/security_headers.ex`
Applied via `:put_secure_browser_headers` in pipelines.

Standard headers:
- `X-Frame-Options: DENY`
- `X-Content-Type-Options: nosniff`
- `X-XSS-Protection: 1; mode=block`
- `Content-Security-Policy: default-src 'self'`

## Request Validation

**Location**: `lib/sparkline_web/plugs/request_validator.ex`
Part of `:security` pipeline (line 139 in router.ex).

Validates:
- Content-Type headers
- Request body size (max 10MB for images)
- JSON structure
- Required parameters

## Audit Logging

**Location**: `lib/sparkline_web/plugs/audit_logger.ex`
Part of `:api_security` pipeline (line 147 in router.ex).

Logs all API requests with:
- Request ID
- User/API key ID
- Endpoint
- Response status
- Processing time
- IP address

## Testing Endpoints

### Development Console
**Location**: `lib/sparkline_web/controllers/dev_sparkline_console_controller.ex`
**Routes**: Lines 424-429 in router.ex
Available at: http://localhost:4002/dev/sparkline_console

### Test Cards (Development)
**Location**: Lines 458-463 in router.ex
```bash
GET /api/v1/dev/billing/test_cards
POST /api/v1/dev/billing/simulate_payment
```

## Migration Support

**Location**: `lib/sparkline_web/controllers/version_controller.ex`
**Routes**: Lines 164-168 in router.ex

```bash
# Get supported versions
curl https://api.sparkline.com/api/sparkline/versions

# Get migration guide
curl https://api.sparkline.com/api/sparkline/versions/v1/migrate/v2
```

## Contract Enforcement

All API controllers MUST use OpenAPI specifications. Contract tests run automatically.

**Validation**: Lines 7-54 in router.ex document requirements
**Pre-commit Hook**: `.githooks/pre-commit-api-contract`

Required:
1. Use `OpenApiSpex.ControllerSpecs` in controller
2. Define `operation/2` for every action
3. Use schema modules for all requests/responses
4. Never use raw maps for schemas