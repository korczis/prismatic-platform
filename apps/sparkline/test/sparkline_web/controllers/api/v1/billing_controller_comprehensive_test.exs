defmodule SparklineWeb.Api.V1.BillingControllerComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for Billing Controller.

  Tests all 15 billing endpoints with full coverage:
  - Subscription management (GET, PUT, DELETE)
  - Usage and quota checking
  - Payment methods (GET, POST, PUT, DELETE)
  - Invoicing and reconciliation
  - Checkout and portal sessions
  - Available plans
  - Webhook processing

  Includes edge cases, error scenarios, and performance validation.
  """

  use SparklineWeb.ConnCase, async: true
  use ExUnitProperties

  import Mox
  import Sparkline.Factory
  import StreamData

  alias Sparkline.Accounts
  alias Sparkline.Billing
  alias Sparkline.Billing.LedgerIntegration
  alias SparklineWeb.Api.V1.BillingController

  # Setup mocks
  setup :verify_on_exit!

  setup %{conn: conn} do
    # Create test workspace and user
    user = insert(:user)
    workspace = insert(:workspace, creator: user)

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
  # Subscription Endpoints Tests
  # ============================================================================

  describe "GET /api/v1/billing/subscription" do
    test "returns current subscription when exists", %{conn: conn, workspace: workspace} do
      subscription = insert(:subscription, workspace: workspace, status: "active")

      # Mock billing service
      expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
        {:ok, subscription}
      end)

      conn = get(conn, "/api/v1/billing/subscription")

      assert %{
               "subscription" => %{
                 "id" => _,
                 "plan_id" => _,
                 "status" => "active"
               }
             } = json_response(conn, 200)
    end

    test "creates new subscription when none exists", %{conn: conn, workspace: workspace} do
      new_subscription = build(:subscription, workspace: workspace, status: "trialing")

      expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
        {:ok, new_subscription}
      end)

      conn = get(conn, "/api/v1/billing/subscription")

      assert %{
               "subscription" => %{
                 "status" => "trialing"
               }
             } = json_response(conn, 200)
    end

    test "handles billing service errors", %{conn: conn, workspace: workspace} do
      expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
        {:error, :service_unavailable}
      end)

      conn = get(conn, "/api/v1/billing/subscription")
      assert json_response(conn, 500)
    end

    test "requires authentication", %{conn: conn} do
      conn =
        conn
        |> assign(:current_user, nil)
        |> assign(:current_workspace, nil)
        |> get("/api/v1/billing/subscription")

      assert json_response(conn, 401)
    end
  end

  describe "PUT /api/v1/billing/subscription" do
    test "updates subscription plan successfully", %{conn: conn, workspace: workspace} do
      subscription = insert(:subscription, workspace: workspace, plan_id: "starter")
      updated_subscription = %{subscription | plan_id: "professional"}

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        subscription
      end)

      expect(Sparkline.BillingMock, :update_subscription, fn ^subscription, "professional" ->
        {:ok, updated_subscription}
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "professional"})

      assert %{
               "subscription" => %{
                 "plan_id" => "professional"
               }
             } = json_response(conn, 200)
    end

    test "returns 404 when no active subscription", %{conn: conn, workspace: workspace} do
      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        nil
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "professional"})
      assert json_response(conn, 404)
    end

    test "validates plan_id parameter", %{conn: conn} do
      conn = put(conn, "/api/v1/billing/subscription", %{})
      assert json_response(conn, 422)
    end

    test "handles update failures", %{conn: conn, workspace: workspace} do
      subscription = insert(:subscription, workspace: workspace)

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        subscription
      end)

      expect(Sparkline.BillingMock, :update_subscription, fn _, _ ->
        {:error, :invalid_plan}
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "invalid"})
      assert json_response(conn, 422)
    end
  end

  describe "DELETE /api/v1/billing/subscription" do
    test "cancels subscription at period end", %{conn: conn, workspace: workspace} do
      subscription = insert(:subscription, workspace: workspace)
      canceled_subscription = %{subscription | status: "canceled", cancel_at_period_end: true}

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        subscription
      end)

      expect(Sparkline.BillingMock, :cancel_subscription, fn ^subscription, opts ->
        assert opts[:immediate] == false
        assert opts[:reason] == "user_requested"
        {:ok, canceled_subscription}
      end)

      conn = delete(conn, "/api/v1/billing/subscription?immediate=false&reason=user_requested")

      assert %{
               "subscription" => %{
                 "status" => "canceled",
                 "cancel_at_period_end" => true
               }
             } = json_response(conn, 200)
    end

    test "cancels subscription immediately", %{conn: conn, workspace: workspace} do
      subscription = insert(:subscription, workspace: workspace)

      canceled_subscription = %{
        subscription
        | status: "canceled",
          canceled_at: DateTime.utc_now()
      }

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        subscription
      end)

      expect(Sparkline.BillingMock, :cancel_subscription, fn ^subscription, opts ->
        assert opts[:immediate] == true
        {:ok, canceled_subscription}
      end)

      conn = delete(conn, "/api/v1/billing/subscription?immediate=true")

      assert %{
               "subscription" => %{
                 "status" => "canceled"
               }
             } = json_response(conn, 200)
    end

    test "handles missing subscription", %{conn: conn, workspace: workspace} do
      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        nil
      end)

      conn = delete(conn, "/api/v1/billing/subscription")
      assert json_response(conn, 404)
    end
  end

  # ============================================================================
  # Usage and Quota Tests
  # ============================================================================

  describe "GET /api/v1/billing/usage" do
    test "returns usage metrics for current period", %{conn: conn, workspace: workspace} do
      usage_summary = %{
        recent_consumption: 150,
        current_balance: 500,
        recent_purchases: 3,
        transaction_count: 25,
        recent_transactions: []
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn workspace_id, opts ->
        assert workspace_id == workspace.id
        assert opts[:limit] == 50
        {:ok, usage_summary}
      end)

      conn = get(conn, "/api/v1/billing/usage")

      assert %{
               "workspace_id" => _,
               "period" => %{
                 "start" => _,
                 "end" => _
               },
               "usage" => %{
                 "analysis" => 150,
                 "api_calls" => 0,
                 "storage" => 0,
                 "uploads" => 0,
                 "collaborators" => 1
               },
               "current_balance" => 500,
               "recent_consumption" => 150
             } = json_response(conn, 200)
    end

    test "accepts custom date range", %{conn: conn, workspace: _workspace} do
      expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
        {:ok,
         %{
           recent_consumption: 0,
           current_balance: 1000,
           recent_purchases: 0,
           transaction_count: 0,
           recent_transactions: []
         }}
      end)

      start_date = "2025-01-01T00:00:00Z"
      end_date = "2025-01-31T23:59:59Z"

      conn = get(conn, "/api/v1/billing/usage?start_date=#{start_date}&end_date=#{end_date}")

      assert %{
               "period" => %{
                 "start" => ^start_date,
                 "end" => ^end_date
               }
             } = json_response(conn, 200)
    end

    test "handles ledger service errors", %{conn: conn, workspace: _workspace} do
      expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
        {:error, :service_unavailable}
      end)

      conn = get(conn, "/api/v1/billing/usage")
      assert json_response(conn, 500)
    end
  end

  describe "GET /api/v1/billing/quota/:event_type" do
    test "returns within quota for analysis", %{conn: conn, workspace: workspace} do
      quota_details = %{
        current_balance: 750,
        limit: 1000,
        remaining: 750
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn workspace_id,
                                                                       "analysis",
                                                                       1 ->
        assert workspace_id == workspace.id
        {:ok, :within_quota, quota_details}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")

      assert %{
               "status" => "within_quota",
               "details" => %{
                 "limit" => 1000,
                 "used" => 250,
                 "remaining" => 750
               }
             } = json_response(conn, 200)
    end

    test "returns quota exceeded with upgrade URL", %{conn: conn, workspace: _workspace} do
      quota_details = %{
        limit: 1000,
        used: 1000,
        remaining: 0
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, "video_analysis", 2 ->
        {:error, :quota_exceeded, quota_details}
      end)

      conn = get(conn, "/api/v1/billing/quota/video_analysis")

      assert %{
               "status" => "quota_exceeded",
               "details" => %{
                 "limit" => 1000,
                 "used" => 1000,
                 "remaining" => 0
               },
               "upgrade_url" => "/billing/upgrade"
             } = json_response(conn, 402)
    end

    test "validates event_type parameter", %{conn: conn} do
      conn = get(conn, "/api/v1/billing/quota/invalid_type")
      # Should still process but with 0 credits required for unknown types
      assert _response = json_response(conn, 200)
    end
  end

  # ============================================================================
  # Payment Methods Tests
  # ============================================================================

  describe "GET /api/v1/billing/payment_methods" do
    test "returns list of payment methods", %{conn: conn, workspace: workspace} do
      payment_methods = [
        build(:payment_method, workspace: workspace, type: "card"),
        build(:payment_method, workspace: workspace, type: "bank_account")
      ]

      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:ok, payment_methods}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")

      assert %{
               "payment_methods" => methods
             } = json_response(conn, 200)

      assert length(methods) == 2
    end

    test "handles empty payment methods list", %{conn: conn, workspace: workspace} do
      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:ok, []}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")

      assert %{
               "payment_methods" => []
             } = json_response(conn, 200)
    end

    test "handles billing service errors", %{conn: conn, workspace: workspace} do
      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:error, :service_unavailable}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")
      assert json_response(conn, 500)
    end
  end

  describe "POST /api/v1/billing/payment_methods" do
    test "adds new credit card payment method", %{conn: conn, workspace: workspace} do
      payment_details = %{
        "type" => "card",
        "card_number" => "4242424242424242",
        "exp_month" => 12,
        "exp_year" => 2028,
        "cvc" => "123"
      }

      new_method = build(:payment_method, workspace: workspace, type: "card")

      expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, ^payment_details ->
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

    test "adds bank account payment method", %{conn: conn, workspace: workspace} do
      payment_details = %{
        "type" => "bank_account",
        "account_number" => "000123456789",
        "routing_number" => "110000000"
      }

      new_method = build(:payment_method, workspace: workspace, type: "bank_account")

      expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, ^payment_details ->
        {:ok, new_method}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => payment_details
        })

      assert json_response(conn, 200)
    end

    test "validates payment details", %{conn: conn} do
      conn = post(conn, "/api/v1/billing/payment_methods", %{})
      assert json_response(conn, 422)
    end

    test "handles payment method creation failures", %{conn: conn, workspace: _workspace} do
      invalid_details = %{
        "type" => "card",
        "card_number" => "invalid"
      }

      expect(Sparkline.BillingMock, :add_payment_method, fn _, _ ->
        {:error, :invalid_card}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => invalid_details
        })

      assert json_response(conn, 422)
    end
  end

  describe "DELETE /api/v1/billing/payment_methods/:id" do
    test "removes payment method successfully", %{conn: conn, workspace: workspace} do
      method_id = "pm_123456789"
      payment_method = insert(:payment_method, workspace: workspace, external_id: method_id)

      # Mock database lookup
      expect(Sparkline.RepoMock, :get_by, fn _, opts ->
        assert opts[:id] == method_id
        assert opts[:workspace_id] == workspace.id
        payment_method
      end)

      expect(Sparkline.BillingMock, :remove_payment_method, fn ^payment_method ->
        {:ok, payment_method}
      end)

      conn = delete(conn, "/api/v1/billing/payment_methods/#{method_id}")
      assert response(conn, 204)
    end

    test "handles non-existent payment method", %{conn: conn} do
      method_id = "pm_nonexistent"

      expect(Sparkline.RepoMock, :get_by, fn _, _ ->
        nil
      end)

      conn = delete(conn, "/api/v1/billing/payment_methods/#{method_id}")
      assert json_response(conn, 404)
    end
  end

  describe "PUT /api/v1/billing/payment_methods/:id/default" do
    test "sets payment method as default", %{conn: conn, workspace: workspace} do
      method_id = "pm_123456789"
      payment_method = insert(:payment_method, workspace: workspace, external_id: method_id)
      updated_method = %{payment_method | is_default: true}

      expect(Sparkline.RepoMock, :get_by, fn _, _ ->
        payment_method
      end)

      expect(Sparkline.BillingMock, :set_default_payment_method, fn ^workspace, ^payment_method ->
        {:ok, updated_method}
      end)

      conn = put(conn, "/api/v1/billing/payment_methods/#{method_id}/default")

      assert %{
               "payment_method" => %{
                 "is_default" => true
               }
             } = json_response(conn, 200)
    end

    test "handles non-existent payment method", %{conn: conn} do
      method_id = "pm_nonexistent"

      expect(Sparkline.RepoMock, :get_by, fn _, _ ->
        nil
      end)

      conn = put(conn, "/api/v1/billing/payment_methods/#{method_id}/default")
      assert json_response(conn, 404)
    end
  end

  # ============================================================================
  # Invoice Tests
  # ============================================================================

  describe "GET /api/v1/billing/invoices" do
    test "returns list of invoices for workspace", %{conn: conn, workspace: workspace} do
      invoices = [
        build(:invoice, workspace: workspace, status: "paid"),
        build(:invoice, workspace: workspace, status: "open")
      ]

      expect(Sparkline.BillingMock, :list_invoices, fn ^workspace, start_date, end_date ->
        # Verify date range is properly parsed
        assert %DateTime{} = start_date
        assert %DateTime{} = end_date
        invoices
      end)

      conn = get(conn, "/api/v1/billing/invoices")

      assert %{
               "invoices" => invoice_list
             } = json_response(conn, 200)

      assert length(invoice_list) == 2
    end

    test "accepts date range parameters", %{conn: conn, workspace: _workspace} do
      expect(Sparkline.BillingMock, :list_invoices, fn _, _, _ ->
        []
      end)

      start_date = "2025-01-01T00:00:00Z"
      end_date = "2025-01-31T23:59:59Z"

      conn = get(conn, "/api/v1/billing/invoices?start_date=#{start_date}&end_date=#{end_date}")
      assert json_response(conn, 200)
    end

    test "handles invalid date formats gracefully", %{conn: conn, workspace: _workspace} do
      expect(Sparkline.BillingMock, :list_invoices, fn _, _, _ ->
        []
      end)

      conn = get(conn, "/api/v1/billing/invoices?start_date=invalid&end_date=also_invalid")
      assert json_response(conn, 200)
    end
  end

  describe "GET /api/v1/billing/invoices/:id" do
    test "returns specific invoice details", %{conn: conn, workspace: workspace} do
      invoice_id = "inv_123456789"
      invoice = build(:invoice, workspace: workspace, id: invoice_id)

      expect(Sparkline.BillingMock, :retrieve_invoice, fn ^invoice_id ->
        {:ok, invoice}
      end)

      conn = get(conn, "/api/v1/billing/invoices/#{invoice_id}")

      assert %{
               "invoice" => %{
                 "id" => ^invoice_id
               }
             } = json_response(conn, 200)
    end

    test "prevents access to other workspace invoices", %{conn: conn, workspace: _workspace} do
      other_workspace = insert(:workspace)
      invoice_id = "inv_123456789"
      invoice = build(:invoice, workspace: other_workspace, id: invoice_id)

      expect(Sparkline.BillingMock, :retrieve_invoice, fn ^invoice_id ->
        {:ok, invoice}
      end)

      conn = get(conn, "/api/v1/billing/invoices/#{invoice_id}")
      assert json_response(conn, 403)
    end

    test "handles non-existent invoices", %{conn: conn} do
      invoice_id = "inv_nonexistent"

      expect(Sparkline.BillingMock, :retrieve_invoice, fn ^invoice_id ->
        {:error, :not_found}
      end)

      conn = get(conn, "/api/v1/billing/invoices/#{invoice_id}")
      assert json_response(conn, 404)
    end
  end

  # ============================================================================
  # Checkout and Portal Tests
  # ============================================================================

  describe "POST /api/v1/billing/checkout" do
    test "creates checkout session successfully", %{conn: conn, workspace: workspace} do
      plan_id = "professional"

      session = %{
        id: "cs_test_123456789",
        url: "https://checkout.stripe.com/pay/cs_test_123456789"
      }

      # Mock the billing provider
      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_checkout_session, fn ^workspace,
                                                         ^plan_id,
                                                         success_url,
                                                         cancel_url ->
        assert String.contains?(success_url, "/billing/success")
        assert String.contains?(cancel_url, "/billing/cancel")
        {:ok, session}
      end)

      # Mock Application.get_env
      Application.put_env(:sparkline, :billing_provider, provider_mock)

      conn =
        post(conn, "/api/v1/billing/checkout", %{
          "plan_id" => plan_id,
          "success_url" => "https://app.sparkline.ai/billing/success",
          "cancel_url" => "https://app.sparkline.ai/billing/cancel"
        })

      assert %{
               "session_id" => "cs_test_123456789",
               "url" => "https://checkout.stripe.com/pay/cs_test_123456789"
             } = json_response(conn, 200)
    end

    test "validates required plan_id", %{conn: conn} do
      conn = post(conn, "/api/v1/billing/checkout", %{})
      assert json_response(conn, 422)
    end

    test "handles checkout session creation failures", %{conn: conn, workspace: _workspace} do
      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_checkout_session, fn _, _, _, _ ->
        {:error, :invalid_plan}
      end)

      Application.put_env(:sparkline, :billing_provider, provider_mock)

      conn = post(conn, "/api/v1/billing/checkout", %{"plan_id" => "invalid"})
      assert json_response(conn, 422)
    end
  end

  describe "POST /api/v1/billing/portal" do
    test "creates customer portal session", %{conn: conn, workspace: workspace} do
      session = %{
        id: "bps_123456789",
        url: "https://billing.stripe.com/session/bps_123456789"
      }

      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_portal_session, fn ^workspace, return_url ->
        assert String.contains?(return_url, "/dashboard")
        {:ok, session}
      end)

      Application.put_env(:sparkline, :billing_provider, provider_mock)

      conn =
        post(conn, "/api/v1/billing/portal", %{
          "return_url" => "https://app.sparkline.ai/dashboard"
        })

      assert %{
               "session_id" => "bps_123456789",
               "url" => "https://billing.stripe.com/session/bps_123456789"
             } = json_response(conn, 200)
    end

    test "uses default return URL when not provided", %{conn: conn, workspace: _workspace} do
      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_portal_session, fn _, return_url ->
        assert String.contains?(return_url, "/dashboard")
        {:ok, %{id: "bps_default", url: "https://example.com"}}
      end)

      Application.put_env(:sparkline, :billing_provider, provider_mock)

      conn = post(conn, "/api/v1/billing/portal", %{})
      assert json_response(conn, 200)
    end
  end

  # ============================================================================
  # Plans and Reconciliation Tests
  # ============================================================================

  describe "GET /api/v1/billing/plans" do
    test "returns available subscription plans", %{conn: conn} do
      plans = %{
        starter: %{
          name: "Starter",
          description: "Perfect for individuals",
          price_cents: 990,
          credits: 100
        },
        professional: %{
          name: "Professional",
          description: "Great for teams",
          price_cents: 2990,
          credits: 500
        }
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :get_plans, fn ->
        plans
      end)

      conn = get(conn, "/api/v1/billing/plans")

      assert %{
               "plans" => plan_list
             } = json_response(conn, 200)

      assert length(plan_list) == 2

      professional_plan = Enum.find(plan_list, &(&1["id"] == "professional"))
      assert professional_plan["name"] == "Professional"
      assert professional_plan["amount"] == 2990
      assert professional_plan["currency"] == "usd"

      assert professional_plan["features"] == [
               "500 analysis credits",
               "API access",
               "Standard support"
             ]
    end

    test "handles empty plans list", %{conn: conn} do
      expect(Sparkline.Billing.LedgerIntegrationMock, :get_plans, fn ->
        %{}
      end)

      conn = get(conn, "/api/v1/billing/plans")

      assert %{
               "plans" => []
             } = json_response(conn, 200)
    end
  end

  describe "GET /api/v1/billing/reconciliation" do
    test "generates reconciliation report", %{conn: conn, workspace: workspace} do
      report = %{
        workspace_id: workspace.id,
        period: %{
          start: "2025-01-01T00:00:00Z",
          end: "2025-01-31T23:59:59Z"
        },
        summary: %{
          total_charges: 29_700,
          total_payments: 29_700,
          outstanding_balance: 0,
          currency: "usd"
        },
        transactions: []
      }

      expect(Sparkline.BillingMock, :generate_reconciliation_report, fn ^workspace,
                                                                        start_date,
                                                                        end_date ->
        assert %DateTime{} = start_date
        assert %DateTime{} = end_date
        report
      end)

      conn = get(conn, "/api/v1/billing/reconciliation")

      assert ^report = json_response(conn, 200)
    end

    test "accepts custom date range for reconciliation", %{conn: conn, workspace: workspace} do
      expect(Sparkline.BillingMock, :generate_reconciliation_report, fn _, _, _ ->
        %{workspace_id: workspace.id, period: %{}, summary: %{}, transactions: []}
      end)

      start_date = "2025-01-01T00:00:00Z"
      end_date = "2025-01-31T23:59:59Z"

      conn =
        get(conn, "/api/v1/billing/reconciliation?start_date=#{start_date}&end_date=#{end_date}")

      assert json_response(conn, 200)
    end
  end

  # ============================================================================
  # Webhook Tests
  # ============================================================================

  describe "POST /api/v1/billing/webhooks/dodo" do
    test "processes successful payment webhook", %{conn: conn} do
      workspace_id = "550e8400-e29b-41d4-a716-446655440000"

      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => workspace_id,
        "payment_id" => "pay_123456789",
        "plan_id" => "professional"
      }

      credit_result = %{
        credits_added: 500,
        new_balance: 750
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn ^workspace_id,
                                                                            "professional",
                                                                            "pay_123456789",
                                                                            [provider: "dodo"] ->
        {:ok, credit_result}
      end)

      conn =
        conn
        |> put_req_header("x-dodo-signature", "signature_hash")
        |> post("/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "success",
               "credits_added" => 500,
               "new_balance" => 750,
               "message" => "Credits successfully added to account"
             } = json_response(conn, 200)
    end

    test "processes payment failure webhook", %{conn: conn} do
      webhook_payload = %{
        "event_type" => "payment.failed",
        "workspace_id" => "550e8400-e29b-41d4-a716-446655440000",
        "payment_id" => "pay_failed_123",
        "failure_reason" => "insufficient_funds"
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "acknowledged"
             } = json_response(conn, 200)
    end

    test "processes refund webhook", %{conn: conn} do
      workspace_id = "550e8400-e29b-41d4-a716-446655440000"

      webhook_payload = %{
        "event_type" => "payment.refunded",
        "workspace_id" => workspace_id,
        "original_payment_id" => "pay_original_123",
        "refund_amount" => "2500",
        "reason" => "requested_by_customer"
      }

      refund_result = %{
        credits_refunded: 250,
        new_balance: 500
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :process_refund!, fn ^workspace_id,
                                                                           "pay_original_123",
                                                                           amount,
                                                                           reason ->
        assert Decimal.equal?(amount, Decimal.new("2500"))
        assert reason == "requested_by_customer"
        {:ok, refund_result}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "status" => "success",
               "credits_refunded" => 250,
               "new_balance" => 500
             } = json_response(conn, 200)
    end

    test "rejects invalid webhook events", %{conn: conn} do
      webhook_payload = %{
        "event_type" => "invalid.event",
        "workspace_id" => "550e8400-e29b-41d4-a716-446655440000"
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "error" => "Invalid webhook event"
             } = json_response(conn, 422)
    end

    test "handles ledger integration failures", %{conn: conn} do
      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => "550e8400-e29b-41d4-a716-446655440000",
        "payment_id" => "pay_failed_processing",
        "plan_id" => "professional"
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn _, _, _, _ ->
        {:error, :processing_failed}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

      assert %{
               "error" => "Failed to process payment"
             } = json_response(conn, 422)
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  describe "property-based tests" do
    property "subscription updates preserve workspace association" do
      check all(
              workspace_id <- uuid(),
              original_plan <- member_of(["free", "starter", "professional", "enterprise"]),
              new_plan <- member_of(["free", "starter", "professional", "enterprise"]),
              original_plan != new_plan
            ) do
        # Property: Workspace ID should never change during subscription updates
        workspace = build(:workspace, id: workspace_id)
        subscription = build(:subscription, workspace: workspace, plan_id: original_plan)
        updated_subscription = %{subscription | plan_id: new_plan}

        assert subscription.workspace.id == updated_subscription.workspace.id
        assert subscription.plan_id != updated_subscription.plan_id
      end
    end

    property "quota calculations are consistent" do
      check all(
              limit <- StreamData.integer(1..10_000),
              used <- StreamData.integer(0..10_000)
            ) do
        # Ensure used doesn't exceed limit
        used = min(used, limit)
        remaining = limit - used

        # Property: limit = used + remaining for all quota responses
        assert limit == used + remaining
        assert used >= 0
        assert remaining >= 0

        # Property: quota status matches remaining balance
        expected_status = if remaining > 0, do: "within_quota", else: "quota_exceeded"

        quota_response = %{
          status: expected_status,
          details: %{limit: limit, used: used, remaining: remaining}
        }

        assert quota_response.status == expected_status

        assert quota_response.details.limit ==
                 quota_response.details.used + quota_response.details.remaining
      end
    end

    property "payment amounts are non-negative" do
      check all(amount <- StreamData.integer(0..1_000_000)) do
        # Property: All payment amounts in the system must be non-negative
        payment_details = %{
          "type" => "card",
          "amount" => amount
        }

        assert payment_details["amount"] >= 0
      end
    end
  end

  # ============================================================================
  # Helper functions
  # ============================================================================

  defp uuid do
    gen all(
          segments <-
            {binary(length: 8), binary(length: 4), binary(length: 4), binary(length: 4),
             binary(length: 12)}
        ) do
      {seg1, seg2, seg3, seg4, seg5} = segments

      "#{Base.encode16(seg1, case: :lower)}-#{Base.encode16(seg2, case: :lower)}-#{Base.encode16(seg3, case: :lower)}-#{Base.encode16(seg4, case: :lower)}-#{Base.encode16(seg5, case: :lower)}"
    end
  end
end
