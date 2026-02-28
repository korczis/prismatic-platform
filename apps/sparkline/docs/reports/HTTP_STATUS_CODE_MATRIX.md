# Sparkline HTTP Status Code Matrix

**Version**: 1.0.0
**Date**: 2026-01-09
**Purpose**: Complete HTTP status code validation and hardening for prepaid credits API and all error scenarios
**Standard**: RFC 7231 compliant with existing Sparkline conventions

## Executive Summary

This document provides a comprehensive status code matrix for all Sparkline API scenarios, ensuring consistency with existing patterns and enabling proper frontend error handling and webhook retry semantics.

## Core Principles

1. **Consistency**: Align with existing Sparkline error response patterns
2. **Predictability**: Frontend can reliably determine action based on status code
3. **Debuggability**: Clear error codes and messages for troubleshooting
4. **Standards Compliance**: Follow RFC 7231 HTTP semantics

## Standard Error Response Format

All error responses follow this canonical format:

```json
{
  "error": {
    "code": "error_code",           // Machine-readable error code
    "message": "Human message",     // User-friendly message
    "details": {                    // Optional additional context
      "field": "value"
    }
  }
}
```

## Status Code Matrix

### 2xx Success Codes

| Status | Code | Scenario | Response Body |
|--------|------|----------|---------------|
| **200** | OK | Successful GET/PUT/DELETE | Resource data |
| **201** | Created | Resource created (POST) | Created resource |
| **202** | Accepted | Async operation initiated | Operation status |
| **204** | No Content | Successful DELETE (no body) | Empty |

### 4xx Client Error Codes

| Status | Code | Error Code | Scenario | Retry Strategy |
|--------|------|------------|----------|----------------|
| **400** | Bad Request | `invalid_request` | Malformed JSON, missing required fields | Fix request |
| **400** | Bad Request | `invalid_content` | Content validation failed | Fix content |
| **400** | Bad Request | `invalid_platform` | Unsupported platform specified | Use valid platform |
| **400** | Bad Request | `invalid_package` | Invalid credit package selected | Select valid package |
| **400** | Bad Request | `invalid_image_url` | Malformed or inaccessible image URL | Fix URL |
| **400** | Bad Request | `content_too_long` | Content exceeds maximum length | Reduce content |
| **401** | Unauthorized | `unauthorized` | Missing or invalid authentication | Authenticate |
| **401** | Unauthorized | `invalid_token` | Expired or malformed JWT | Refresh token |
| **401** | Unauthorized | `invalid_credentials` | Wrong email/password | Fix credentials |
| **401** | Unauthorized | `invalid_api_key` | Invalid or revoked API key | Use valid key |
| **402** | Payment Required | `insufficient_credits` | No credits available | Purchase credits |
| **402** | Payment Required | `payment_method_required` | No payment method on file | Add payment method |
| **402** | Payment Required | `payment_failed` | Payment processing failed | Update payment |
| **403** | Forbidden | `forbidden` | Authenticated but not authorized | Check permissions |
| **403** | Forbidden | `email_not_confirmed` | Account email unconfirmed | Confirm email |
| **403** | Forbidden | `workspace_access_denied` | No access to workspace | Request access |
| **404** | Not Found | `not_found` | Resource doesn't exist | Check resource ID |
| **404** | Not Found | `workspace_not_found` | Workspace doesn't exist | Use valid workspace |
| **404** | Not Found | `purchase_not_found` | Purchase ID not found | Check purchase ID |
| **409** | Conflict | `already_exists` | Resource already exists | Use existing |
| **409** | Conflict | `duplicate_request` | Duplicate request (idempotency) | Check status |
| **422** | Unprocessable | `validation_error` | Business logic validation failed | Fix validation |
| **422** | Unprocessable | `nonsense_input` | Input detected as nonsense | Provide real content |
| **423** | Locked | `account_locked` | Too many failed attempts | Wait or contact support |
| **429** | Too Many Requests | `rate_limited` | Rate limit exceeded | Wait for Retry-After |

### 5xx Server Error Codes

| Status | Code | Error Code | Scenario | Retry Strategy |
|--------|------|------------|----------|----------------|
| **500** | Internal Error | `internal_error` | Unexpected server error | Retry with backoff |
| **501** | Not Implemented | `not_implemented` | Feature not available | Don't retry |
| **502** | Bad Gateway | `gateway_error` | Upstream service error | Retry with backoff |
| **502** | Bad Gateway | `image_gateway_failed` | Image CDN failed | Retry with backoff |
| **503** | Unavailable | `service_unavailable` | Service temporarily down | Retry with backoff |
| **503** | Unavailable | `cloudinary_not_configured` | Required service missing | Contact support |
| **504** | Gateway Timeout | `gateway_timeout` | Upstream service timeout | Retry with backoff |

## Scenario-Specific Status Codes

### Credit Purchase Scenarios

