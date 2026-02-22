# HTTP Status Code Implementation Guide

**Version**: 1.0.0
**Date**: 2026-01-09
**Purpose**: Technical implementation guide for HTTP status codes in Sparkline API

## Quick Reference Implementation

### 1. Credit-Related Status Codes

#### Insufficient Credits (402 Payment Required)

**Current Implementation** (`sparkline_analyze_controller.ex`):
```elixir
# Lines 178-186 and 191-200
conn
|> put_status(:payment_required)
|> JsonUtils.safe_json(%{
  error: %{
    code: "insufficient_credits",
    message: "No credits available. Please purchase credits.",
    upgrade_url: "/billing"
  }
})
|> halt()
```

#### Payment Method Required (402)

**To Implement** in `Billing.CreditsController`:
```elixir
def purchase(conn, params) do
  workspace = conn.assigns[:current_workspace]

  case Billing.get_payment_method(workspace) do
    nil ->
      conn
      |> put_status(:payment_required)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "payment_method_required",
          message: "No valid payment method found. Please add a payment method first.",
          details: %{
            add_payment_method_url: "/api/v1/billing/payment_methods"
          }
        }
      })
      |> halt()

    payment_method ->
      # Continue with purchase...
  end
end
```

### 2. Validation Error Status Codes

#### Standard Validation (422 Unprocessable Entity)

**Use FallbackController** (`fallback_controller.ex`):
```elixir
# Automatic handling via action_fallback
def create(conn, params) do
  with {:ok, resource} <- Context.create_resource(params) do
    # Success response
  end
  # Errors automatically handled by FallbackController
end
```

#### Custom Validation (400 Bad Request)

**Direct Implementation**:
```elixir
conn
|> put_status(:bad_request)
|> JsonUtils.safe_json(%{
  error: %{
    code: "invalid_package",
    message: "Invalid package ID or configuration",
    details: %{
      valid_packages: ["pkg_starter", "pkg_pro", "pkg_enterprise"]
    }
  }
})
```

### 3. Rate Limiting (429 Too Many Requests)

**Current Implementation** (`rate_limiter_plug.ex` lines 19-33):
```elixir
conn
|> put_status(429)
|> put_resp_header("retry-after", to_string(retry_after))
|> put_resp_header("x-rate-limit-limit", to_string(RateLimiter.limit()))
|> put_resp_header("x-rate-limit-remaining", "0")
|> put_resp_header("x-rate-limit-reset", to_string(System.system_time(:second) + retry_after))
|> json(%{
  error: "Too Many Requests",
  message: "Rate limit exceeded. Please try again later",
  retry_after: retry_after
})
|> halt()
```

### 4. Webhook Status Codes

#### Successful Processing (200 OK)

**Current Implementation** (`webhook_controller.ex` lines 28-30):
```elixir
conn
|> put_status(:ok)
|> json(%{received: true})
```

#### Invalid Signature (400 Bad Request)

**Current Implementation** (`webhook_controller.ex` lines 44-46):
```elixir
conn
|> put_status(:bad_request)
|> json(%{error: "Invalid signature"})
```

#### Duplicate Webhook - Idempotency (200 OK)

**Current Implementation** (`webhook_controller.ex` lines 22-30):
```elixir
case check_webhook_processed(event_id, "dodo") do
  {:already_processed, _result} ->
    Logger.info("Webhook event #{event_id} already processed - returning cached response")
    conn
    |> put_status(:ok)
    |> json(%{received: true})
```

### 5. Authentication/Authorization

#### Unauthorized (401)

**Via AuthPlug**:
```elixir
# Automatic via JWT pipeline
defp jwt_auth_with_workspace do
  plug SparklineWeb.Plugs.JWTAuthPlug
  plug SparklineWeb.Plugs.WorkspaceContextPlug
end
```

#### Forbidden (403)

**Custom Implementation**:
```elixir
def show(conn, %{"id" => resource_id}) do
  workspace = conn.assigns[:current_workspace]

  with {:ok, resource} <- Context.get_resource(resource_id),
       :ok <- authorize_workspace(resource, workspace) do
    render(conn, :show, resource: resource)
  else
    {:error, :unauthorized} ->
      conn
      |> put_status(:forbidden)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "workspace_access_denied",
          message: "No access to this resource in the current workspace"
        }
      })
  end
end
```

## Implementation Patterns

### Pattern 1: Using FallbackController

**When to Use**: Standard CRUD operations with Ecto changesets

```elixir
defmodule SparklineWeb.Api.V1.MyController do
  use SparklineWeb, :controller
  action_fallback SparklineWeb.FallbackController

  def create(conn, params) do
    with {:ok, result} <- Context.operation(params) do
      conn
      |> put_status(:created)
      |> render(:show, result: result)
    end
    # FallbackController handles all {:error, _} tuples
  end
end
```

### Pattern 2: Direct Error Responses

**When to Use**: Custom business logic errors, specific error codes

```elixir
defmodule SparklineWeb.Api.V1.MyController do
  use SparklineWeb, :controller
  alias SparklineWeb.JsonUtils

  def custom_action(conn, params) do
    case business_logic(params) do
      {:ok, result} ->
        render(conn, :show, result: result)

      {:error, :specific_error} ->
        conn
        |> put_status(:bad_request)
        |> JsonUtils.safe_json(%{
          error: %{
            code: "specific_error_code",
            message: "Detailed error message",
            details: %{additional: "context"}
          }
        })
        |> halt()
    end
  end
end
```

### Pattern 3: Plug-Based Error Handling

