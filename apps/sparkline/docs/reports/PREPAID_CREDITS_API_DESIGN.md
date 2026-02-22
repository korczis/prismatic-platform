# Sparkline Prepaid Credits API Design

**Version**: 1.0.0
**Generated**: 2026-01-09
**Purpose**: Design specification for prepaid credit purchase endpoints following existing Sparkline patterns

## Executive Summary

This document specifies the design for prepaid credit purchase functionality in Sparkline, allowing users to purchase credits directly via API without traditional subscription plans. This follows the existing patterns established in the Sparkline API codebase.

## API Endpoints

### 1. Purchase Credits

**Endpoint**: `POST /api/v1/billing/credits/purchase`

**Authentication**: JWT Bearer token (via `jwt_auth_with_workspace` pipeline)

**Purpose**: Initiate a prepaid credit purchase

**Request Body**:
```json
{
  "amount": 100,
  "credits": 1000,
  "currency": "usd",
  "payment_method_id": "pm_xxx",
  "return_url": "https://app.example.com/billing/success"
}
```

**Success Response (202 Accepted)**:
```json
{
  "data": {
    "purchase_id": "pur_abc123",
    "status": "pending",
    "checkout_url": "https://checkout.dodo.com/session/cs_xxx",
    "credits": 1000,
    "amount": 100,
    "currency": "usd",
    "expires_at": "2026-01-09T12:00:00Z"
  }
}
```

**Error Response (402 Payment Required)**:
```json
{
  "error": {
    "code": "payment_method_required",
    "message": "No valid payment method found. Please add a payment method first.",
    "details": {
      "add_payment_method_url": "/api/v1/billing/payment_methods"
    }
  }
}
```

### 2. Get Credit Packages

**Endpoint**: `GET /api/v1/billing/credits/packages`

**Authentication**: Optional JWT Bearer token

**Purpose**: List available prepaid credit packages with bulk discounts

**Response (200 OK)**:
```json
{
  "data": {
    "packages": [
      {
        "id": "pkg_starter",
        "name": "Starter Pack",
        "credits": 100,
        "amount": 10,
        "currency": "usd",
        "unit_price": 0.10,
        "discount_percent": 0,
        "description": "Perfect for trying out Sparkline"
      },
      {
        "id": "pkg_pro",
        "name": "Pro Pack",
        "credits": 500,
        "amount": 40,
        "currency": "usd",
        "unit_price": 0.08,
        "discount_percent": 20,
        "description": "20% discount for professionals",
        "popular": true
      },
      {
        "id": "pkg_enterprise",
        "name": "Enterprise Pack",
        "credits": 2000,
        "amount": 120,
        "currency": "usd",
        "unit_price": 0.06,
        "discount_percent": 40,
        "description": "Best value for teams"
      }
    ],
    "custom_pricing": {
      "enabled": true,
      "min_credits": 50,
      "max_credits": 10000,
      "price_per_credit": 0.10,
      "bulk_discounts": [
        {"min_credits": 500, "discount_percent": 20},
        {"min_credits": 1000, "discount_percent": 30},
        {"min_credits": 5000, "discount_percent": 40}
      ]
    }
  }
}
```

### 3. Purchase History

**Endpoint**: `GET /api/v1/billing/credits/purchases`

**Authentication**: JWT Bearer token (via `jwt_auth_with_workspace` pipeline)

**Purpose**: List credit purchase history for the workspace

**Query Parameters**:
- `page` (optional): Page number (default: 1)
- `per_page` (optional): Items per page (default: 20, max: 100)
- `status` (optional): Filter by status (pending, completed, failed, refunded)

**Response (200 OK)**:
```json
{
  "data": {
    "purchases": [
      {
        "id": "pur_abc123",
        "credits": 500,
        "amount": 40,
        "currency": "usd",
        "status": "completed",
        "payment_provider": "dodo",
        "payment_id": "pi_xxx",
        "purchased_at": "2026-01-08T10:30:00Z",
        "metadata": {
          "package_id": "pkg_pro",
          "discount_applied": 20
        }
      }
    ],
    "pagination": {
      "page": 1,
      "per_page": 20,
      "total_pages": 3,
      "total_entries": 45
    }
  }
}
```

