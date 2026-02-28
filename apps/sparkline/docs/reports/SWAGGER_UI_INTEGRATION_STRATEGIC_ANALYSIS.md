# STRATEGIC ANALYSIS: Swagger UI Integration for Billing + Auth Flow

## Executive Summary

**Mission**: Complete Swagger UI integration with full authentication flow and billing sandbox capabilities, enabling comprehensive API testing without external tools.

**Current State**: Partially functional OpenAPI spec with incomplete security definitions and missing authentication components.

**Target State**: Fully interactive Swagger UI with Bearer token authentication, complete billing flow simulation, and comprehensive error handling.

---

## 1. CURRENT STATE ANALYSIS

### 1.1 OpenAPI Specification Status

**✅ Implemented:**
- Basic OpenAPI structure (v3.0.0 implied)
- Schema definitions for all major entities
- Endpoint documentation for billing routes
- Request/response schemas

**❌ Missing Critical Components:**
- `securitySchemes` component (CRITICAL)
- Bearer token authentication configuration
- OAuth2 flow definitions
- API key authentication schema
- Security requirement defaults

### 1.2 Authentication Architecture

**Current Implementation:**
- JwtAuth and ApiKeyAuth referenced but not defined
- Guardian-based JWT authentication in code
- Bearer token scheme in `JwtAuth` plug
- No securitySchemes in OpenAPI components

**Gap Analysis:**
```json
// CURRENT (Broken):
"security": [{"JwtAuth": []}]  // References undefined scheme

// REQUIRED:
"components": {
  "securitySchemes": {
    "JwtAuth": {
      "type": "http",
      "scheme": "bearer",
      "bearerFormat": "JWT"
    }
  }
}
```

### 1.3 Billing Endpoints Analysis

**Implemented Endpoints:**
1. GET /api/v1/billing/subscription
2. PUT /api/v1/billing/subscription
3. DELETE /api/v1/billing/subscription
4. GET /api/v1/billing/usage
5. GET /api/v1/billing/quota/{event_type}
6. GET /api/v1/billing/invoices
7. GET /api/v1/billing/invoices/{id}
8. GET /api/v1/billing/reconciliation
9. GET /api/v1/billing/payment_methods
10. POST /api/v1/billing/payment_methods
11. DELETE /api/v1/billing/payment_methods/{id}
12. PUT /api/v1/billing/payment_methods/{id}/default
13. POST /api/v1/billing/checkout
14. POST /api/v1/billing/portal
15. GET /api/v1/billing/plans

**Issues Identified:**
- Endpoints marked as `"ok"` instead of proper operation definitions
- Missing request body examples
- Incomplete error response schemas
- No sandbox data generation

---

## 2. STRATEGIC REQUIREMENTS

### 2.1 Authentication Requirements

**P0 - Critical:**
1. Bearer token authentication via Swagger "Authorize" button
2. Login endpoint executable from Swagger
3. Token copy-paste workflow
4. Session persistence across API calls

**P1 - Important:**
1. Refresh token handling
2. API key authentication alternative
3. Token expiration display
4. Multi-workspace token support

### 2.2 Billing Flow Requirements

**Complete User Journey:**
```
1. View Plans → 2. Create Checkout → 3. Complete Payment (sandbox)
→ 4. View Subscription → 5. Check Usage → 6. View Invoices
→ 7. Update Plan → 8. Cancel Subscription
```

**Sandbox Requirements:**
- Test credit card numbers (4242...)
- Immediate subscription activation
- Mock webhook processing
- Sample invoice generation
- Usage data simulation

### 2.3 User Experience Requirements

**For Non-Developers:**
- Clear authentication instructions
- Pre-filled example requests
- Descriptive error messages
- Visual success indicators
- Step-by-step flow guidance

---

## 3. IMPLEMENTATION STRATEGY

### 3.1 Phase 1: Authentication Foundation (2-3 hours)

**Tasks:**
1. Add securitySchemes to ApiSpec module
2. Configure Bearer authentication
3. Add API key authentication
4. Update all controller operations
5. Test authentication flow

**Deliverables:**
```elixir
# lib/sparkline_web/api_spec.ex
components: %OpenApiSpex.Components{
  securitySchemes: %{
    "BearerAuth" => %{
      "type" => "http",
      "scheme" => "bearer",
      "bearerFormat" => "JWT",
      "description" => "Enter the token from /api/v1/auth/login response"
    },
    "ApiKeyAuth" => %{
      "type" => "apiKey",
      "in" => "header",
      "name" => "X-API-Key",
      "description" => "API key from workspace settings"
    }
  }
}
```

### 3.2 Phase 2: Billing Operations Enhancement (3-4 hours)

**Tasks:**
1. Complete all billing operation specs
2. Add comprehensive request examples
3. Implement response examples
4. Add error response schemas
5. Create sandbox helpers

**Key Implementations:**
- CheckoutSessionRequest with test cards
- SubscriptionResponse with real structure
- UsageResponse with sample data
- InvoiceResponse with PDF links
- PaymentMethodRequest with Stripe test tokens