**When to Use**: Cross-cutting concerns (auth, rate limiting, quotas)

```elixir
defmodule SparklineWeb.Plugs.CustomPlug do
  import Plug.Conn
  alias SparklineWeb.JsonUtils

  def call(conn, _opts) do
    if check_condition(conn) do
      conn
    else
      conn
      |> put_status(:forbidden)
      |> JsonUtils.safe_json(%{
        error: %{
          code: "condition_failed",
          message: "Condition not met"
        }
      })
      |> halt()
    end
  end
end
```

## Testing Status Codes

### Controller Test Example

```elixir
defmodule SparklineWeb.Api.V1.CreditsControllerTest do
  use SparklineWeb.ConnCase

  describe "purchase/2" do
    test "returns 402 when no payment method", %{conn: conn, workspace: workspace} do
      # Ensure no payment method exists

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/billing/credits/purchase", %{
          credits: 100
        })

      assert json_response(conn, 402)
      assert %{
        "error" => %{
          "code" => "payment_method_required",
          "message" => message
        }
      } = json_response(conn, 402)
    end

    test "returns 400 for invalid package", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/billing/credits/purchase", %{
          package_id: "invalid"
        })

      assert json_response(conn, 400)
      assert %{"error" => %{"code" => "invalid_package"}} = json_response(conn, 400)
    end
  end
end
```

### Integration Test Example

```elixir
defmodule Sparkline.Integration.ErrorHandlingTest do
  use Sparkline.IntegrationCase

  @tag :integration
  test "rate limiting returns proper status and headers" do
    # Exceed rate limit
    for _ <- 1..100 do
      post_api("/api/v1/analyses", %{content: "test"})
    end

    # Next request should be rate limited
    response = post_api("/api/v1/analyses", %{content: "test"})

    assert response.status == 429
    assert response.headers["retry-after"]
    assert response.headers["x-rate-limit-remaining"] == "0"
    assert response.body["error"]["code"] == "rate_limited"
  end
end
```

## Common Pitfalls and Solutions

### Pitfall 1: Inconsistent Error Format

**Problem**: Mixing different error response formats
```elixir
# BAD - Inconsistent
json(conn, %{error: "Something went wrong"})
json(conn, %{message: "Error occurred"})
json(conn, %{errors: ["Invalid"]})
```

**Solution**: Always use canonical format
```elixir
# GOOD - Consistent
JsonUtils.safe_json(conn, %{
  error: %{
    code: "error_code",
    message: "Human readable message"
  }
})
```

### Pitfall 2: Wrong Status for Business Logic

**Problem**: Using 500 for business logic errors
```elixir
# BAD - 500 for business logic
{:error, :insufficient_funds} ->
  put_status(conn, 500)  # Wrong!
```

**Solution**: Use appropriate 4xx status
```elixir
# GOOD - 402 for payment issues
{:error, :insufficient_funds} ->
  put_status(conn, 402)  # Correct!
```

### Pitfall 3: Missing halt() After Error

**Problem**: Forgetting to halt after error response
```elixir
# BAD - Missing halt
conn
|> put_status(:bad_request)
|> json(%{error: "Invalid"})
# Execution continues!
```

**Solution**: Always halt after error
```elixir
# GOOD - Proper halt
conn
|> put_status(:bad_request)
|> json(%{error: "Invalid"})
|> halt()
```

## Monitoring and Alerts

### Key Metrics to Track

```elixir
# Telemetry events to monitor
:telemetry.execute(
  [:sparkline, :api, :error],
  %{count: 1},
  %{
    status_code: 402,
    error_code: "insufficient_credits",
    endpoint: "analyze",
    workspace_id: workspace_id
  }
)
```

### Alert Thresholds

| Metric | Threshold | Action |
|--------|-----------|--------|
| 5xx errors | > 1% of requests | Page on-call |
| 402 errors | > 10% of requests | Alert billing team |
| 429 rate limits | > 5% of requests | Review rate limits |
| 401 errors spike | > 50 in 5 min | Security alert |

## Migration Checklist

- [ ] Update all controllers to use consistent error format
- [ ] Add FallbackController to all API controllers
- [ ] Implement rate limiting on all endpoints
- [ ] Add comprehensive error tracking
- [ ] Update API documentation
- [ ] Test all error scenarios
- [ ] Monitor error rates post-deployment
- [ ] Update frontend error handling

## File Locations Reference

| Component | File Path |
|-----------|-----------|
| FallbackController | `lib/sparkline_web/controllers/fallback_controller.ex` |
| RateLimiterPlug | `lib/sparkline_web/plugs/rate_limiter_plug.ex` |
| JsonUtils | `lib/sparkline_web/json_utils.ex` |
| AuthPlug | `lib/sparkline_web/plugs/jwt_auth_plug.ex` |
| WebhookController | `lib/sparkline_web/controllers/webhook_controller.ex` |
| AnalyzeController | `lib/sparkline_web/controllers/sparkline_analyze_controller.ex` |
| BillingController | `lib/sparkline_web/controllers/api/v1/billing_controller.ex` |

## Next Steps

1. **Immediate Actions**:
   - Implement missing status codes for credit purchases
   - Add comprehensive webhook status handling
   - Ensure all endpoints use FallbackController

2. **Short Term** (This Sprint):
   - Add integration tests for all error scenarios
   - Update API documentation with status codes
   - Implement error tracking dashboard

3. **Long Term** (Next Quarter):
   - Add circuit breakers for external services
   - Implement adaptive rate limiting
   - Create error recovery automation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