### 4. Get Purchase Status

**Endpoint**: `GET /api/v1/billing/credits/purchases/:id`

**Authentication**: JWT Bearer token

**Purpose**: Check status of a specific credit purchase

**Response (200 OK)**:
```json
{
  "data": {
    "id": "pur_abc123",
    "status": "completed",
    "credits": 500,
    "amount": 40,
    "currency": "usd",
    "balance_before": 50,
    "balance_after": 550,
    "payment_provider": "dodo",
    "payment_id": "pi_xxx",
    "purchased_at": "2026-01-08T10:30:00Z"
  }
}
```

## Implementation Architecture

### Controller Structure

```elixir
defmodule SparklineWeb.Api.V1.Billing.CreditsController do
  use SparklineWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Sparkline.Billing.PrepaidCredits
  alias Sparkline.Billing.LedgerIntegration

  # No QuotaEnforcer needed - this is a purchase flow

  operation(:purchase, ...)
  def purchase(conn, params) do
    workspace = conn.assigns[:current_workspace]

    with {:ok, checkout_session} <- PrepaidCredits.create_purchase(workspace, params),
         {:ok, _audit} <- audit_purchase_initiated(workspace, checkout_session) do
      conn
      |> put_status(:accepted)
      |> render(:purchase_initiated, session: checkout_session)
    end
  end

  operation(:packages, ...)
  def packages(conn, _params) do
    packages = PrepaidCredits.get_packages()
    render(conn, :packages, packages: packages)
  end

  operation(:history, ...)
  def history(conn, params) do
    workspace = conn.assigns[:current_workspace]
    purchases = PrepaidCredits.list_purchases(workspace, params)
    render(conn, :history, purchases: purchases)
  end

  operation(:show, ...)
  def show(conn, %{"id" => purchase_id}) do
    workspace = conn.assigns[:current_workspace]

    with {:ok, purchase} <- PrepaidCredits.get_purchase(workspace, purchase_id) do
      render(conn, :show, purchase: purchase)
    end
  end
end
```

### Service Module

```elixir
defmodule Sparkline.Billing.PrepaidCredits do
  @moduledoc """
  Service module for prepaid credit purchases.
  Integrates with payment providers and credit ledger.
  """

  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Billing.Providers.Dodo

  def create_purchase(workspace, params) do
    # 1. Calculate pricing based on credits requested
    # 2. Create checkout session with provider
    # 3. Store pending purchase record
    # 4. Return checkout URL
  end

  def complete_purchase(purchase_id, payment_id) do
    # Called by webhook when payment succeeds
    # Uses LedgerIntegration.credit_purchase!/4
  end

  def get_packages() do
    # Return configured credit packages
  end

  def list_purchases(workspace, params) do
    # Query purchase history with pagination
  end
end
```

### OpenAPISpex Schemas

```elixir
defmodule SparklineWeb.Schemas.PrepaidCreditsApi do
  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule PurchaseRequest do
    OpenApiSpex.schema(%{
      title: "PurchaseRequest",
      type: :object,
      required: [:credits],
      properties: %{
        credits: %Schema{type: :integer, minimum: 50},
        payment_method_id: %Schema{type: :string},
        return_url: %Schema{type: :string, format: :uri}
      }
    })
  end

  defmodule PurchaseResponse do
    OpenApiSpex.schema(%{
      title: "PurchaseResponse",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            purchase_id: %Schema{type: :string},
            status: %Schema{type: :string, enum: ["pending", "completed", "failed"]},
            checkout_url: %Schema{type: :string, format: :uri},
            credits: %Schema{type: :integer},
            amount: %Schema{type: :number},
            currency: %Schema{type: :string}
          }
        }
      }
    })
  end

  # ... additional schemas
end
```

### Router Integration

```elixir
# In router.ex, add to the JWT + Workspace authenticated scope:
scope "/api/v1", SparklineWeb.Api.V1 do
  pipe_through [:api, :api_spec, :security, :jwt_auth_with_workspace]

  # Prepaid Credits Management
  scope "/billing/credits" do
    post "/purchase", Billing.CreditsController, :purchase
    get "/packages", Billing.CreditsController, :packages
    get "/purchases", Billing.CreditsController, :history
    get "/purchases/:id", Billing.CreditsController, :show
  end
end
```

