# API CONTRACT FREEZE v1.0.0
**Date**: 2026-01-03
**Authority**: Backend API Contract Authority
**Status**: FROZEN
**Enforcement**: IMMEDIATE

---

## 🔒 FROZEN API SURFACE

The following endpoints are now IMMUTABLE. Any changes require v2 API creation.

### Section 1: Analysis Endpoints
```
DELETE /api/v1/analyses/{id}           - Delete analysis
GET    /api/v1/analyses/{id}           - Get analysis result
POST   /api/v1/analyses/{analysis_id}/retry - Retry failed analysis
POST   /api/v1/analyze                 - Create content analysis
GET    /api/v1/analyses/stats          - Get analysis statistics
GET    /api/v1/analyses                - List analyses
```

### Section 2: User Management Endpoints
```
PUT    /api/v1/me/password             - Change password
DELETE /api/v1/me                      - Delete user account
GET    /api/v1/me                      - Get current user profile
PUT    /api/v1/me                      - Update user profile
```

### Section 3: Sparkline CORE Analysis
```
POST   /api/sparkline/v1/analyze       - Analyze content using Sparkline CORE engine
```

### Section 4: Billing Sandbox (DEV ONLY)
```
POST   /api/v1/dev/billing/generate_invoice    - Generate test invoice
GET    /api/v1/dev/billing/test_cards          - Get test credit cards
POST   /api/v1/dev/billing/simulate_payment    - Simulate payment completion
POST   /api/v1/dev/billing/reset_subscription  - Reset subscription to initial state
POST   /api/v1/dev/billing/simulate_usage      - Simulate usage data
```

---

## 📋 FROZEN BEHAVIORAL CONTRACTS

### Authentication Contract
- **Bearer Token**: All endpoints (except DEV) require JWT Bearer authentication
- **401 Response**: Missing or invalid token returns standardized 401 error
- **403 Response**: Valid token but insufficient permissions returns 403
- **Token Refresh**: Frontend MUST handle token refresh transparently

### Async Analysis Contract
- **202 Accepted**: Analysis creation returns 202 with location header
- **Polling Pattern**: Frontend polls GET /analyses/{id} until status != "processing"
- **Retry Mechanism**: Failed analyses can be retried via POST retry endpoint
- **Idempotency**: Analysis IDs are unique, duplicate submissions return existing

### Error Response Contract
```json
{
  "error": {
    "code": "string",       // Machine-readable error code
    "message": "string",    // Human-readable message
    "details": {}          // Optional additional context
  }
}
```

### Pagination Contract (List Endpoints)
- **Query Parameters**: `?page=1&per_page=20&sort=created_at&order=desc`
- **Response Headers**: `X-Total-Count`, `X-Page`, `X-Per-Page`
- **Default Values**: page=1, per_page=20, order=desc

---

## ✅ FRONTEND RESPONSIBILITIES (MUST)

1. **MUST** handle 401/403 responses with token refresh/re-authentication
2. **MUST** implement exponential backoff for polling async operations
3. **MUST** respect rate limits (429 responses with Retry-After header)
4. **MUST** validate inputs client-side before API submission
5. **MUST** handle network failures with retry logic
6. **MUST** preserve request idempotency keys for retries

---

## ❌ FRONTEND RESPONSIBILITIES (MUST NOT)

1. **MUST NOT** expect synchronous responses from analysis endpoints
2. **MUST NOT** hardcode API response structures beyond documented schemas
3. **MUST NOT** bypass authentication for any protected endpoint
4. **MUST NOT** send raw file uploads without multipart/form-data encoding
5. **MUST NOT** expect DEV endpoints in production environment
6. **MUST NOT** cache authentication tokens beyond expiry time

---

## 🚫 EXPLICIT NON-GOALS

The backend does NOT guarantee:

1. **Response Time SLA**: No guaranteed sub-second responses
2. **Backward Compatibility**: Only forward compatibility within v1
3. **Field Ordering**: JSON field order may change
4. **Null vs Undefined**: Both represent absence of value
5. **Error Message Stability**: Human messages may change (use error codes)
6. **DEV Endpoint Availability**: DEV endpoints only in development environment

---

## ✨ ALLOWED FUTURE NON-BREAKING CHANGES

The following changes are NOT considered breaking:

1. **Adding Optional Fields**: New optional fields in responses
2. **Adding New Endpoints**: New endpoints within v1 namespace
3. **Adding Response Headers**: New informational headers
4. **Expanding Enums**: Adding new enum values (frontend must handle unknown)
5. **Performance Improvements**: Faster responses, better caching
6. **Error Message Improvements**: Clearer human-readable messages
7. **Documentation Updates**: Swagger/OpenAPI spec clarifications

---

## 🔧 SINGLE MANDATORY FIX BEFORE PRODUCTION

### P0 CRITICAL: Environment Guard for DEV Endpoints

**Issue**: DEV billing sandbox endpoints lack compile-time environment guards
**Risk**: Production exposure of destructive test operations
**Fix**: Add compile-time conditional compilation like DevController pattern

**Implementation Requirements**:
- Wrap all DEV endpoint functions in `if Application.compile_env(:sparkline, :dev_routes)`
- Return 404 in production builds
- Ensure zero runtime overhead in production
- Maintain existing signatures and behaviors in development

**Validation**:
```bash
# In production build
curl -X GET https://production.api/api/v1/dev/billing/test_cards
# Expected: 404 Not Found

# In development build
curl -X GET http://localhost:4000/api/v1/dev/billing/test_cards
# Expected: 200 with test cards
```

---

## 📝 CONTRACT APPROVAL

### Decision: **APPROVED** ✅

### Rationale:
1. **API Surface**: Well-defined RESTful patterns with clear separation of concerns
2. **Behavioral Contracts**: Standard patterns (async, auth, errors) properly documented
3. **Frontend Boundaries**: Clear MUST/MUST NOT responsibilities established
4. **Evolution Path**: Non-breaking changes clearly defined for future additions
5. **Critical Issue**: Single P0 fix identified with clear implementation path

### Conditions:
- This freeze is effective immediately upon P0 fix deployment
- Any breaking changes create v2 API endpoints
- Frontend teams acknowledge and accept these contracts
- DevOps ensures compile-time flags for production builds

---

**Signed**: Backend API Contract Authority
**Date**: 2026-01-03
**Version**: CONTRACT FREEZE v1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
