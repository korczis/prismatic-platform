# Auth API Contract Freeze v1.0
**Version**: 1.0.0
**Date**: 2026-01-03
**Status**: FROZEN - Changes require version bump

## Overview

This document defines the frozen contract for Sparkline Auth API v1. All endpoints, payloads, and error codes are locked and guaranteed for backward compatibility.

## Canonical Success Payloads

### POST /api/v1/auth/register → 201 Created

```json
{
  "data": {
    "user": {
      "id": "string",
      "email": "string",
      "display_name": "string|null",
      "avatar_url": "string|null",
      "created_at": "ISO8601",
      "updated_at": "ISO8601"
    },
    "workspace": {
      "id": "string",
      "name": "string",
      "slug": "string",
      "logo_url": "string|null",
      "created_at": "ISO8601",
      "updated_at": "ISO8601"
    },
    "tokens": {
      "access_token": "string (JWT)",
      "refresh_token": "string (JWT)",
      "expires_in": 900,
      "token_type": "Bearer"
    }
  }
}
```

### POST /api/v1/auth/login → 200 OK

```json
{
  "data": {
    "user": {
      "id": "string",
      "email": "string",
      "display_name": "string|null",
      "avatar_url": "string|null",
      "created_at": "ISO8601",
      "updated_at": "ISO8601"
    },
    "tokens": {
      "access_token": "string (JWT)",
      "refresh_token": "string (JWT)",
      "expires_in": 900,
      "token_type": "Bearer"
    }
  }
}
```

### POST /api/v1/auth/refresh → 200 OK

```json
{
  "data": {
    "access_token": "string (JWT)",
    "refresh_token": "string (JWT)",
    "expires_in": 900,
    "token_type": "Bearer"
  }
}
```

### POST /api/v1/auth/logout → 200 OK

```json
{
  "message": "Successfully logged out"
}
```

### POST /api/v1/auth/forgot_password → 200 OK

```json
{
  "message": "If your email exists in our system, you will receive a password reset link shortly."
}
```

**Development Mode Only** - Additional fields when `config :sparkline, :env == :dev`:
```json
{
  "message": "If your email exists in our system, you will receive a password reset link shortly.",
  "reset_token": "string",
  "reset_url": "string"
}
```

### POST /api/v1/auth/reset_password → 200 OK

```json
{
  "message": "Password reset successfully"
}
```

## Canonical Error Payload

All error responses follow this exact structure:

```json
{
  "error": {
    "code": "string (from enum)",
    "message": "string",
    "details": "object|null (OPTIONAL)"
  }
}
```

**CRITICAL**: The `details` field is OPTIONAL. Many error responses omit this field entirely.

## Frozen Error Code Enum

The following error codes are frozen and cannot be changed:

| Code | Description | HTTP Status |
|------|-------------|-------------|
| `invalid_credentials` | Wrong email/password combination | 401 |
| `invalid_token` | Token is malformed, expired, or invalid | 401 |
| `unauthorized` | Authentication required but not provided | 401 |
| `forbidden` | Authenticated but lacking permission | 403 |
| `account_locked` | Account temporarily locked (rate limiting) | 423 |
| `email_not_confirmed` | Email verification required | 403 |
| `validation_error` | Request validation failed | 422 |
| `not_implemented` | Feature not yet implemented | 501 |

## Token Contract Rules

### Token Types
- **Access Token**: JWT with claim `"typ": "access"`
- **Refresh Token**: JWT with claim `"typ": "refresh"`

### Token TTL
- **Access Token**: 15 minutes (900 seconds)
- **Refresh Token**: 7 days

### Token Verification
- Guardian refresh endpoint: `decode_and_verify(token, %{}, token_type: "refresh")`
- Access tokens cannot be used to refresh
- Refresh tokens cannot be used for API access

### Stateless Token Rotation
- New refresh tokens issued on every refresh
- Old refresh tokens remain valid until their TTL expires
- No token revocation list maintained (stateless)
- Parallel refresh requests accepted during overlap period

## Request/Response Headers

### Required Request Headers
- `Content-Type: application/json` for all POST requests
- `Authorization: Bearer {access_token}` for authenticated endpoints

### Standard Response Headers
- `Content-Type: application/json`
- `X-Request-Id: {uuid}` for request tracking

## Rate Limiting

### Login/Register Endpoints
- 5 attempts per email per 15 minutes
- Returns `account_locked` error code on exceeded attempts
- HTTP 423 Locked status