## Error Handling

Following existing Sparkline patterns:

### Standard Error Codes

| Code | HTTP Status | Description |
|------|-------------|-------------|
| `insufficient_credits` | 402 | Not enough credits for operation |
| `payment_method_required` | 402 | No payment method configured |
| `invalid_package` | 400 | Invalid package ID or configuration |
| `purchase_not_found` | 404 | Purchase ID not found |
| `payment_failed` | 422 | Payment processing failed |
| `unauthorized` | 401 | Authentication required |

### Error Response Format

```json
{
  "error": {
    "code": "error_code",
    "message": "Human-readable error message",
    "details": {
      "field": "Additional context"
    }
  }
}
```

## Integration with Existing Systems

### Credit Ledger Integration

The prepaid credits system will use the existing `LedgerIntegration` module:

```elixir
# When payment succeeds (via webhook):
LedgerIntegration.credit_purchase!(
  workspace_id,
  "prepaid_custom",  # Special plan_id for prepaid
  payment_id,
  provider: "dodo",
  credits: 500,
  amount_cents: 4000
)
```

### Quota Enforcement

The existing `QuotaEnforcer` plug already handles credit consumption:
- Analysis endpoints will continue to consume credits atomically
- No changes needed to quota enforcement
- Credit balance checking remains the same

### Audit Trail

All purchases will be logged via existing audit system:
```elixir
Billing.create_audit_log(workspace, "credit.purchased_prepaid", %{
  credits: 500,
  amount: 4000,
  payment_id: "pi_xxx",
  package_id: "pkg_pro"
})
```

## Security Considerations

1. **Authentication**: All purchase endpoints require JWT authentication
2. **Workspace Isolation**: Purchases are scoped to authenticated workspace
3. **Payment Security**: Leverage existing provider integrations (Dodo/Stripe)
4. **Idempotency**: Use request IDs to prevent duplicate purchases
5. **Webhook Verification**: Validate webhook signatures from payment providers

## Migration Path

For users transitioning from subscriptions to prepaid:

1. **Hybrid Model**: Support both subscription and prepaid simultaneously
2. **Credit Balance**: Unified balance regardless of source
3. **Auto-Migration**: Option to convert subscription credits to prepaid
4. **Grandfathering**: Existing subscriptions continue to work

## Testing Strategy

### Unit Tests
- Credit calculation with bulk discounts
- Package configuration validation
- Purchase state transitions

### Integration Tests
- Full purchase flow with mock provider
- Webhook processing
- Credit ledger updates

### Contract Tests
- OpenAPISpex validation
- Request/response schema compliance
- Error response formats

## Rollout Plan

### Phase 1: Backend Implementation (Week 1)
- [ ] Service module (`PrepaidCredits`)
- [ ] Controller with OpenAPISpex
- [ ] Database migrations for purchases table
- [ ] Webhook handling for completion

### Phase 2: Testing & Documentation (Week 2)
- [ ] Comprehensive test suite
- [ ] API documentation in Swagger
- [ ] Integration guides
- [ ] Error handling scenarios

### Phase 3: Frontend Integration (Week 3)
- [ ] Purchase UI in billing section
- [ ] Package selection interface
- [ ] Purchase history view
- [ ] Receipt/invoice generation

### Phase 4: Production Release (Week 4)
- [ ] Staged rollout to beta users
- [ ] Monitoring and alerting
- [ ] Performance optimization
- [ ] Full production release

## Success Metrics

1. **Conversion Rate**: % of users purchasing credits
2. **Average Purchase Value**: Mean credit purchase amount
3. **Repeat Purchase Rate**: Users making multiple purchases
4. **API Response Time**: <200ms for all endpoints
5. **Payment Success Rate**: >95% successful transactions

## Conclusion

This prepaid credits API design follows all established Sparkline patterns:
- OpenAPISpex contract enforcement
- JWT + Workspace authentication
- Atomic credit ledger operations
- Comprehensive error handling
- Audit trail for compliance

The implementation integrates seamlessly with existing billing infrastructure while providing flexibility for users who prefer prepaid over subscriptions.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
