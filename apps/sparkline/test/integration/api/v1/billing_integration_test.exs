defmodule SparklineWeb.Integration.Api.V1.BillingIntegrationTest do
  @moduledoc """
  Full-Stack Integration Tests for Billing API

  Tests complete billing flows including subscription management, payment processing,
  usage tracking, and OpenAPI compliance. Uses real database with transaction isolation.
  """

  use SparklineWeb.IntegrationCase

  alias Sparkline.Billing
  alias SparklineWeb.Schemas.BillingApi

  setup %{conn: conn} do
    # Create test user with workspace
    user = create_test_user()
    workspace = create_test_workspace(user)
    api_key = create_test_api_key(workspace)

    # Generate tokens
    {:ok, access_token, _} = Auth.Guardian.generate_tokens(user, workspace)

    {:ok,
     conn: conn, user: user, workspace: workspace, api_key: api_key, access_token: access_token}
  end

  describe "GET /api/v1/billing/subscription - Subscription Management" do
    test "get subscription for new workspace returns free plan", %{
      conn: conn,
      api_key: api_key
    } do
      conn =
        conn
        |> authenticate_with_api_key(api_key)
        |> get("/api/v1/billing/subscription")

      response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

      # Verify free plan details
      assert response["data"]["plan"] == "free"
      assert response["data"]["status"] == "active"

      # Verify plan details
      plan_details = response["data"]["plan_details"]
      assert plan_details["name"] == "Free"
      assert plan_details["price"] == 0
      assert plan_details["limits"]["api_calls"] == 100
    end

    test "get subscription with active paid plan", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Create paid subscription
      subscription =
        create_test_subscription(workspace, %{
          plan: "professional",
          stripe_subscription_id: "sub_test_123"
        })

      conn =
        conn
        |> authenticate_with_api_key(api_key)
        |> get("/api/v1/billing/subscription")

      response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

      # Verify subscription details
      assert response["data"]["id"] == subscription.id
      assert response["data"]["plan"] == "professional"
      assert response["data"]["status"] == "active"
      assert response["data"]["stripe_subscription_id"] == "sub_test_123"

      # Verify dates are properly formatted
      assert response["data"]["current_period_start"]
      assert response["data"]["current_period_end"]

      # Verify plan details
      plan_details = response["data"]["plan_details"]
      assert plan_details["name"] == "Professional"
      assert plan_details["price"] > 0
      assert plan_details["limits"]["api_calls"] > 100
    end

    test "get subscription without authentication returns 401", %{conn: conn} do
      conn = get(conn, "/api/v1/billing/subscription")

      assert_error_response(conn, 401, "Authentication required")
    end
  end

  describe "PUT /api/v1/billing/subscription - Update Subscription" do
    test "upgrade from free to professional plan", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Mock payment method exists
      {:ok, _payment_method} =
        Billing.add_payment_method(workspace, %{
          stripe_payment_method_id: "pm_test_123",
          type: "card",
          last4: "4242"
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:put, "/api/v1/billing/subscription", %{
          "plan" => "professional",
          "payment_method_id" => "pm_test_123"
        })

      response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

      # Verify upgrade
      assert response["data"]["plan"] == "professional"
      assert response["data"]["status"] == "active"

      # Verify database update
      subscription = Billing.get_subscription(workspace)
      assert subscription.plan == "professional"
    end

    test "downgrade from professional to free plan", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Create existing paid subscription
      _subscription = create_test_subscription(workspace, %{plan: "professional"})

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:put, "/api/v1/billing/subscription", %{
          "plan" => "free"
        })

      response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

      # Verify downgrade scheduled
      assert response["data"]["plan"] == "professional"
      assert response["data"]["cancel_at_period_end"] == true
      assert response["message"] =~ "downgraded at the end of the billing period"
    end

    test "upgrade without payment method returns 402", %{
      conn: conn,
      access_token: access_token
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:put, "/api/v1/billing/subscription", %{
          "plan" => "professional"
        })

      response = assert_error_response(conn, 402)
      assert response["error"]["code"] == "payment_required"
      assert response["error"]["message"] =~ "Payment method required"
    end
  end

  describe "DELETE /api/v1/billing/subscription - Cancel Subscription" do
    test "cancel active subscription", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Create active subscription
      _subscription = create_test_subscription(workspace)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:delete, "/api/v1/billing/subscription", %{
          "reason" => "Too expensive",
          "feedback" => "Would use if cheaper"
        })

      response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

      # Verify cancellation scheduled
      assert response["data"]["cancel_at_period_end"] == true
      assert response["message"] =~ "scheduled for cancellation"

      # Verify feedback was recorded
      subscription = Billing.get_subscription(workspace)
      assert subscription.cancellation_reason == "Too expensive"
      assert subscription.cancellation_feedback == "Would use if cheaper"
    end

    test "immediate cancellation option", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      _subscription = create_test_subscription(workspace)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:delete, "/api/v1/billing/subscription", %{
          "immediate" => true
        })

      response = assert_schema_valid(conn, 200, BillingApi.SubscriptionResponse)

      # Verify immediate cancellation
      assert response["data"]["status"] == "canceled"
      assert response["data"]["ended_at"]
    end
  end

  describe "GET /api/v1/billing/usage - Usage Tracking" do
    test "get current billing period usage", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Create usage events
      for i <- 1..5 do
        {:ok, _} =
          Billing.track_usage(workspace, %{
            event_type: "api_call",
            endpoint: "/api/v1/analyze",
            quantity: 1,
            metadata: %{request_id: "req_#{i}"}
          })
      end

      conn =
        conn
        |> authenticate_with_api_key(api_key)
        |> get("/api/v1/billing/usage")

      response = assert_schema_valid(conn, 200, BillingApi.UsageResponse)

      # Verify usage data
      assert response["data"]["total_api_calls"] == 5
      assert response["data"]["period_start"]
      assert response["data"]["period_end"]

      # Verify breakdown
      breakdown = response["data"]["breakdown"]
      assert breakdown["api_calls"] == 5

      # Verify limits
      limits = response["data"]["limits"]
      assert limits["api_calls"]["used"] == 5
      assert limits["api_calls"]["limit"] > 0
      assert limits["api_calls"]["remaining"] == limits["api_calls"]["limit"] - 5
    end

    test "usage with date range filters", %{
      conn: conn,
      api_key: api_key
    } do
      start_date = Date.utc_today() |> Date.add(-7)
      end_date = Date.utc_today()

      conn =
        conn
        |> authenticate_with_api_key(api_key)
        |> get("/api/v1/billing/usage?start_date=#{start_date}&end_date=#{end_date}")

      response = assert_schema_valid(conn, 200, BillingApi.UsageResponse)

      # Verify date range is respected
      assert response["data"]["period_start"] == "#{start_date}T00:00:00Z"
      assert response["data"]["period_end"] == "#{end_date}T23:59:59Z"
    end
  end

  describe "GET /api/v1/billing/quota/:event_type - Quota Check" do
    test "check API call quota", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Use some quota
      for _ <- 1..10 do
        {:ok, _} =
          Billing.track_usage(workspace, %{
            event_type: "api_call",
            quantity: 1
          })
      end

      conn =
        conn
        |> authenticate_with_api_key(api_key)
        |> get("/api/v1/billing/quota/api_call")

      response = assert_schema_valid(conn, 200, BillingApi.QuotaResponse)

      # Verify quota response
      assert response["data"]["event_type"] == "api_call"
      assert response["data"]["used"] == 10
      assert response["data"]["limit"] > 0
      assert response["data"]["remaining"] == response["data"]["limit"] - 10
      assert response["data"]["percentage_used"] == 10 / response["data"]["limit"] * 100

      # Verify reset information
      assert response["data"]["resets_at"]
      assert response["data"]["period"] in ["monthly", "daily"]
    end

    test "quota exceeded returns 429", %{
      conn: conn,
      workspace: workspace,
      api_key: api_key
    } do
      # Max out free tier quota (assuming 100 for test)
      for _ <- 1..100 do
        {:ok, _} =
          Billing.track_usage(workspace, %{
            event_type: "api_call",
            quantity: 1
          })
      end

      conn =
        conn
        |> authenticate_with_api_key(api_key)
        |> get("/api/v1/billing/quota/api_call")

      response = assert_error_response(conn, 429)
      assert response["error"]["code"] == "quota_exceeded"
      assert response["error"]["details"]["upgrade_url"]
    end
  end

  describe "Payment Methods Management" do
    test "add payment method", %{
      conn: conn,
      access_token: access_token
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:post, "/api/v1/billing/payment_methods", %{
          "stripe_payment_method_id" => "pm_test_visa",
          "make_default" => true
        })

      response = assert_schema_valid(conn, 201, BillingApi.PaymentMethodData)

      # Verify payment method details
      assert response["data"]["id"]
      assert response["data"]["type"] == "card"
      assert response["data"]["last4"] == "4242"
      assert response["data"]["is_default"] == true
      assert response["data"]["brand"] == "visa"
    end

    test "list payment methods", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Add multiple payment methods
      {:ok, _pm1} =
        Billing.add_payment_method(workspace, %{
          stripe_payment_method_id: "pm_test_1",
          type: "card",
          last4: "4242",
          brand: "visa"
        })

      {:ok, _pm2} =
        Billing.add_payment_method(workspace, %{
          stripe_payment_method_id: "pm_test_2",
          type: "card",
          last4: "1234",
          brand: "mastercard"
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get("/api/v1/billing/payment_methods")

      response = assert_schema_valid(conn, 200, BillingApi.PaymentMethodsResponse)

      # Verify list
      assert length(response["data"]) == 2
      assert Enum.any?(response["data"], &(&1["last4"] == "4242"))
      assert Enum.any?(response["data"], &(&1["last4"] == "1234"))
    end

    test "delete payment method", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Add payment method
      {:ok, pm} =
        Billing.add_payment_method(workspace, %{
          stripe_payment_method_id: "pm_test_delete",
          type: "card",
          last4: "9999"
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> delete("/api/v1/billing/payment_methods/#{pm.id}")

      assert conn.status == 204

      # Verify deleted
      assert_raise Ecto.NoResultsError, fn ->
        Repo.get!(Billing.PaymentMethod, pm.id)
      end
    end
  end

  describe "Billing Portal and Checkout" do
    test "create checkout session for upgrade", %{
      conn: conn,
      access_token: access_token
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:post, "/api/v1/billing/checkout", %{
          "plan" => "professional",
          "success_url" => "https://app.example.com/billing/success",
          "cancel_url" => "https://app.example.com/billing/cancel"
        })

      response = assert_schema_valid(conn, 200, BillingApi.CheckoutSessionResponse)

      # Verify checkout session
      assert response["data"]["checkout_url"]
      assert String.starts_with?(response["data"]["checkout_url"], "https://checkout.stripe.com/")
      assert response["data"]["session_id"]
      assert response["data"]["expires_at"]
    end

    test "create billing portal session", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Need active subscription for portal
      _subscription = create_test_subscription(workspace)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:post, "/api/v1/billing/portal", %{
          "return_url" => "https://app.example.com/billing"
        })

      response = assert_schema_valid(conn, 200, BillingApi.PortalSessionResponse)

      # Verify portal session
      assert response["data"]["portal_url"]
      assert String.starts_with?(response["data"]["portal_url"], "https://billing.stripe.com/")
      assert response["data"]["session_id"]
    end
  end

  describe "Invoices and Billing History" do
    test "list invoices for workspace", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Create test invoices
      for i <- 1..3 do
        {:ok, _} =
          Billing.create_invoice(workspace, %{
            stripe_invoice_id: "in_test_#{i}",
            amount: 2999,
            status: "paid",
            period_start: DateTime.utc_now() |> DateTime.add(-30 * i, :day),
            period_end: DateTime.utc_now() |> DateTime.add(-30 * (i - 1), :day)
          })
      end

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get("/api/v1/billing/invoices")

      response = assert_paginated_response(conn, 200)

      # Verify invoice data
      assert length(response["data"]) == 3

      invoice = hd(response["data"])
      assert invoice["id"]
      assert invoice["amount"] == 2999
      assert invoice["status"] == "paid"
      assert invoice["period_start"]
      assert invoice["period_end"]
      assert invoice["download_url"]
    end

    test "get specific invoice", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      {:ok, invoice} =
        Billing.create_invoice(workspace, %{
          stripe_invoice_id: "in_specific",
          amount: 4999,
          status: "paid"
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get("/api/v1/billing/invoices/#{invoice.id}")

      response = assert_schema_valid(conn, 200, BillingApi.InvoiceData)

      assert response["data"]["id"] == invoice.id
      assert response["data"]["amount"] == 4999
      assert response["data"]["line_items"]
    end
  end

  describe "Webhook Processing" do
    test "process Dodo webhook for successful payment", %{conn: conn} do
      webhook_payload = %{
        "type" => "payment.succeeded",
        "data" => %{
          "workspace_id" => Ecto.UUID.generate(),
          "amount" => 2999,
          "subscription_id" => "sub_webhook_test"
        }
      }

      # Add webhook signature header (mock)
      conn =
        conn
        |> put_req_header("x-webhook-signature", "valid_signature")
        |> json_request(:post, "/api/v1/billing/webhooks/dodo", webhook_payload)

      response = assert_schema_valid(conn, 200, BillingApi.WebhookResponse)
      assert response["received"] == true
    end

    test "webhook with invalid signature returns 401", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-webhook-signature", "invalid_signature")
        |> json_request(:post, "/api/v1/billing/webhooks/dodo", %{})

      assert_error_response(conn, 401, "Invalid signature")
    end
  end

  describe "Billing Plans" do
    test "list available billing plans", %{conn: conn} do
      # Public endpoint, no auth required
      conn = get(conn, "/api/v1/billing/plans")

      response = assert_schema_valid(conn, 200, BillingApi.PlansResponse)

      # Verify plans structure
      # free, professional, enterprise
      assert length(response["data"]) >= 3

      free_plan = Enum.find(response["data"], &(&1["id"] == "free"))
      assert free_plan["name"] == "Free"
      assert free_plan["price"] == 0
      assert free_plan["features"]
      assert free_plan["limits"]["api_calls"] == 100

      pro_plan = Enum.find(response["data"], &(&1["id"] == "professional"))
      assert pro_plan["price"] > 0
      assert pro_plan["limits"]["api_calls"] > free_plan["limits"]["api_calls"]
    end
  end

  describe "Reconciliation and Reporting" do
    test "generate reconciliation report", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      # Create billing data for reconciliation
      _subscription = create_test_subscription(workspace)

      for _ <- 1..50 do
        {:ok, _} = Billing.track_usage(workspace, %{event_type: "api_call", quantity: 1})
      end

      {:ok, _} =
        Billing.create_invoice(workspace, %{
          amount: 2999,
          status: "paid"
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get("/api/v1/billing/reconciliation?start_date=#{Date.utc_today() |> Date.add(-30)}")

      response = assert_schema_valid(conn, 200, BillingApi.ReconciliationReportResponse)

      # Verify report structure
      assert response["data"]["period_start"]
      assert response["data"]["period_end"]
      assert response["data"]["total_revenue"] >= 0
      assert response["data"]["total_usage"]["api_calls"] == 50

      assert response["data"]["subscription_summary"]
      assert response["data"]["invoice_summary"]
      assert response["data"]["usage_summary"]
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handle Stripe API errors gracefully", %{
      conn: conn,
      access_token: access_token
    } do
      # Simulate Stripe error by using known test card that triggers error
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> json_request(:post, "/api/v1/billing/payment_methods", %{
          "stripe_payment_method_id" => "pm_card_chargeDeclined"
        })

      response = assert_error_response(conn, 402)
      assert response["error"]["code"] == "payment_failed"
      assert response["error"]["details"]["stripe_error"]
    end

    test "handle concurrent subscription updates", %{
      conn: conn,
      workspace: workspace,
      access_token: access_token
    } do
      subscription = create_test_subscription(workspace)

      # Simulate concurrent updates
      task1 =
        Task.async(fn ->
          build_conn()
          |> put_req_header("authorization", "Bearer #{access_token}")
          |> json_request(:put, "/api/v1/billing/subscription", %{"plan" => "professional"})
        end)

      task2 =
        Task.async(fn ->
          build_conn()
          |> put_req_header("authorization", "Bearer #{access_token}")
          |> json_request(:delete, "/api/v1/billing/subscription", %{})
        end)

      [result1, result2] = Task.await_many([task1, task2])

      # One should succeed, one should get conflict
      statuses = [result1.status, result2.status]
      assert 200 in statuses or 202 in statuses
      assert 409 in statuses or 423 in statuses
    end
  end
end