### Token Refresh Endpoint
- 10 refreshes per minute per token
- Returns `invalid_token` on exceeded attempts

## Validation Rules

### Email Validation
- RFC 5322 compliant
- Maximum 254 characters
- Case-insensitive for authentication

### Password Requirements
- Minimum 8 characters
- No maximum length restriction
- No character type requirements (configurable per deployment)

### Display Name
- Optional field
- Maximum 100 characters when provided
- UTF-8 supported

## Backward Compatibility Guarantees

1. **Payload Structure**: Field names and nesting will not change
2. **Error Codes**: Enum values are frozen
3. **Token Claims**: Required claims will not be removed
4. **HTTP Status Codes**: Success/error status codes are frozen
5. **Required Fields**: No new required fields in requests
6. **Optional Fields**: New optional fields may be added to responses

## Breaking Change Policy

Any of the following requires a version bump to v2:
- Removing or renaming response fields
- Changing field types or formats
- Adding new required request fields
- Changing error code enum values
- Modifying HTTP status codes
- Changing token claim requirements

## CI/QA Requirements

### Mandatory Tests
1. **Contract Tests**: All payloads must match frozen schemas
2. **OpenAPI Validation**: Schemas must validate against this contract
3. **Integration Tests**: Full auth flow must pass
4. **Error Code Tests**: All error codes must be tested
5. **Token Type Tests**: Verify typ claim enforcement

### Validation Commands
```bash
# Run auth integration tests
mix test test/sparkline_web/controllers/auth_controller_test.exs

# Validate OpenAPI schemas
mix openapi.validate

# Run contract tests
mix test test/sparkline_web/contract/auth_contract_test.exs
```

## Migration Guide

### From Pre-v1 to v1
- Flatten nested error responses to single `error` object
- Update `expires_in` from string to integer (seconds)
- Use frozen error code enum values
- Add `typ` claim to JWT tokens

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-03 | Initial contract freeze |

## Continuous Integration Requirements

### Mandatory CI Checks

All pull requests modifying auth endpoints MUST pass:

1. **Auth Contract Tests**
   ```bash
   mix test test/sparkline_web/contract/auth_contract_test.exs --trace
   ```
   - Verifies all response payloads match frozen schemas
   - Tests all error codes and status codes
   - Validates token structure and claims

2. **OpenAPI Schema Validation**
   ```bash
   mix openapi.spec.validate
   ```
   - Ensures OpenAPI spec is valid
   - Checks schema consistency
   - Validates example payloads

3. **Auth Integration Tests**
   ```bash
   mix test test/sparkline_web/controllers/auth_controller_test.exs --trace
   ```
   - End-to-end auth flow testing
   - Token refresh cycles
   - Error handling scenarios

4. **Backward Compatibility Check**
   ```bash
   mix test test/sparkline_web/controllers/auth_backward_compat_test.exs --trace
   ```
   - Ensures v1 clients continue to work
   - Tests legacy field support
   - Validates migration paths

### Quality Assurance Checklist

Before deploying auth changes:

- [ ] All CI checks pass
- [ ] Contract tests have 100% coverage of defined endpoints
- [ ] OpenAPI documentation regenerated (`mix openapi.spec.json`)
- [ ] Swagger UI manually tested for all endpoints
- [ ] Error scenarios tested (rate limiting, invalid tokens, etc.)
- [ ] Token rotation tested under load
- [ ] Client SDKs regenerated and tested
- [ ] Monitoring alerts configured for new error codes

### Performance Requirements

Auth endpoints must meet:
- **Response Time**: < 200ms p95 (excluding external services)
- **Token Generation**: < 50ms
- **Token Validation**: < 10ms
- **Concurrent Requests**: Support 1000 req/s per instance

## Contract Modification Process

To modify this frozen contract:

1. **Create Proposal**: Document changes in `docs/api_contract_v2_proposal.md`
2. **Impact Analysis**: List all affected clients and services
3. **Backward Compatibility**: Define migration strategy
4. **Version Bump**: Update to v2.0.0
5. **Deprecation Notice**: 6-month minimum for v1
6. **Client Communication**: Notify all API consumers
7. **Parallel Support**: Run v1 and v2 concurrently during transition

## Support and Documentation

- **API Documentation**: http://localhost:4000/swaggerui
- **Contract Tests**: `test/sparkline_web/contract/auth_contract_test.exs`
- **Integration Examples**: `docs/examples/auth_integration.md`
- **Migration Guides**: `docs/migration/`
- **Support Channel**: #api-support in Slack

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