### 3.3 Phase 3: Sandbox Environment (2-3 hours)

**Tasks:**
1. Create dev-only sandbox endpoints
2. Implement test data generators
3. Add webhook simulators
4. Create reset mechanisms
5. Add flow validators

**Sandbox Features:**
```elixir
# Dev-only endpoints
POST /api/v1/dev/billing/simulate_payment
POST /api/v1/dev/billing/generate_invoice
POST /api/v1/dev/billing/simulate_usage
POST /api/v1/dev/billing/reset_subscription
GET /api/v1/dev/billing/test_cards
```

### 3.4 Phase 4: User Experience Polish (1-2 hours)

**Tasks:**
1. Add authentication guide to Swagger description
2. Create request examples for all endpoints
3. Add response examples with explanations
4. Implement error code documentation
5. Add workflow annotations

**Documentation Enhancements:**
- Step-by-step auth instructions in API description
- Inline parameter descriptions
- Example workflows in operation descriptions
- Error code reference table
- Testing checklist

---

## 4. TECHNICAL IMPLEMENTATION DETAILS

### 4.1 Security Schemes Configuration

```elixir
defmodule SparklineWeb.ApiSpec do
  def spec do
    %OpenApi{
      # ... existing config ...
      components: %OpenApiSpex.Components{
        schemas: existing_schemas(),
        securitySchemes: %{
          "BearerAuth" => %OpenApiSpex.SecurityScheme{
            type: "http",
            scheme: "bearer",
            bearerFormat: "JWT",
            description: """
            JWT Bearer token authentication.

            To authenticate:
            1. Call POST /api/v1/auth/login with email/password
            2. Copy the 'access_token' from response
            3. Click 'Authorize' button above
            4. Paste token and click 'Authorize'
            """
          },
          "ApiKeyAuth" => %OpenApiSpex.SecurityScheme{
            type: "apiKey",
            in: "header",
            name: "X-API-Key",
            description: "Workspace API key from settings"
          }
        }
      },
      security: [
        %{"BearerAuth" => []},
        %{"ApiKeyAuth" => []}
      ]
    }
  end
end
```

### 4.2 Controller Operation Updates

```elixir
operation :create_checkout_session,
  summary: "Create checkout session",
  description: """
  Creates a Stripe checkout session for subscription upgrade.

  Test Card Numbers:
  - Success: 4242 4242 4242 4242
  - Decline: 4000 0000 0000 0002
  - Requires Auth: 4000 0025 0000 3155

  Use any future expiry date and any 3-digit CVC.
  """,
  request_body: {
    "Checkout request",
    "application/json",
    CheckoutSessionRequest,
    required: true
  },
  responses: [
    ok: {
      "Checkout session created",
      "application/json",
      CheckoutSessionResponse,
      example: %{
        "url" => "https://checkout.stripe.com/test_session",
        "session_id" => "cs_test_a1b2c3",
        "expires_at" => "2025-01-15T12:00:00Z"
      }
    }
  ],
  security: [%{"BearerAuth" => []}],
  tags: ["Billing"]
```

### 4.3 Request/Response Examples

```elixir
defmodule CheckoutSessionRequest do
  OpenApiSpex.schema(%{
    title: "CheckoutSessionRequest",
    type: :object,
    required: [:plan_id],
    properties: %{
      plan_id: %Schema{
        type: :string,
        enum: ["starter", "professional", "enterprise"],
        example: "professional"
      },
      success_url: %Schema{
        type: :string,
        format: :uri,
        example: "https://app.sparkline.ai/billing/success",
        default: "https://app.sparkline.ai/billing/success"
      },
      cancel_url: %Schema{
        type: :string,
        format: :uri,
        example: "https://app.sparkline.ai/billing/cancel",
        default: "https://app.sparkline.ai/billing/cancel"
      },
      promo_code: %Schema{
        type: :string,
        example: "WELCOME20",
        description: "Optional promo code"
      }
    },
    example: %{
      "plan_id" => "professional",
      "success_url" => "https://app.sparkline.ai/billing/success",
      "cancel_url" => "https://app.sparkline.ai/billing/cancel",
      "promo_code" => "TESTPROMO"
    }
  })
end
```

---

## 5. ERROR HANDLING STANDARDIZATION

### 5.1 Error Response Schema

```elixir
defmodule ErrorResponse do
  OpenApiSpex.schema(%{
    title: "ErrorResponse",
    type: :object,
    required: [:error],
    properties: %{
      error: %Schema{
        type: :object,
        required: [:code, :message],
        properties: %{
          code: %Schema{
            type: :string,
            example: "insufficient_funds"
          },
          message: %Schema{
            type: :string,
            example: "Payment method declined due to insufficient funds"
          },
          details: %Schema{
            type: :object,
            additionalProperties: true,
            example: %{
              "decline_code" => "insufficient_funds",
              "payment_method" => "card_1234"
            }
          }
        }
      }
    }
  })
end
```

### 5.2 Standard Error Codes