| Scenario | Status | Error Code | Message | Action |
|----------|--------|------------|---------|--------|
| No credits for analysis | 402 | `insufficient_credits` | "No credits available. Please purchase credits." | Show purchase UI |
| Invalid package selection | 400 | `invalid_package` | "Invalid package ID or configuration" | Show packages |
| No payment method | 402 | `payment_method_required` | "No valid payment method found" | Add payment method |
| Payment processing failed | 402 | `payment_failed` | "Payment processing failed" | Update payment |
| Purchase not found | 404 | `purchase_not_found` | "Purchase ID not found" | Check purchase ID |
| Purchase already completed | 409 | `already_processed` | "Purchase already completed" | Check balance |

### Analysis Endpoint Scenarios

| Scenario | Status | Error Code | Current Implementation |
|----------|--------|------------|------------------------|
| Insufficient credits | 402 | `insufficient_credits` | ✅ Implemented |
| Invalid content | 400 | `invalid_content` | ✅ Implemented |
| Content too long | 400 | `content_too_long` | ✅ Implemented |
| Invalid platform | 400 | `invalid_platform` | ✅ Implemented |
| Image too large | 400 | `image_too_large_bytes` | ✅ Implemented |
| Invalid image format | 400 | `image_unsupported_mime` | ✅ Implemented |
| Nonsense input | 200* | (returns special response) | ✅ Implemented |
| Analysis failed | 500 | `analysis_failed` | ✅ Implemented |

*Note: Nonsense input returns 200 with a special analysis result indicating the issue

### Webhook Processing Scenarios

| Scenario | Status | Error Code | Retry Behavior |
|----------|--------|------------|----------------|
| Successful processing | 200 | - | No retry |
| Duplicate webhook (idempotent) | 200 | - | No retry (cached response) |
| Invalid signature | 400 | `invalid_signature` | No retry |
| Schema validation failed | 400 | `validation_error` | No retry |
| Processing failed (transient) | 500 | `processing_failed` | Retry with backoff |
| Processing failed (permanent) | 422 | `processing_error` | No retry |
| Rate limited | 429 | `rate_limited` | Retry after delay |

## Rate Limiting Headers

When rate limiting is applied (429 status):

```http
HTTP/1.1 429 Too Many Requests
Retry-After: 60
X-Rate-Limit-Limit: 1000
X-Rate-Limit-Remaining: 0
X-Rate-Limit-Reset: 1704808800
Content-Type: application/json

{
  "error": {
    "code": "rate_limited",
    "message": "Rate limit exceeded. Please try again later",
    "details": {
      "retry_after": 60,
      "limit": 1000,
      "reset_at": "2024-01-09T12:00:00Z"
    }
  }
}
```

## Frontend Integration Guidelines

### Error Handling by Status Code Range

```javascript
// Example frontend error handling
async function handleApiResponse(response) {
  if (response.ok) {
    return response.json();
  }

  const error = await response.json();

  switch (Math.floor(response.status / 100)) {
    case 4:
      return handleClientError(response.status, error);
    case 5:
      return handleServerError(response.status, error);
    default:
      throw new Error(`Unexpected status: ${response.status}`);
  }
}

function handleClientError(status, error) {
  switch (status) {
    case 401:
      // Redirect to login or refresh token
      return refreshTokenAndRetry();

    case 402:
      // Show payment/credits UI
      if (error.error.code === 'insufficient_credits') {
        showPurchaseCreditsModal();
      }
      break;

    case 403:
      // Show permission denied message
      showErrorMessage("You don't have permission for this action");
      break;

    case 429:
      // Implement exponential backoff
      const retryAfter = error.error.details?.retry_after || 60;
      return retryWithDelay(retryAfter * 1000);

    default:
      // Show error message to user
      showErrorMessage(error.error.message);
  }
}

function handleServerError(status, error) {
  // Implement retry logic for 5xx errors
  if (shouldRetry(status)) {
    return retryWithExponentialBackoff();
  }

  // Show generic error message
  showErrorMessage("Something went wrong. Please try again later.");
}
```

### Retry Strategy Matrix

| Status Range | Retry Strategy | Max Retries | Backoff |
|--------------|----------------|-------------|---------|
| 400-499 | No retry (fix request) | 0 | N/A |
| 401 | Refresh token once | 1 | None |
| 429 | Honor Retry-After | 3 | Use header |
| 500-599 | Exponential backoff | 3 | 1s, 2s, 4s |
| 502-504 | Exponential backoff | 5 | 1s, 2s, 4s, 8s, 16s |

## Webhook Retry Behavior

### Provider Webhook Retry Logic

Payment providers should implement this retry strategy:

```javascript
const WEBHOOK_RETRY_CONFIG = {
  maxAttempts: 5,
  backoffSchedule: [
    0,      // Immediate
    300,    // 5 minutes
    1800,   // 30 minutes
    3600,   // 1 hour
    86400   // 24 hours
  ],

  shouldRetry: (status) => {
    // Retry on 5xx and 429
    return status >= 500 || status === 429;
  },

  isSuccess: (status) => {
    // 2xx indicates success
    return status >= 200 && status < 300;
  }
};
```

## Testing Checklist

### Unit Tests Required

- [ ] Each error code returns correct HTTP status
- [ ] Error response format is consistent
- [ ] Rate limiting headers are properly set
- [ ] Idempotency for webhooks works correctly
- [ ] Authentication failures return 401
- [ ] Authorization failures return 403
- [ ] Credit checks return 402 when insufficient

### Integration Tests Required

- [ ] Frontend properly handles each status code
- [ ] Retry logic works for transient failures
- [ ] Rate limiting is enforced correctly
- [ ] Webhook retries follow expected pattern
- [ ] Error messages are user-friendly

## Implementation Status

### Currently Implemented (Verified)

- ✅ 402 Payment Required for `insufficient_credits`
- ✅ 400 Bad Request for validation errors
- ✅ 401 Unauthorized for auth failures
- ✅ 404 Not Found for missing resources
- ✅ 422 Unprocessable Entity for business logic errors
- ✅ 429 Too Many Requests for rate limiting
- ✅ 500 Internal Server Error for unexpected failures
- ✅ 503 Service Unavailable for missing services

### To Be Implemented

- [ ] Comprehensive webhook status codes
- [ ] Enhanced rate limiting with workspace quotas
- [ ] Circuit breaker patterns for upstream services
- [ ] Detailed error tracking and metrics

## Migration Notes

### Breaking Changes

None - all existing status codes remain unchanged. New scenarios follow established patterns.

### Backwards Compatibility

- Existing API clients continue to work
- New error codes use same response format
- Rate limiting headers follow industry standards

## References

- [RFC 7231 - HTTP/1.1 Semantics](https://tools.ietf.org/html/rfc7231)
- [RFC 6585 - Additional HTTP Status Codes](https://tools.ietf.org/html/rfc6585)
- [Sparkline API Documentation](./API_DOCUMENTATION.md)
- [Billing API Design](./PREPAID_CREDITS_API_DESIGN.md)
- [Lovable Integration Contract](./LOVABLE_INTEGRATION_CONTRACT.md)

## Appendix: Error Code Registry

Complete registry of all Sparkline error codes:

```typescript
enum SparklineErrorCode {
  // Authentication/Authorization
  UNAUTHORIZED = 'unauthorized',
  INVALID_TOKEN = 'invalid_token',
  INVALID_CREDENTIALS = 'invalid_credentials',
  INVALID_API_KEY = 'invalid_api_key',
  FORBIDDEN = 'forbidden',
  EMAIL_NOT_CONFIRMED = 'email_not_confirmed',
  ACCOUNT_LOCKED = 'account_locked',

  // Credits/Billing
  INSUFFICIENT_CREDITS = 'insufficient_credits',
  PAYMENT_METHOD_REQUIRED = 'payment_method_required',
  PAYMENT_FAILED = 'payment_failed',
  INVALID_PACKAGE = 'invalid_package',

  // Validation
  INVALID_REQUEST = 'invalid_request',
  INVALID_CONTENT = 'invalid_content',
  VALIDATION_ERROR = 'validation_error',
  CONTENT_TOO_LONG = 'content_too_long',
  NONSENSE_INPUT = 'nonsense_input',

  // Resources
  NOT_FOUND = 'not_found',
  WORKSPACE_NOT_FOUND = 'workspace_not_found',
  PURCHASE_NOT_FOUND = 'purchase_not_found',
  ALREADY_EXISTS = 'already_exists',

  // Rate Limiting
  RATE_LIMITED = 'rate_limited',

  // System
  INTERNAL_ERROR = 'internal_error',
  SERVICE_UNAVAILABLE = 'service_unavailable',
  NOT_IMPLEMENTED = 'not_implemented',
  GATEWAY_ERROR = 'gateway_error',
  GATEWAY_TIMEOUT = 'gateway_timeout',

  // Images
  INVALID_IMAGE_URL = 'invalid_image_url',
  IMAGE_TOO_LARGE_BYTES = 'image_too_large_bytes',
  IMAGE_UNSUPPORTED_MIME = 'image_unsupported_mime',
  IMAGE_GATEWAY_FAILED = 'image_gateway_failed',

  // Webhooks
  INVALID_SIGNATURE = 'invalid_signature',
  DUPLICATE_REQUEST = 'duplicate_request',
  PROCESSING_FAILED = 'processing_failed',
}
```

## Approval and Sign-off

- **Engineering Lead**: ___________________ Date: ___________
- **Frontend Lead**: _____________________ Date: ___________
- **QA Lead**: __________________________ Date: ___________
- **Product Owner**: ____________________ Date: ___________

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
