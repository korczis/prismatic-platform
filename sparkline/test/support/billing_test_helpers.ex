defmodule SparklineWeb.BillingTestHelpers do
  @moduledoc """
  Test helpers for billing contract tests.

  Provides utilities for:
  - JWT token generation with workspace context
  - Mock billing provider configuration
  - Test data generation
  - Assertion helpers for billing responses
  """

  import ExUnit.Assertions
  alias Sparkline.Auth
  alias Sparkline.Workspace

  @doc """
  Generate a valid JWT token for testing billing endpoints.

  ## Options
    * `:user_id` - User ID to encode in token
    * `:workspace_id` - Workspace ID to encode in token
    * `:exp` - Expiration time (defaults to 1 hour from now)
    * `:scopes` - List of scopes (defaults to ["billing"])
  """
  def generate_jwt_token(opts \\ []) do
    user_id = Keyword.get(opts, :user_id, "user_#{System.unique_integer([:positive])}")
    workspace_id = Keyword.get(opts, :workspace_id, "ws_#{System.unique_integer([:positive])}")
    exp = Keyword.get(opts, :exp, System.system_time(:second) + 3600)
    scopes = Keyword.get(opts, :scopes, ["billing"])

    claims = %{
      "sub" => user_id,
      "workspace_id" => workspace_id,
      "exp" => exp,
      "scopes" => scopes,
      "typ" => "access"
    }

    # Try to use real Guardian if available, otherwise create mock JWT
    if Code.ensure_loaded?(Sparkline.Auth.Guardian) do
      case Sparkline.Auth.Guardian.encode_and_sign(%{id: user_id}, claims) do
        {:ok, token, _full_claims} -> {:ok, token}
        {:error, reason} -> {:error, reason}
      end
    else
      # Create a mock JWT-like token for testing
      header = Base.url_encode64(Jason.encode!(%{"alg" => "HS256", "typ" => "JWT"}))
      payload = Base.url_encode64(Jason.encode!(claims))
      signature = Base.url_encode64("test_signature")

      {:ok, "#{header}.#{payload}.#{signature}"}
    end
  end

  @doc """
  Generate an expired JWT token for testing.
  """
  def generate_expired_jwt_token(opts \\ []) do
    opts = Keyword.put(opts, :exp, System.system_time(:second) - 3600)
    generate_jwt_token(opts)
  end

  @doc """
  Generate a JWT token without workspace context.
  """
  def generate_jwt_without_workspace(opts \\ []) do
    user_id = Keyword.get(opts, :user_id, "user_#{System.unique_integer([:positive])}")

    claims = %{
      "sub" => user_id,
      "exp" => System.system_time(:second) + 3600,
      "typ" => "access"
      # No workspace_id
    }

    if Code.ensure_loaded?(Sparkline.Auth.Guardian) do
      case Sparkline.Auth.Guardian.encode_and_sign(%{id: user_id}, claims) do
        {:ok, token, _full_claims} -> {:ok, token}
        {:error, reason} -> {:error, reason}
      end
    else
      header = Base.url_encode64(Jason.encode!(%{"alg" => "HS256", "typ" => "JWT"}))
      payload = Base.url_encode64(Jason.encode!(claims))
      signature = Base.url_encode64("test_signature")

      {:ok, "#{header}.#{payload}.#{signature}"}
    end
  end

  @doc """
  Configure mock billing provider for tests.

  This replaces the real billing provider with a test mock
  that returns predictable responses.

  Call this in your test setup and it will return a function
  to restore the original provider.
  """
  def setup_mock_billing_provider do
    old_provider = Application.get_env(:sparkline, :billing_provider)
    Application.put_env(:sparkline, :billing_provider, SparklineWeb.MockBillingProvider)

    # Return a cleanup function
    fn ->
      if old_provider do
        Application.put_env(:sparkline, :billing_provider, old_provider)
      else
        Application.delete_env(:sparkline, :billing_provider)
      end
    end
  end

  @doc """
  Assert that a response contains the canonical error format.
  """
  def assert_canonical_error(response, expected_status, expected_code \\ nil) do
    assert response.status == expected_status

    body = Jason.decode!(response.resp_body)

    # Must have error object
    assert Map.has_key?(body, "error"), "Response missing 'error' key"

    error = body["error"]

    # Must have code and message
    assert Map.has_key?(error, "code"), "Error missing 'code'"
    assert Map.has_key?(error, "message"), "Error missing 'message'"

    # Check specific code if provided
    if expected_code do
      assert error["code"] == expected_code,
             "Expected error code '#{expected_code}', got '#{error["code"]}'"
    end

    error
  end

  @doc """
  Assert that a response contains a valid subscription object.
  """
  def assert_subscription_response(response) do
    assert response.status == 200

    body = Jason.decode!(response.resp_body)

    # Check required fields
    assert Map.has_key?(body, "id")
    assert Map.has_key?(body, "status")
    assert Map.has_key?(body, "plan_id") or Map.has_key?(body, "plan")

    # Validate status
    assert body["status"] in ["active", "trialing", "past_due", "canceled", "incomplete"]

    body
  end

  @doc """
  Assert that a response contains a valid usage summary.
  """
  def assert_usage_response(response) do
    assert response.status == 200

    body = Jason.decode!(response.resp_body)

    # Check required fields
    assert Map.has_key?(body, "workspace_id") or Map.has_key?(body, "usage")

    if Map.has_key?(body, "usage") do
      usage = body["usage"]
      assert is_map(usage)

      # Should have at least one usage type
      assert map_size(usage) > 0

      # All values should be numbers
      Enum.each(usage, fn {_key, value} ->
        assert is_number(value) and value >= 0
      end)
    end

    body
  end

  @doc """
  Assert that a response contains a valid quota check result.
  """
  def assert_quota_response(response) do
    assert response.status in [200, 402]

    body = Jason.decode!(response.resp_body)

    if response.status == 200 do
      assert body["status"] == "within_quota"
      assert Map.has_key?(body, "details")

      details = body["details"]
      assert Map.has_key?(details, "remaining")
      assert is_number(details["remaining"])
    else
      # 402 Payment Required
      assert body["status"] == "quota_exceeded" or Map.has_key?(body, "error")

      if Map.has_key?(body, "upgrade_url") do
        assert is_binary(body["upgrade_url"])
      end
    end

    body
  end

  @doc """
  Generate test billing data for seeding.
  """
  def generate_test_billing_data(workspace_id) do
    %{
      invoices: [
        %{
          id: "inv_test_#{Ecto.UUID.generate()}",
          workspace_id: workspace_id,
          amount: 9900,
          currency: "usd",
          status: "paid",
          period_start: DateTime.utc_now() |> DateTime.add(-30, :day),
          period_end: DateTime.utc_now()
        },
        %{
          id: "inv_test_#{Ecto.UUID.generate()}",
          workspace_id: workspace_id,
          amount: 9900,
          currency: "usd",
          status: "pending",
          period_start: DateTime.utc_now(),
          period_end: DateTime.utc_now() |> DateTime.add(30, :day)
        }
      ],
      payment_methods: [
        %{
          id: "pm_test_#{Ecto.UUID.generate()}",
          workspace_id: workspace_id,
          type: "card",
          last4: "4242",
          brand: "visa",
          is_default: true
        },
        %{
          id: "pm_test_#{Ecto.UUID.generate()}",
          workspace_id: workspace_id,
          type: "card",
          last4: "5555",
          brand: "mastercard",
          is_default: false
        }
      ],
      usage_events: [
        %{
          workspace_id: workspace_id,
          event_type: "analysis",
          quantity: 1,
          timestamp: DateTime.utc_now() |> DateTime.add(-1, :hour)
        },
        %{
          workspace_id: workspace_id,
          event_type: "image_analysis",
          quantity: 1,
          timestamp: DateTime.utc_now() |> DateTime.add(-2, :hour)
        }
      ]
    }
  end

  @doc """
  Create a test subscription for a workspace.
  """
  def create_test_subscription(workspace_id, plan \\ "standard") do
    %{
      id: "sub_test_#{Ecto.UUID.generate()}",
      workspace_id: workspace_id,
      plan_id: plan,
      status: "active",
      current_period_start: DateTime.utc_now() |> DateTime.add(-15, :day),
      current_period_end: DateTime.utc_now() |> DateTime.add(15, :day),
      cancel_at_period_end: false
    }
  end

  @doc """
  Simulate a webhook payload from a payment provider.
  """
  def simulate_webhook_payload(event_type, workspace_id) do
    case event_type do
      "payment.succeeded" ->
        %{
          "event_type" => "payment.succeeded",
          "workspace_id" => workspace_id,
          "payment_id" => "pay_#{Ecto.UUID.generate()}",
          "plan_id" => "standard",
          "amount" => 3000,
          "currency" => "usd"
        }

      "payment.failed" ->
        %{
          "event_type" => "payment.failed",
          "workspace_id" => workspace_id,
          "payment_id" => "pay_#{Ecto.UUID.generate()}",
          "failure_reason" => "insufficient_funds",
          "amount" => 9900
        }

      "payment.refunded" ->
        %{
          "event_type" => "payment.refunded",
          "workspace_id" => workspace_id,
          "original_payment_id" => "pay_#{Ecto.UUID.generate()}",
          "refund_amount" => 9900,
          "reason" => "customer_request"
        }

      _ ->
        %{
          "event_type" => event_type,
          "workspace_id" => workspace_id
        }
    end
  end

  @doc """
  Generate a webhook signature for testing.
  """
  def generate_webhook_signature(payload, secret \\ "test_webhook_secret") do
    payload_string = Jason.encode!(payload)

    :crypto.mac(:hmac, :sha256, secret, payload_string)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Assert that all required billing endpoints are available.
  """
  def assert_billing_endpoints_available(_conn) do
    endpoints = [
      "/api/v1/billing/subscription",
      "/api/v1/billing/usage",
      "/api/v1/billing/invoices",
      "/api/v1/billing/payment_methods",
      "/api/v1/billing/plans"
    ]

    for endpoint <- endpoints do
      # OPTIONS request to check if endpoint exists
      test_conn =
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_req_header("access-control-request-method", "GET")

      test_conn = Phoenix.ConnTest.dispatch(test_conn, SparklineWeb.Endpoint, :options, endpoint)

      # Should not return 404
      refute test_conn.status == 404, "Endpoint #{endpoint} not found"
    end
  end
end

# Mock Billing Provider for Testing
defmodule SparklineWeb.MockBillingProvider do
  @moduledoc """
  Mock billing provider that returns predictable responses for testing.
  """

  def create_checkout_session(_workspace, plan_id, _success_url, _cancel_url) do
    {:ok,
     %{
       id: "cs_test_#{Ecto.UUID.generate()}",
       url: "https://mock.example.com/checkout/#{plan_id}",
       plan_id: plan_id
     }}
  end

  def create_portal_session(_workspace, _return_url) do
    {:ok,
     %{
       id: "ps_test_#{Ecto.UUID.generate()}",
       url: "https://mock.example.com/portal"
     }}
  end

  def get_subscription(_workspace) do
    {:ok,
     %{
       id: "sub_test_mock",
       status: "active",
       plan_id: "standard"
     }}
  end

  def cancel_subscription(_subscription, opts \\ []) do
    immediate = Keyword.get(opts, :immediate, false)

    {:ok,
     %{
       id: "sub_test_canceled",
       status: if(immediate, do: "canceled", else: "active"),
       cancel_at_period_end: not immediate
     }}
  end

  def list_payment_methods(_workspace) do
    {:ok,
     [
       %{
         id: "pm_test_1",
         type: "card",
         last4: "4242",
         brand: "visa",
         is_default: true
       }
     ]}
  end

  def add_payment_method(_workspace, payment_details) do
    {:ok,
     %{
       id: "pm_test_new",
       type: Map.get(payment_details, "type", "card"),
       last4: "1234",
       brand: "visa",
       is_default: false
     }}
  end

  def remove_payment_method(_method) do
    {:ok, %{}}
  end

  def set_default_payment_method(_workspace, method) do
    {:ok, Map.put(method, :is_default, true)}
  end
end