| Code | HTTP Status | Description |
|------|------------|-------------|
| `unauthenticated` | 401 | Missing or invalid token |
| `unauthorized` | 403 | Insufficient permissions |
| `not_found` | 404 | Resource not found |
| `invalid_request` | 400 | Invalid request parameters |
| `payment_failed` | 402 | Payment processing failed |
| `quota_exceeded` | 429 | Usage limit exceeded |
| `server_error` | 500 | Internal server error |

---

## 6. TESTING & VALIDATION

### 6.1 Authentication Flow Test

```bash
# 1. Login
curl -X POST http://localhost:4000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"password123"}'

# 2. Use token in subsequent requests
curl -X GET http://localhost:4000/api/v1/billing/subscription \
  -H "Authorization: Bearer {token}"
```

### 6.2 Complete Billing Flow Test

```bash
# Full sandbox flow testing script
./test/scripts/billing_sandbox_flow.sh
```

### 6.3 Swagger UI Validation

1. Open http://localhost:4000/api/swaggerui
2. Click "Authorize" button
3. Enter bearer token
4. Execute each billing endpoint
5. Verify responses match schemas

---

## 7. SUCCESS METRICS

### 7.1 Completion Criteria

- [ ] All endpoints executable from Swagger UI
- [ ] Bearer authentication working
- [ ] Request examples for all operations
- [ ] Response examples with real data
- [ ] Error responses properly formatted
- [ ] Sandbox flow completable
- [ ] Non-developer friendly documentation

### 7.2 Quality Metrics

- Zero undefined schema references
- 100% endpoint documentation coverage
- All security requirements defined
- Complete request/response examples
- Standardized error handling

---

## 8. RISK MITIGATION

### 8.1 Identified Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| Schema reference errors | High | Validate all $ref paths |
| Token expiration confusion | Medium | Clear documentation |
| Sandbox data conflicts | Low | Isolated test workspaces |
| CORS issues | Medium | Proper headers configuration |

### 8.2 Rollback Plan

1. Keep backup of current openapi.json
2. Version control all changes
3. Feature flag for new endpoints
4. Gradual rollout per endpoint

---

## 9. IMPLEMENTATION TIMELINE

**Total Estimated Time**: 8-12 hours

| Phase | Duration | Dependencies | Deliverables |
|-------|----------|--------------|--------------|
| Phase 1: Auth | 2-3 hrs | None | Security schemes, auth flow |
| Phase 2: Billing | 3-4 hrs | Phase 1 | Complete operation specs |
| Phase 3: Sandbox | 2-3 hrs | Phase 2 | Test environment, data |
| Phase 4: Polish | 1-2 hrs | Phase 3 | Documentation, examples |

---

## 10. NEXT STEPS

### Immediate Actions (Next 30 minutes):

1. **Fix securitySchemes** in ApiSpec module
2. **Update BillingController** operation specs
3. **Generate new OpenAPI spec**
4. **Test authentication flow**
5. **Validate in Swagger UI**

### Command Sequence:

```bash
# 1. Update code
mix compile --force

# 2. Generate OpenAPI spec
mix openapi.spec.json --spec SparklineWeb.ApiSpec

# 3. Start server
mix phx.server

# 4. Test Swagger UI
open http://localhost:4000/api/swaggerui

# 5. Validate authentication
curl -X POST http://localhost:4000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"test123"}'
```

---

## APPENDIX A: Code Templates

### A.1 Complete ApiSpec with Security

```elixir
defmodule SparklineWeb.ApiSpec do
  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: info(),
      servers: servers(),
      paths: paths(),
      components: %OpenApiSpex.Components{
        schemas: schemas(),
        securitySchemes: security_schemes(),
        responses: common_responses(),
        parameters: common_parameters(),
        examples: examples(),
        requestBodies: request_bodies(),
        headers: headers()
      },
      security: default_security(),
      tags: tags(),
      externalDocs: external_docs()
    }
  end

  defp security_schemes do
    %{
      "BearerAuth" => bearer_auth_scheme(),
      "ApiKeyAuth" => api_key_scheme(),
      "OAuth2" => oauth2_scheme()
    }
  end

  defp bearer_auth_scheme do
    %OpenApiSpex.SecurityScheme{
      type: "http",
      scheme: "bearer",
      bearerFormat: "JWT",
      description: "JWT Bearer token from /api/v1/auth/login"
    }
  end

  defp default_security do
    [%{"BearerAuth" => []}]
  end
end
```

### A.2 Billing Controller with Complete Specs

```elixir
operation :create_checkout_session,
  summary: "Create Stripe checkout session",
  description: checkout_description(),
  parameters: checkout_parameters(),
  request_body: checkout_request_body(),
  responses: checkout_responses(),
  security: [%{"BearerAuth" => []}],
  tags: ["Billing"],
  callbacks: checkout_callbacks(),
  deprecated: false,
  operationId: "createCheckoutSession",
  externalDocs: %{
    description: "Stripe Checkout Documentation",
    url: "https://stripe.com/docs/api/checkout/sessions"
  }
```

---

**Document Version**: 1.0.0
**Created**: January 1, 2025
**Author**: Strategic Command
**Classification**: Strategic Implementation Roadmap

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
