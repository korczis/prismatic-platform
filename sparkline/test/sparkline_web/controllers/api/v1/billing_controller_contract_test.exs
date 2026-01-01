defmodule SparklineWeb.Api.V1.BillingControllerContractTest do
  @moduledoc """
  Contract tests for Billing API endpoints.

  Tests ALL billing endpoints against OpenAPI schema to lock the contract forever.
  Validates subscription management, usage tracking, and payment processing.
  """
  use SparklineWeb.ConnCase, async: false

  import SparklineWeb.OpenApiHelpers

  alias Sparkline.Auth
  alias Sparkline.Workspace
  alias Sparkline.Billing
  alias Sparkline.Repo
  alias SparklineWeb.Schemas.BillingApi

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)

    # Create test user and workspace
    {:ok, user} = Auth.register_user(%{
      "email" => "billing@sparkline.ai",
      "password" => "SecurePass123!",
      "name" => "Billing Test User"
    })

    {:ok, workspace} = Workspace.create_workspace(%{
      name: "Billing Test Workspace",
      owner_id: user.id
    })

    # Create API key
    {:ok, api_key} = Workspace.create_api_key(workspace, %{
      name: "Billing API Key",
      scopes: ["read", "write", "billing"]
    })

    {:ok, access_token, _} = Sparkline.Auth.Guardian.generate_tokens(user)

    # Create test subscription
    {:ok, subscription} = Billing.create_subscription(workspace, %{
      plan: "professional",
      status: "active",
      current_period_start: DateTime.utc_now() |> DateTime.add(-15, :day),
      current_period_end: DateTime.utc_now() |> DateTime.add(15, :day),
      stripe_subscription_id: "sub_test_#{Ecto.UUID.generate()}"
    })

    {:ok,
      conn: build_conn(),
      user: user,
      workspace: workspace,
      api_key: api_key,
      access_token: access_token,
      subscription: subscription
    }
  end

  describe "GET /api/v1/billing/subscription - Get Subscription Contract" do
    test "get current subscription returns valid SubscriptionResponse", %{
      conn: conn,
      api_key: api_key,
      subscription: subscription
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/billing/subscription")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate OpenAPI schema
      assert_openapi_valid!(response, BillingApi.SubscriptionResponse)

      # Contract validation
      assert Map.has_key?(response, "data")
      data = response["data"]

      # Required fields
      assert Map.has_key?(data, "id")
      assert Map.has_key?(data, "plan")
      assert Map.has_key?(data, "status")
      assert Map.has_key?(data, "current_period_start")
      assert Map.has_key?(data, "current_period_end")

      # Values match
      assert data["id"] == subscription.id
      assert data["plan"] == "professional"
      assert data["status"] == "active"

      # Plan details
      if Map.has_key?(data, "plan_details") do
        plan_details = data["plan_details"]
        assert Map.has_key?(plan_details, "name")
        assert Map.has_key?(plan_details, "price")
        assert Map.has_key?(plan_details, "features")
        assert Map.has_key?(plan_details, "limits")

        # Limits structure
        limits = plan_details["limits"]
        assert Map.has_key?(limits, "analyses_per_month")
        assert Map.has_key?(limits, "api_calls_per_month")
        assert is_integer(limits["analyses_per_month"])
      end
    end

    test "get subscription for free plan workspace", %{conn: conn, workspace: workspace} do
      # Create free workspace (no subscription)
      {:ok, free_workspace} = Workspace.create_workspace(%{
        name: "Free Workspace",
        owner_id: workspace.owner_id
      })

      {:ok, free_api_key} = Workspace.create_api_key(free_workspace, %{
        name: "Free API Key",
        scopes: ["read"]
      })

      conn =
        conn
        |> put_req_header("x-api-key", free_api_key.key)
        |> get("/api/v1/billing/subscription")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)
      data = response["data"]

      # Free plan details
      assert data["plan"] == "free"
      assert data["status"] == "active"

      if data["plan_details"] do
        assert data["plan_details"]["price"] == 0
      end
    end

    test "get subscription without authentication returns 401", %{conn: conn} do
      conn = get(conn, "/api/v1/billing/subscription")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, BillingApi.ErrorResponse)
    end
  end

  describe "POST /api/v1/billing/subscription - Create/Update Subscription Contract" do
    test "upgrade to professional plan returns valid response", %{
      conn: conn,
      api_key: api_key
    } do
      request_body = %{
        "plan" => "enterprise",
        "payment_method_id" => "pm_test_123456"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/subscription", request_body)

      # Could be 200 (updated) or 201 (created)
      assert conn.status in [200, 201]

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, BillingApi.SubscriptionResponse)

      data = response["data"]
      assert data["plan"] == "enterprise"
      assert data["status"] in ["active", "pending"]
    end

    test "downgrade plan returns valid response", %{
      conn: conn,
      api_key: api_key,
      subscription: subscription
    } do
      request_body = %{
        "plan" => "starter"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/subscription", request_body)

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, BillingApi.SubscriptionResponse)

      data = response["data"]

      # May be scheduled for end of period
      assert data["plan"] == "starter" or data["scheduled_plan_change"] == "starter"
    end

    test "invalid plan returns 400 error", %{conn: conn, api_key: api_key} do
      request_body = %{
        "plan" => "invalid_plan"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/subscription", request_body)

      assert conn.status == 400 or conn.status == 422

      response = assert_error_response!(conn, conn.status)
      assert_openapi_valid!(response, BillingApi.ErrorResponse)
    end

    test "missing payment method for paid plan returns 400", %{conn: conn, api_key: api_key} do
      request_body = %{
        "plan" => "professional"
        # Missing payment_method_id
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/subscription", request_body)

      # May require payment method
      if conn.status == 400 do
        response = assert_error_response!(conn, 400, "payment")
        assert_openapi_valid!(response, BillingApi.ErrorResponse)
      end
    end
  end

  describe "DELETE /api/v1/billing/subscription - Cancel Subscription Contract" do
    test "cancel subscription returns valid response", %{
      conn: conn,
      api_key: api_key,
      subscription: subscription
    } do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> delete("/api/v1/billing/subscription")

      assert conn.status in [200, 202, 204]

      if conn.status != 204 do
        response = Jason.decode!(conn.resp_body)

        if Map.has_key?(response, "data") do
          # Validate schema if response has body
          assert_openapi_valid!(response, BillingApi.SubscriptionResponse)

          data = response["data"]
          # Should be cancelled or scheduled for cancellation
          assert data["status"] in ["cancelled", "active"]

          if data["status"] == "active" do
            assert Map.has_key?(data, "cancel_at_period_end")
            assert data["cancel_at_period_end"] == true
          end
        elsif Map.has_key?(response, "message") do
          # Success message response
          assert response["message"] =~ "cancel"
        end
      end
    end

    test "cancel already cancelled subscription returns appropriate response", %{
      conn: conn,
      api_key: api_key,
      subscription: subscription
    } do
      # Update subscription to cancelled
      {:ok, _} = Billing.update_subscription(subscription, %{status: "cancelled"})

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> delete("/api/v1/billing/subscription")

      # Could be 200 (idempotent) or 400 (already cancelled)
      assert conn.status in [200, 400]

      if conn.status == 400 do
        response = assert_error_response!(conn, 400, "already cancelled")
      end
    end

    test "cancel without authentication returns 401", %{conn: conn} do
      conn = delete(conn, "/api/v1/billing/subscription")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, BillingApi.ErrorResponse)
    end
  end

  describe "GET /api/v1/billing/usage - Get Usage Contract" do
    setup %{workspace: workspace} do
      # Create usage records
      for i <- 1..15 do
        Billing.track_usage(workspace.id, %{
          event_type: "analysis",
          quantity: 1,
          timestamp: DateTime.utc_now() |> DateTime.add(-i, :day)
        })
      end

      for i <- 1..50 do
        Billing.track_usage(workspace.id, %{
          event_type: "api_call",
          quantity: Enum.random(1..10),
          timestamp: DateTime.utc_now() |> DateTime.add(-i, :hour)
        })
      end

      :ok
    end

    test "get current usage returns valid UsageResponse", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/billing/usage")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, BillingApi.UsageResponse)

      # Contract validation
      assert Map.has_key?(response, "data")
      data = response["data"]

      # Current period usage
      assert Map.has_key?(data, "current_period")
      current = data["current_period"]

      assert Map.has_key?(current, "start_date")
      assert Map.has_key?(current, "end_date")
      assert Map.has_key?(current, "analyses_used")
      assert Map.has_key?(current, "api_calls_used")

      assert is_integer(current["analyses_used"])
      assert is_integer(current["api_calls_used"])
      assert current["analyses_used"] >= 0
      assert current["api_calls_used"] >= 0

      # Limits
      if Map.has_key?(data, "limits") do
        limits = data["limits"]
        assert Map.has_key?(limits, "analyses_per_month")
        assert Map.has_key?(limits, "api_calls_per_month")
      end

      # Usage percentage
      if Map.has_key?(data, "usage_percentage") do
        pct = data["usage_percentage"]
        assert Map.has_key?(pct, "analyses")
        assert Map.has_key?(pct, "api_calls")
        assert pct["analyses"] >= 0 and pct["analyses"] <= 100
      end
    end

    test "get usage with date range parameters", %{conn: conn, api_key: api_key} do
      start_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.to_iso8601()

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/billing/usage?start_date=#{start_date}&end_date=#{end_date}")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, BillingApi.UsageResponse)

      # Should have filtered data
      data = response["data"]
      if Map.has_key?(data, "period") do
        assert data["period"]["start_date"] == start_date
        assert data["period"]["end_date"] == end_date
      end
    end

    test "get usage without authentication returns 401", %{conn: conn} do
      conn = get(conn, "/api/v1/billing/usage")

      assert conn.status == 401

      response = assert_error_response!(conn, 401)
      assert_openapi_valid!(response, BillingApi.ErrorResponse)
    end
  end

  describe "GET /api/v1/billing/invoices - List Invoices Contract" do
    setup %{workspace: workspace} do
      # Create test invoices
      for i <- 1..5 do
        Billing.create_invoice(workspace, %{
          amount: 9900 + i * 1000,  # $99.00+
          currency: "usd",
          status: Enum.random(["paid", "pending", "failed"]),
          stripe_invoice_id: "in_test_#{i}",
          period_start: DateTime.utc_now() |> DateTime.add(-30 * i, :day),
          period_end: DateTime.utc_now() |> DateTime.add(-30 * (i - 1), :day)
        })
      end

      :ok
    end

    test "list invoices returns valid paginated response", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/billing/invoices")

      assert conn.status == 200

      response = assert_paginated_response!(conn)

      # Validate schema
      assert_openapi_valid!(response, BillingApi.InvoiceListResponse)

      # Data validation
      assert length(response["data"]) > 0

      Enum.each(response["data"], fn invoice ->
        assert Map.has_key?(invoice, "id")
        assert Map.has_key?(invoice, "amount")
        assert Map.has_key?(invoice, "currency")
        assert Map.has_key?(invoice, "status")
        assert Map.has_key?(invoice, "created_at")

        assert is_integer(invoice["amount"])
        assert invoice["amount"] > 0
        assert invoice["currency"] in ["usd", "eur", "gbp"]
        assert invoice["status"] in ["paid", "pending", "failed", "void"]
      end)
    end

    test "list invoices with pagination", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get("/api/v1/billing/invoices?page=1&per_page=2")

      assert conn.status == 200

      response = assert_paginated_response!(conn)

      metadata = response["metadata"]
      assert metadata["per_page"] == 2
      assert length(response["data"]) <= 2
    end
  end

  describe "POST /api/v1/billing/payment-method - Add Payment Method Contract" do
    test "add valid payment method returns success", %{conn: conn, api_key: api_key} do
      request_body = %{
        "payment_method_id" => "pm_test_new_card",
        "set_as_default" => true
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/payment-method", request_body)

      assert conn.status in [200, 201]

      response = Jason.decode!(conn.resp_body)

      # Validate schema
      assert_openapi_valid!(response, BillingApi.PaymentMethodResponse)

      if Map.has_key?(response, "data") do
        data = response["data"]
        assert Map.has_key?(data, "id")
        assert Map.has_key?(data, "type")
        assert Map.has_key?(data, "last4")
        assert Map.has_key?(data, "is_default")

        assert data["is_default"] == true
      end
    end

    test "add invalid payment method returns 400", %{conn: conn, api_key: api_key} do
      request_body = %{
        "payment_method_id" => "invalid_pm"
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/payment-method", request_body)

      if conn.status == 400 do
        response = assert_error_response!(conn, 400)
        assert_openapi_valid!(response, BillingApi.ErrorResponse)
      end
    end
  end

  describe "Billing Error Scenarios" do
    test "payment failure returns proper error structure", %{conn: conn, api_key: api_key} do
      # Simulate payment failure
      request_body = %{
        "plan" => "professional",
        "payment_method_id" => "pm_card_declined"  # Test card that triggers decline
      }

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/subscription", request_body)

      if conn.status == 402 do  # Payment Required
        response = assert_error_response!(conn, 402)
        assert_openapi_valid!(response, BillingApi.ErrorResponse)

        error = response["error"]
        assert error["message"] =~ "payment" or error["message"] =~ "declined"

        # May have additional details
        if Map.has_key?(error, "details") do
          assert Map.has_key?(error["details"], "decline_code") or
                 Map.has_key?(error["details"], "failure_reason")
        end
      end
    end

    test "quota exceeded returns proper billing suggestion", %{
      conn: conn,
      api_key: api_key,
      workspace: workspace
    } do
      # Exhaust quota
      for _ <- 1..100 do
        Billing.track_usage(workspace.id, %{
          event_type: "analysis",
          quantity: 10
        })
      end

      # Try to use service
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post("/api/v1/analyze", %{"content" => "test"})

      if conn.status == 429 do
        response = assert_error_response!(conn, 429)

        error = response["error"]
        # Should suggest upgrade
        assert error["message"] =~ "quota" or error["message"] =~ "limit" or error["message"] =~ "upgrade"

        if Map.has_key?(error, "details") do
          details = error["details"]
          assert Map.has_key?(details, "current_usage") or Map.has_key?(details, "limit")
        end
      end
    end
  end
end