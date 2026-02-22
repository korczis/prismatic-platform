# SPARKLINE/VIRAL.EXPERT SECURITY AUDIT REPORT
**Date**: January 11, 2025
**Auditor**: Strategic Command
**Severity**: CRITICAL - Multiple authentication and payment integrity issues identified

---

## EXECUTIVE SUMMARY

This comprehensive security audit reveals critical authentication confusion points and payment integration vulnerabilities in the Sparkline/Viral.Expert platform. The system exhibits multiple authentication schemes with inconsistent enforcement, CORS configuration issues, and concerning patterns in the Dodo payment integration that could lead to security breaches and financial losses.

---

## TASK 1: AUTHENTICATION MATRIX AUDIT

### API Routes and Authentication Methods

#### PUBLIC ENDPOINTS (No Authentication Required)
| Route | Controller | Purpose |
|-------|------------|---------|
| GET /health/* | HealthController | Health checks |
| GET /api/sparkline/versions | VersionController | Version discovery |
| POST /webhooks/* | WebhookController | Webhook receivers |
| POST /api/v1/auth/register | AuthController | User registration |
| POST /api/v1/auth/login | AuthController | User login |
| POST /api/v1/auth/refresh | AuthController | Token refresh |
| POST /api/v1/auth/forgot_password | AuthController | Password reset |
| GET /api/openapi | OpenApiSpex.Plug.RenderSpec | API spec (public) |

#### JWT AUTHENTICATION (Bearer Token)
| Route | Pipeline | Controller | Workspace Required |
|-------|----------|------------|-------------------|
| POST /api/v1/auth/logout | :jwt_auth | AuthController | No |
| GET /api/v1/me | :jwt_auth | UserController | No |
| PUT /api/v1/me | :jwt_auth | UserController | No |
| POST /api/v1/analyze_jwt | :jwt_auth | AnalysisController | No |
| POST /api/v1/sparkline_api_key | :jwt_auth_with_workspace | SparklineApiKeyController | Yes |
| */api/v1/workspaces/* | :jwt_auth_with_workspace | WorkspaceController | Yes |
| GET /api/v1/credits/* | :jwt_auth_with_workspace | CreditsController | Yes |
| POST /api/v1/credits/purchase | :jwt_auth_with_workspace | CreditsController | Yes |
| */api/v1/billing/* | :jwt_auth_with_workspace | BillingController | Yes |

#### API KEY AUTHENTICATION (sk_...)
| Route | Pipeline | Controller |
|-------|----------|------------|
| POST /api/sparkline/v1/analyze | :api_auth | SparklineAnalyzeController |
| GET /api/sparkline/v1/history | :api_auth | AnalysisHistoryController |
| POST /api/v1/analyze | :api_auth | AnalysisController |
| */api/v1/analyses/* | :api_auth | AnalysisController |

#### WEBHOOK ENDPOINTS (Signature Verification)
| Route | Pipeline | Verification Method |
|-------|----------|-------------------|
| POST /webhooks/dodo | :webhook | Dodo signature in controller |
| POST /api/v1/billing/webhooks/dodo | :webhook | Dodo signature in controller |
| POST /api/v1/credits/webhooks/credits | :webhook | No verification implemented |

### Critical Finding: Authentication Scheme Confusion

The OpenAPI specification (lines 61-96 in api_spec.ex) declares TWO security schemes:
- **BearerAuth**: JWT tokens for user authentication
- **ApiKeyBearerAuth**: API keys for programmatic access

**PROBLEM**: Both use the SAME Authorization header format (`Bearer <token>`), creating confusion:
```
Authorization: Bearer eyJ... (JWT)
Authorization: Bearer sk_... (API Key)
```

This violates security best practices as it's impossible to distinguish authentication types from the header alone.

---

## TASK 2: CONFUSION HOTSPOT ANALYSIS

### 1. Router Scope Conflicts
**Location**: router.ex lines 252-275, 277-290, 293-356, 358-376

**Issue**: Multiple overlapping scopes for `/api/v1` with different pipelines:
- Lines 277-290: Public endpoints (no auth)
- Lines 293-307: JWT auth without workspace
- Lines 310-355: JWT auth with workspace
- Lines 358-376: API key auth

**Risk**: Route precedence confusion could allow unauthorized access if routes are incorrectly matched.

### 2. Pipeline Ordering Issues
**Location**: router.ex, endpoint.ex

**Critical Issue**: CORS plug (line 51, endpoint.ex) is placed BEFORE authentication pipelines, allowing preflight bypass logic in authentication plugs (JwtAuthWithCORS.ex lines 17-21).

**Problem**: Authentication plugs shouldn't handle CORS logic. This creates maintenance confusion and potential security gaps.

### 3. Workspace Context Derivation
**Location**: LoadWorkspace.ex, LoadWorkspaceWithCORS.ex

**Issue**: Multiple workspace selection methods:
1. X-Workspace-ID header (line 23-29, LoadWorkspaceWithCORS.ex)
2. workspace_id in params (line 59, LoadWorkspace.ex)
3. User's first workspace as default (line 86-100, LoadWorkspace.ex)

**Risk**: Inconsistent workspace resolution could lead to data leakage between workspaces.

### 4. Authentication Error Inconsistencies
**Location**: ApiAuth.ex lines 44-121, JwtAuth.ex, AuthErrorHandler

**Issue**: Different error responses for similar authentication failures:
- API key missing: 401 with specific error code
- JWT missing: Guardian default error
- Rate limit: 429 with retry-after header

**Impact**: Inconsistent error handling makes debugging difficult and could leak information about authentication mechanisms.

### 5. CORS Configuration Problems
**Location**: CORS.ex lines 28-47

**Critical Issues**:
1. Wildcard pattern matching for domains (lines 39-41)
2. String.contains() for origin validation - **VULNERABLE TO SUBDOMAIN TAKEOVER**
3. No strict origin validation for production

**Example Attack Vector**:
```
Origin: https://malicious-lovable.dev.attacker.com
# Would pass validation due to String.contains?("lovable.dev")
```

---

## TASK 3: DODO INTEGRATION INTEGRITY CHECK

### Critical Finding: SIMULATED CHECKOUT URLS
**Location**: dodo.ex lines 536-594

**SEVERE ISSUE**: The Dodo provider is constructing checkout URLs MANUALLY instead of using real API responses:

```elixir
# Line 591: MANUALLY CONSTRUCTED URL
"checkout_url" => "#{base_url}/buy/#{package_details.product_id}?session=#{session_id}"
```

**Problems Identified**:
1. **NO REAL API CALLS**: Comments indicate "TODO: Replace with actual Dodo API call" (line 571)
2. **FAKE SESSION IDS**: Generated locally with `crypto.strong_rand_bytes` (line 586)
3. **ENVIRONMENT CONFUSION**: Using test URLs in production (lines 598-604)
4. **PLACEHOLDER IMPLEMENTATIONS**: Every method returns placeholder data (lines 62, 98, 114, etc.)

### Payment Method Security Issues
**Location**: dodo.ex lines 180-201

**Issue**: Payment methods stored without proper encryption:
```elixir
card_last4: payment_details["card_last4"],  # Stored in plain text
card_exp_month: payment_details["card_exp_month"],  # PCI compliance violation
```

### Webhook Verification Concerns
**Location**: WebhookVerification.ex

While the webhook verification module appears properly implemented with:
- HMAC SHA256 verification
- Timestamp validation
- Constant-time comparison

**PROBLEM**: The actual webhook processing (dodo.ex line 379-390) logs "PLACEHOLDER implementation" and doesn't integrate with real Dodo webhooks.

---

## TASK 4: SWAGGER UX AUDIT

### Positive Findings
1. ✅ Comprehensive schema definitions (api_spec.ex lines 98-198)
2. ✅ Clear operation descriptions with examples
3. ✅ Proper request/response schema references

### Critical UX Issues

#### 1. Missing Default Values
**Location**: CheckoutSessionRequest schema

**Issue**: No default values for critical fields:
- `package_id`: Should default to "starter"
- `success_url`: No fallback URL
- `cancel_url`: No fallback URL

#### 2. Confusing Package ID Constraints
**Location**: Multiple controllers

**Issue**: Inconsistent package ID validation:
- Some endpoints accept "basic/standard" (internal names)
- Others require "starter/pro" (external names)
- No clear enum constraint in OpenAPI spec

#### 3. Authentication Scheme Confusion
**Location**: api_spec.ex lines 79-96

**Issue**: Two bearer auth schemes with identical format but different purposes. Users must guess which to use for each endpoint.

#### 4. Missing Example Responses
Several endpoints lack example responses:
- Webhook endpoints (no success examples)
- Error responses (generic without specific codes)

---

## STRATEGIC RISK ASSESSMENT

### SEVERITY: CRITICAL 🔴

#### Financial Risks
1. **PAYMENT BYPASS**: Fake checkout URLs could be manipulated
2. **CREDIT FRAUD**: No real payment verification
3. **WEBHOOK REPLAY**: Inadequate idempotency checks

#### Security Risks
1. **SUBDOMAIN TAKEOVER**: CORS wildcard matching vulnerability
2. **WORKSPACE CONFUSION**: Multiple context derivation methods
3. **AUTHENTICATION BYPASS**: Bearer token type confusion

#### Operational Risks
1. **PRODUCTION FAILURE**: Placeholder implementations in production code
2. **DEBUGGING NIGHTMARE**: Inconsistent error responses
3. **MAINTENANCE DEBT**: Mixed authentication logic with CORS

---

## RECOMMENDED FIXES (PRIORITY ORDER)

### P0 - IMMEDIATE (Block Production)

1. **FIX DODO INTEGRATION**
   - Replace ALL placeholder implementations with real API calls
   - NEVER construct checkout URLs manually
   - Implement proper SDK integration
   ```elixir
   # Replace lines 567-594 in dodo.ex with:
   def create_dodo_checkout_session(workspace, package_details, success_url, cancel_url) do
     DodoSDK.Checkout.create_session(%{
       product_id: package_details.product_id,
       # ... actual API call
     })
   end
   ```

2. **FIX CORS VULNERABILITY**
   ```elixir
   # Replace CORS.ex lines 36-46 with strict validation:
   defp validate_origin(origin) do
     allowed = MapSet.new(get_allowed_origins())
     MapSet.member?(allowed, origin)
   end
   ```

3. **SEPARATE AUTHENTICATION HEADERS**
   ```elixir
   # Use different headers:
   # JWT: Authorization: Bearer <token>
   # API Key: X-API-Key: sk_...
   ```

### P1 - HIGH (Fix within 24 hours)

4. **CONSOLIDATE WORKSPACE LOADING**
   - Single source of truth for workspace context
   - Remove duplicate LoadWorkspaceWithCORS plug
   - Standardize on params-based workspace selection

5. **IMPLEMENT REAL WEBHOOK PROCESSING**
   - Complete Dodo webhook integration
   - Add signature verification for all webhooks
   - Implement proper idempotency with database checks

6. **ADD OPENAPI DEFAULTS**
   ```yaml
   package_id:
     type: string
     enum: ["starter", "pro"]
     default: "starter"
   ```

### P2 - MEDIUM (Fix within week)

7. **STANDARDIZE ERROR RESPONSES**
   - Create unified error handler
   - Consistent error codes across auth methods
   - Add request IDs for debugging

8. **IMPROVE ROUTE ORGANIZATION**
   - Group routes by authentication type
   - Remove overlapping scopes
   - Add route documentation

9. **ADD SECURITY TESTS**
   - CORS validation tests
   - Authentication bypass attempts
   - Webhook replay attack tests

---

## COMPLIANCE VIOLATIONS

1. **PCI DSS**: Storing card details without encryption (dodo.ex)
2. **OWASP Top 10**:
   - A07:2021 – Identification and Authentication Failures
   - A05:2021 – Security Misconfiguration (CORS)
3. **API Security Best Practices**: Bearer token type confusion

---

## CONCLUSION

The Sparkline/Viral.Expert platform exhibits CRITICAL security vulnerabilities that MUST be addressed before production deployment. The most severe issues are:

1. **Fake payment integration** that could lead to revenue loss
2. **CORS subdomain takeover** vulnerability
3. **Authentication scheme confusion** creating security gaps

These issues represent immediate threats to platform security, user trust, and financial integrity. Production deployment should be **BLOCKED** until P0 fixes are implemented and verified.

**Recommendation**: IMMEDIATE CODE FREEZE and emergency security sprint to address critical vulnerabilities.

---

**Audit Complete**
Strategic Command
January 11, 2025

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
