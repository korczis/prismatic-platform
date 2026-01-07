defmodule SparklineWeb.Api.V1.BillingControllerUnitTest do
  @moduledoc """
  Unit tests for Billing Controller without database dependencies.

  Tests controller logic, mocking, and response handling.
  """

  use SparklineWeb.ConnCase, async: true

  import Mox

  # Mock modules
  @billing_mock Sparkline.BillingMock
  @ledger_mock Sparkline.Billing.LedgerIntegrationMock
  @provider_mock Sparkline.Billing.Providers.DodoMock

  # Setup mocks
  setup :verify_on_exit!

  setup %{conn: conn} do
    # Create mock user and workspace data (no database)
    user = %{id: "user_123", email: "test@example.com"}
    workspace = %{id: "workspace_456", name: "Test Workspace", creator: user}

    # Create authenticated connection
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> assign(:current_user, user)
      |> assign(:current_workspace, workspace)

    %{conn: conn, user: user, workspace: workspace}
  end

  # ============================================================================
  # Subscription Tests
  # ============================================================================

  describe "GET /api/v1/billing/subscription" do
    test "returns current subscription", %{conn: conn, workspace: workspace} do
      subscription = %{
        id: "sub_123",
        plan_id: "professional",
        status: "active",
        workspace: workspace
      }

      expect(@billing_mock, :get_or_create_subscription, fn ^workspace ->
        {:ok, subscription}
      end)

      conn = get(conn, "/api/v1/billing/subscription")

      assert %{
               "subscription" => %{
                 "id" => "sub_123",
                 "plan_id" => "professional",
                 "status" => "active"
               }
             } = json_response(conn, 200)
    end

    test "handles service errors", %{conn: conn, workspace: workspace} do
      expect(@billing_mock, :get_or_create_subscription, fn ^workspace ->
        {:error, :service_unavailable}
      end)

      conn = get(conn, "/api/v1/billing/subscription")
      assert response = json_response(conn, 500)
    end
  end

  describe "PUT /api/v1/billing/subscription" do
    test "updates subscription plan", %{conn: conn, workspace: workspace} do
      original = %{id: "sub_123", plan_id: "starter", workspace: workspace}
      updated = %{original | plan_id: "professional"}

      expect(@billing_mock, :get_active_subscription, fn ^workspace ->
        original
      end)

      expect(@billing_mock, :update_subscription, fn ^original, "professional" ->
        {:ok, updated}
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "professional"})

      assert %{
               "subscription" => %{
                 "plan_id" => "professional"
               }
             } = json_response(conn, 200)
    end

    test "returns 404 for missing subscription", %{conn: conn, workspace: workspace} do
      expect(@billing_mock, :get_active_subscription, fn ^workspace ->
        nil
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "professional"})
      assert json_response(conn, 404)
    end
  end

  describe "DELETE /api/v1/billing/subscription" do
    test "cancels subscription", %{conn: conn, workspace: workspace} do
      subscription = %{id: "sub_123", status: "active", workspace: workspace}
      canceled = %{subscription | status: "canceled"}

      expect(@billing_mock, :get_active_subscription, fn ^workspace ->
        subscription
      end)

      expect(@billing_mock, :cancel_subscription, fn ^subscription, opts ->
        assert opts[:immediate] == false
        {:ok, canceled}
      end)

      conn = delete(conn, "/api/v1/billing/subscription?immediate=false")

      assert %{
               "subscription" => %{
                 "status" => "canceled"
               }
             } = json_response(conn, 200)
    end
  end

  # ============================================================================
  # Usage Tests
  # ============================================================================

  describe "GET /api/v1/billing/usage" do
    test "returns usage data", %{conn: conn, workspace: workspace} do
      usage_summary = %{
        recent_consumption: 150,
        current_balance: 500,
        recent_purchases: 3,
        transaction_count: 25,
        recent_transactions: []
      }

      expect(@ledger_mock, :get_usage_summary, fn workspace_id, opts ->
        assert workspace_id == workspace.id
        assert opts[:limit] == 50
        {:ok, usage_summary}
      end)

      conn = get(conn, "/api/v1/billing/usage")

      assert %{
               "usage" => %{
                 "analysis" => 150
               },
               "current_balance" => 500
             } = json_response(conn, 200)
    end
  end

  describe "GET /api/v1/billing/quota/:event_type" do
    test "returns within quota", %{conn: conn, workspace: workspace} do
      quota_details = %{
        current_balance: 750,
        limit: 1000,
        remaining: 750
      }

      expect(@ledger_mock, :check_quota, fn workspace_id, "analysis", 1 ->
        assert workspace_id == workspace.id
        {:ok, :within_quota, quota_details}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")

      assert %{
               "status" => "within_quota",
               "details" => %{
                 "remaining" => 750
               }
             } = json_response(conn, 200)
    end

    test "returns quota exceeded", %{conn: conn, workspace: workspace} do
      quota_details = %{
        limit: 1000,
        used: 1000,
        remaining: 0
      }

      expect(@ledger_mock, :check_quota, fn _, "analysis", 1 ->
        {:error, :quota_exceeded, quota_details}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")

      assert %{
               "status" => "quota_exceeded",
               "upgrade_url" => "/billing/upgrade"
             } = json_response(conn, 402)
    end
  end

  # ============================================================================
  # Payment Methods Tests
  # ============================================================================

  describe "GET /api/v1/billing/payment_methods" do
    test "returns payment methods", %{conn: conn, workspace: workspace} do
      methods = [
        %{id: "pm_1", type: "card", workspace: workspace},
        %{id: "pm_2", type: "bank_account", workspace: workspace}
      ]

      expect(@billing_mock, :list_payment_methods, fn ^workspace ->
        {:ok, methods}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")

      assert %{
               "payment_methods" => payment_methods
             } = json_response(conn, 200)

      assert length(payment_methods) == 2
    end
  end

  describe "POST /api/v1/billing/payment_methods" do
    test "adds payment method", %{conn: conn, workspace: workspace} do
      payment_details = %{
        "type" => "card",
        "card_number" => "4242424242424242",
        "exp_month" => 12,
        "exp_year" => 2028,
        "cvc" => "123"
      }

      new_method = %{id: "pm_new", type: "card", workspace: workspace}

      expect(@billing_mock, :add_payment_method, fn ^workspace, ^payment_details ->
        {:ok, new_method}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => payment_details
        })

      assert %{
               "payment_method" => %{
                 "type" => "card"
               }
             } = json_response(conn, 200)
    end
  end

  # ============================================================================
  # Plans Tests
  # ============================================================================

  describe "GET /api/v1/billing/plans" do
    test "returns available plans", %{conn: conn} do
      plans = %{
        starter: %{name: "Starter", price_cents: 990, credits: 100},
        professional: %{name: "Professional", price_cents: 2990, credits: 500}
      }

      expect(@ledger_mock, :get_plans, fn -> plans end)

      conn = get(conn, "/api/v1/billing/plans")

      assert %{
               "plans" => plan_list
             } = json_response(conn, 200)

      assert length(plan_list) == 2

      professional = Enum.find(plan_list, &(&1["id"] == "professional"))
      assert professional["name"] == "Professional"
      assert professional["amount"] == 2990
    end

    test "handles plans with string keys without crashing (regression test)", %{conn: conn} do
      # This is the actual format returned by LedgerIntegration.get_plans()
      plans = %{
        "starter_6" => %{
          name: "Starter Plan",
          price_cents: 1000,
          credits: 6,
          description: "Perfect for getting started with content analysis"
        },
        "pro_25" => %{
          name: "Professional Plan",
          price_cents: 3000,
          credits: 25,
          description: "Ideal for regular content creators and marketers"
        }
      }

      expect(@ledger_mock, :get_plans, fn -> plans end)

      conn = get(conn, "/api/v1/billing/plans")

      assert %{
               "plans" => plan_list
             } = json_response(conn, 200)

      assert length(plan_list) == 2

      # Verify that plan IDs are correctly stringified
      starter = Enum.find(plan_list, &(&1["id"] == "starter_6"))
      assert starter["name"] == "Starter Plan"
      assert starter["amount"] == 1000
      assert starter["currency"] == "usd"
      assert starter["limits"]["analysis"] == 6

      pro = Enum.find(plan_list, &(&1["id"] == "pro_25"))
      assert pro["name"] == "Professional Plan"
      assert pro["amount"] == 3000
      assert pro["limits"]["analysis"] == 25
    end
  end

  # ============================================================================
  # Checkout Tests
  # ============================================================================

  describe "POST /api/v1/billing/checkout" do
    test "creates checkout session", %{conn: conn, workspace: workspace} do
      session = %{
        id: "cs_test_123",
        url: "https://checkout.stripe.com/pay/cs_test_123"
      }

      expect(@provider_mock, :create_checkout_session, fn ^workspace,
                                                          "professional",
                                                          success_url,
                                                          cancel_url ->
        assert String.contains?(success_url, "/billing/success")
        assert String.contains?(cancel_url, "/billing/cancel")
        {:ok, session}
      end)

      # Mock Application.get_env
      Application.put_env(:sparkline, :billing_provider, @provider_mock)

      conn =
        post(conn, "/api/v1/billing/checkout", %{
          "plan_id" => "professional",
          "success_url" => "https://app.test/success",
          "cancel_url" => "https://app.test/cancel"
        })

      assert %{
               "session_id" => "cs_test_123",
               "url" => "https://checkout.stripe.com/pay/cs_test_123"
             } = json_response(conn, 200)
    end
  end

  # ============================================================================
  # Webhook Tests
  # ============================================================================

  describe "POST /api/v1/billing/webhooks/dodo" do
    test "processes payment success webhook", %{conn: conn, workspace: workspace} do
      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_123",
        "plan_id" => "professional"
      }

      credit_result = %{
        credits_added: 500,
        new_balance: 750
      }

      expect(@ledger_mock, :credit_purchase!, fn workspace_id, plan_id, payment_id, opts ->
        assert workspace_id == workspace.id
        assert plan_id == "professional"
        assert payment_id == "pay_123"
        assert opts[:provider] == "dodo"
        {:ok, credit_result}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "success",
               "credits_added" => 500,
               "new_balance" => 750
             } = json_response(conn, 200)
    end

    test "processes payment failure webhook", %{conn: conn, workspace: workspace} do
      webhook_payload = %{
        "event_type" => "payment.failed",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_failed",
        "failure_reason" => "insufficient_funds"
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "acknowledged"
             } = json_response(conn, 200)
    end

    test "handles invalid webhook events", %{conn: conn, workspace: workspace} do
      webhook_payload = %{
        "event_type" => "invalid.event",
        "workspace_id" => workspace.id
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "error" => "Invalid webhook event"
             } = json_response(conn, 422)
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles missing authentication", %{conn: conn} do
      conn =
        conn
        |> assign(:current_user, nil)
        |> assign(:current_workspace, nil)
        |> get("/api/v1/billing/subscription")

      assert json_response(conn, 401)
    end

    test "validates required parameters", %{conn: conn} do
      conn = put(conn, "/api/v1/billing/subscription", %{})
      assert json_response(conn, 422)
    end

    test "handles service unavailable", %{conn: conn, workspace: workspace} do
      expect(@billing_mock, :get_or_create_subscription, fn ^workspace ->
        {:error, :service_unavailable}
      end)

      conn = get(conn, "/api/v1/billing/subscription")
      assert json_response(conn, 500)
    end
  end
end
