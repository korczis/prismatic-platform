defmodule SparklineWeb.Api.V1.BillingIntegrationWorkflowsTest do
  @moduledoc """
  Integration tests for complete billing workflows.

  Tests end-to-end business flows:
  - Complete subscription lifecycle
  - Payment method management workflows
  - Usage-based billing cycles
  - Quota enforcement workflows
  - Invoice and reconciliation flows
  - Webhook integration scenarios

  These tests verify that multiple API endpoints work together correctly
  to deliver complete business functionality.
  """

  use SparklineWeb.ConnCase, async: false
  use ExUnitProperties

  import Mox
  import Sparkline.Factory

  alias Sparkline.Billing
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Accounts

  # Setup for integration tests
  setup :verify_on_exit!

  setup %{conn: conn} do
    # Create test user and workspace
    user = insert(:user, email: "integration@test.com")
    workspace = insert(:workspace, creator: user, name: "Integration Test Workspace")

    # Create authenticated connection
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> assign(:current_user, user)
      |> assign(:current_workspace, workspace)

    # Reset billing state for each test
    reset_billing_state(workspace)

    %{conn: conn, user: user, workspace: workspace}
  end

  # ============================================================================
  # Complete Subscription Lifecycle
  # ============================================================================

  describe "Complete Subscription Lifecycle" do
    @tag :integration
    test "new workspace to enterprise subscription flow", %{conn: conn, workspace: workspace} do
      # Step 1: Check initial state - should create free subscription
      initial_subscription =
        build(:subscription,
          workspace: workspace,
          plan_id: "free",
          status: "active",
          amount: 0
        )

      expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
        {:ok, initial_subscription}
      end)

      conn = get(conn, "/api/v1/billing/subscription")

      assert %{"subscription" => %{"plan_id" => "free", "status" => "active"}} =
               json_response(conn, 200)

      # Step 2: Check available plans
      plans = %{
        starter: %{name: "Starter", price_cents: 990, credits: 100},
        professional: %{name: "Professional", price_cents: 2990, credits: 500},
        enterprise: %{name: "Enterprise", price_cents: 9990, credits: 2000}
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :get_plans, fn -> plans end)

      conn = get(conn, "/api/v1/billing/plans")
      response = json_response(conn, 200)
      assert length(response["plans"]) == 3

      enterprise_plan = Enum.find(response["plans"], &(&1["id"] == "enterprise"))
      assert enterprise_plan["amount"] == 9990

      # Step 3: Add payment method before upgrading
      payment_details = %{
        "type" => "card",
        "card_number" => "4242424242424242",
        "exp_month" => 12,
        "exp_year" => 2028,
        "cvc" => "123"
      }

      new_payment_method =
        build(:payment_method,
          workspace: workspace,
          type: "card",
          is_default: true,
          status: "active"
        )

      expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, ^payment_details ->
        {:ok, new_payment_method}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => payment_details
        })

      assert %{"payment_method" => %{"type" => "card"}} = json_response(conn, 200)

      # Step 4: Create checkout session for enterprise plan
      checkout_session = %{
        id: "cs_enterprise_123",
        url: "https://checkout.example.com/cs_enterprise_123"
      }

      provider_mock = Sparkline.Billing.Providers.DodoMock
      Application.put_env(:sparkline, :billing_provider, provider_mock)

      expect(provider_mock, :create_checkout_session, fn ^workspace, "enterprise", _, _ ->
        {:ok, checkout_session}
      end)

      conn =
        post(conn, "/api/v1/billing/checkout", %{
          "plan_id" => "enterprise",
          "success_url" => "https://app.test/success",
          "cancel_url" => "https://app.test/cancel"
        })

      assert %{
               "session_id" => "cs_enterprise_123",
               "url" => "https://checkout.example.com/cs_enterprise_123"
             } = json_response(conn, 200)

      # Step 5: Simulate successful payment webhook
      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_enterprise_upgrade",
        "plan_id" => "enterprise"
      }

      credit_result = %{credits_added: 2000, new_balance: 2000}

      expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn workspace_id,
                                                                            "enterprise",
                                                                            "pay_enterprise_upgrade",
                                                                            [provider: "dodo"] ->
        assert workspace_id == workspace.id
        {:ok, credit_result}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert %{"status" => "success", "credits_added" => 2000} = json_response(conn, 200)

      # Step 6: Update subscription to enterprise
      enterprise_subscription = %{
        initial_subscription
        | plan_id: "enterprise",
          status: "active",
          amount: 9990
      }

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        initial_subscription
      end)

      expect(Sparkline.BillingMock, :update_subscription, fn _, "enterprise" ->
        {:ok, enterprise_subscription}
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "enterprise"})

      assert %{"subscription" => %{"plan_id" => "enterprise", "amount" => 9990}} =
               json_response(conn, 200)

      # Step 7: Verify quota is now enterprise level
      enterprise_quota = %{
        current_balance: 2000,
        limit: 2000,
        remaining: 2000
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn workspace_id,
                                                                       "analysis",
                                                                       1 ->
        assert workspace_id == workspace.id
        {:ok, :within_quota, enterprise_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")

      assert %{"status" => "within_quota", "details" => %{"limit" => 2000}} =
               json_response(conn, 200)
    end

    @tag :integration
    test "subscription downgrade with proration", %{conn: conn, workspace: workspace} do
      # Start with professional subscription
      professional_subscription =
        build(:subscription,
          workspace: workspace,
          plan_id: "professional",
          status: "active",
          amount: 2990
        )

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        professional_subscription
      end)

      # Downgrade to starter
      starter_subscription = %{professional_subscription | plan_id: "starter", amount: 990}

      expect(Sparkline.BillingMock, :update_subscription, fn _, "starter" ->
        {:ok, starter_subscription}
      end)

      conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => "starter"})

      assert %{"subscription" => %{"plan_id" => "starter", "amount" => 990}} =
               json_response(conn, 200)

      # Verify quota is reduced
      starter_quota = %{
        current_balance: 100,
        limit: 100,
        remaining: 100
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, "analysis", 1 ->
        {:ok, :within_quota, starter_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")
      assert %{"details" => %{"limit" => 100}} = json_response(conn, 200)
    end

    @tag :integration
    test "subscription cancellation flow", %{conn: conn, workspace: workspace} do
      # Start with active subscription
      active_subscription =
        build(:subscription,
          workspace: workspace,
          plan_id: "professional",
          status: "active"
        )

      expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
        active_subscription
      end)

      # Cancel at period end
      canceled_subscription = %{
        active_subscription
        | status: "canceled",
          cancel_at_period_end: true,
          canceled_at: DateTime.utc_now()
      }

      expect(Sparkline.BillingMock, :cancel_subscription, fn _, opts ->
        assert opts[:immediate] == false
        assert opts[:reason] == "switching_provider"
        {:ok, canceled_subscription}
      end)

      conn =
        delete(conn, "/api/v1/billing/subscription?immediate=false&reason=switching_provider")

      assert %{"subscription" => %{"status" => "canceled"}} = json_response(conn, 200)

      # Verify can still use service until period end
      remaining_quota = %{current_balance: 250, limit: 500, remaining: 250}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, _, _ ->
        {:ok, :within_quota, remaining_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")
      assert %{"status" => "within_quota"} = json_response(conn, 200)
    end
  end

  # ============================================================================
  # Usage-Based Billing Workflows
  # ============================================================================

  describe "Usage-Based Billing Workflows" do
    @tag :integration
    test "quota consumption and enforcement workflow", %{conn: conn, workspace: workspace} do
      # Step 1: Check quota with sufficient credits
      sufficient_quota = %{current_balance: 50, limit: 100, remaining: 50}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, "analysis", 1 ->
        {:ok, :within_quota, sufficient_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")

      assert %{"status" => "within_quota", "details" => %{"remaining" => 50}} =
               json_response(conn, 200)

      # Step 2: Simulate heavy usage - check quota near limit
      low_quota = %{current_balance: 2, limit: 100, remaining: 2}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, "analysis", 1 ->
        {:ok, :within_quota, low_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")

      assert %{"status" => "within_quota", "details" => %{"remaining" => 2}} =
               json_response(conn, 200)

      # Step 3: Attempt analysis that would exceed quota
      exceeded_quota = %{current_balance: 0, limit: 100, used: 100, remaining: 0}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, "video_analysis", 2 ->
        {:error, :quota_exceeded, exceeded_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/video_analysis")

      assert %{
               "status" => "quota_exceeded",
               "upgrade_url" => "/billing/upgrade"
             } = json_response(conn, 402)

      # Step 4: Purchase more credits via checkout
      checkout_session = %{id: "cs_credit_purchase", url: "https://checkout.example.com/credits"}

      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_checkout_session, fn _, "professional", _, _ ->
        {:ok, checkout_session}
      end)

      conn = post(conn, "/api/v1/billing/checkout", %{"plan_id" => "professional"})
      assert %{"session_id" => "cs_credit_purchase"} = json_response(conn, 200)

      # Step 5: Simulate successful credit purchase
      webhook_payload = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_credit_purchase",
        "plan_id" => "professional"
      }

      credit_result = %{credits_added: 500, new_balance: 500}

      expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn _, _, _, _ ->
        {:ok, credit_result}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
      assert %{"credits_added" => 500, "new_balance" => 500} = json_response(conn, 200)

      # Step 6: Verify quota is restored
      restored_quota = %{current_balance: 500, limit: 500, remaining: 500}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, "video_analysis", 2 ->
        {:ok, :within_quota, restored_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/video_analysis")

      assert %{"status" => "within_quota", "details" => %{"remaining" => 500}} =
               json_response(conn, 200)
    end

    @tag :integration
    test "monthly usage tracking and invoicing workflow", %{conn: conn, workspace: workspace} do
      # Step 1: Check usage at month start
      empty_usage = %{
        recent_consumption: 0,
        current_balance: 1000,
        recent_purchases: 1,
        transaction_count: 1,
        recent_transactions: []
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
        {:ok, empty_usage}
      end)

      conn = get(conn, "/api/v1/billing/usage")
      response = json_response(conn, 200)
      assert response["usage"]["analysis"] == 0
      assert response["current_balance"] == 1000

      # Step 2: Simulate usage throughout month
      monthly_usage = %{
        recent_consumption: 450,
        current_balance: 550,
        recent_purchases: 1,
        # 450 consumption + 1 purchase
        transaction_count: 451,
        recent_transactions: [
          %{
            id: "tx_purchase",
            transaction_type: "credit",
            amount: 1000,
            description: "Professional plan purchase"
          },
          %{
            id: "tx_usage_1",
            transaction_type: "debit",
            amount: -5,
            description: "Image analysis"
          },
          %{id: "tx_usage_2", transaction_type: "debit", amount: -2, description: "Text analysis"}
        ]
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
        {:ok, monthly_usage}
      end)

      conn = get(conn, "/api/v1/billing/usage")
      response = json_response(conn, 200)
      assert response["usage"]["analysis"] == 450
      assert response["current_balance"] == 550
      assert length(response["recent_transactions"]) == 3

      # Step 3: Generate monthly invoice
      invoices = [
        build(:invoice,
          workspace: workspace,
          status: "paid",
          amount_due: 2990,
          period_start: "2025-01-01T00:00:00Z",
          period_end: "2025-02-01T00:00:00Z"
        )
      ]

      expect(Sparkline.BillingMock, :list_invoices, fn ^workspace, _, _ ->
        invoices
      end)

      conn = get(conn, "/api/v1/billing/invoices")
      response = json_response(conn, 200)
      assert length(response["invoices"]) == 1
      assert List.first(response["invoices"])["amount_due"] == 2990

      # Step 4: Generate reconciliation report
      reconciliation_report = %{
        workspace_id: workspace.id,
        period: %{
          start: "2025-01-01T00:00:00Z",
          end: "2025-01-31T23:59:59Z"
        },
        summary: %{
          total_charges: 2990,
          total_payments: 2990,
          outstanding_balance: 0,
          currency: "usd"
        },
        transactions: [
          %{
            date: "2025-01-01T00:00:00Z",
            type: "charge",
            description: "Professional plan subscription",
            amount: 2990,
            balance: 2990
          },
          %{
            date: "2025-01-01T00:00:00Z",
            type: "payment",
            description: "Credit card payment",
            amount: 2990,
            balance: 0
          }
        ]
      }

      expect(Sparkline.BillingMock, :generate_reconciliation_report, fn ^workspace, _, _ ->
        reconciliation_report
      end)

      conn = get(conn, "/api/v1/billing/reconciliation")
      response = json_response(conn, 200)
      assert response["summary"]["outstanding_balance"] == 0
      assert length(response["transactions"]) == 2
    end
  end

  # ============================================================================
  # Payment Method Management Workflows
  # ============================================================================

  describe "Payment Method Management Workflows" do
    @tag :integration
    test "complete payment method lifecycle", %{conn: conn, workspace: workspace} do
      # Step 1: Check empty payment methods
      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:ok, []}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")
      assert %{"payment_methods" => []} = json_response(conn, 200)

      # Step 2: Add first payment method (credit card)
      card_details = %{
        "type" => "card",
        "card_number" => "4242424242424242",
        "exp_month" => 12,
        "exp_year" => 2028,
        "cvc" => "123"
      }

      card_method =
        build(:payment_method,
          workspace: workspace,
          type: "card",
          external_id: "pm_card_123",
          is_default: true
        )

      expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, ^card_details ->
        {:ok, card_method}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => card_details
        })

      assert %{"payment_method" => %{"type" => "card", "is_default" => true}} =
               json_response(conn, 200)

      # Step 3: Add second payment method (bank account)
      bank_details = %{
        "type" => "bank_account",
        "account_number" => "000123456789",
        "routing_number" => "110000000"
      }

      bank_method =
        build(:payment_method,
          workspace: workspace,
          type: "bank_account",
          external_id: "pm_bank_456",
          is_default: false
        )

      expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, ^bank_details ->
        {:ok, bank_method}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => bank_details
        })

      assert %{"payment_method" => %{"type" => "bank_account"}} = json_response(conn, 200)

      # Step 4: List all payment methods
      both_methods = [card_method, bank_method]

      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:ok, both_methods}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")
      response = json_response(conn, 200)
      assert length(response["payment_methods"]) == 2

      # Step 5: Change default payment method to bank account
      updated_bank_method = %{bank_method | is_default: true}

      expect(Sparkline.RepoMock, :get_by, fn _, opts ->
        assert opts[:id] == "pm_bank_456"
        bank_method
      end)

      expect(Sparkline.BillingMock, :set_default_payment_method, fn ^workspace, ^bank_method ->
        {:ok, updated_bank_method}
      end)

      conn = put(conn, "/api/v1/billing/payment_methods/pm_bank_456/default")
      assert %{"payment_method" => %{"is_default" => true}} = json_response(conn, 200)

      # Step 6: Remove the credit card
      expect(Sparkline.RepoMock, :get_by, fn _, opts ->
        assert opts[:id] == "pm_card_123"
        card_method
      end)

      expect(Sparkline.BillingMock, :remove_payment_method, fn ^card_method ->
        {:ok, card_method}
      end)

      conn = delete(conn, "/api/v1/billing/payment_methods/pm_card_123")
      assert response(conn, 204)

      # Step 7: Verify only bank account remains
      remaining_methods = [updated_bank_method]

      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:ok, remaining_methods}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")
      response = json_response(conn, 200)
      assert length(response["payment_methods"]) == 1
      assert List.first(response["payment_methods"])["type"] == "bank_account"
    end
  end

  # ============================================================================
  # Error Recovery Workflows
  # ============================================================================

  describe "Error Recovery Workflows" do
    @tag :integration
    test "payment failure and recovery workflow", %{conn: conn, workspace: workspace} do
      # Step 1: Attempt to create checkout session
      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_checkout_session, fn _, _, _, _ ->
        {:ok, %{id: "cs_test_123", url: "https://checkout.example.com/cs_test_123"}}
      end)

      Application.put_env(:sparkline, :billing_provider, provider_mock)

      conn = post(conn, "/api/v1/billing/checkout", %{"plan_id" => "professional"})
      assert %{"session_id" => "cs_test_123"} = json_response(conn, 200)

      # Step 2: Simulate failed payment webhook
      failed_webhook = %{
        "event_type" => "payment.failed",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_failed_123",
        "failure_reason" => "insufficient_funds"
      }

      conn = post(conn, "/api/v1/billing/webhooks/dodo", failed_webhook)
      assert %{"status" => "acknowledged"} = json_response(conn, 200)

      # Step 3: Verify quota is still limited (payment didn't go through)
      limited_quota = %{current_balance: 10, limit: 100, remaining: 10}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, _, _ ->
        {:ok, :within_quota, limited_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")
      assert %{"details" => %{"remaining" => 10}} = json_response(conn, 200)

      # Step 4: Add valid payment method and retry
      valid_payment_details = %{
        "type" => "card",
        # Valid test card
        "card_number" => "4000000000000002",
        "exp_month" => 12,
        "exp_year" => 2028,
        "cvc" => "123"
      }

      valid_method = build(:payment_method, workspace: workspace, status: "active")

      expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, ^valid_payment_details ->
        {:ok, valid_method}
      end)

      conn =
        post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => valid_payment_details
        })

      assert %{"payment_method" => %{"status" => "active"}} = json_response(conn, 200)

      # Step 5: Retry checkout with valid payment method
      expect(provider_mock, :create_checkout_session, fn _, _, _, _ ->
        {:ok, %{id: "cs_retry_456", url: "https://checkout.example.com/cs_retry_456"}}
      end)

      conn = post(conn, "/api/v1/billing/checkout", %{"plan_id" => "professional"})
      assert %{"session_id" => "cs_retry_456"} = json_response(conn, 200)

      # Step 6: Simulate successful payment this time
      success_webhook = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_success_456",
        "plan_id" => "professional"
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn _, _, _, _ ->
        {:ok, %{credits_added: 500, new_balance: 510}}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", success_webhook)
      assert %{"status" => "success", "credits_added" => 500} = json_response(conn, 200)

      # Step 7: Verify quota is now sufficient
      sufficient_quota = %{current_balance: 510, limit: 500, remaining: 510}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, _, _ ->
        {:ok, :within_quota, sufficient_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")
      assert %{"details" => %{"remaining" => 510}} = json_response(conn, 200)
    end

    @tag :integration
    test "refund processing workflow", %{conn: conn, workspace: workspace} do
      # Step 1: Start with successful payment
      success_webhook = %{
        "event_type" => "payment.succeeded",
        "workspace_id" => workspace.id,
        "payment_id" => "pay_to_refund_123",
        "plan_id" => "professional"
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn _, _, _, _ ->
        {:ok, %{credits_added: 500, new_balance: 500}}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", success_webhook)
      assert %{"credits_added" => 500} = json_response(conn, 200)

      # Step 2: Customer requests refund (partial)
      refund_webhook = %{
        "event_type" => "payment.refunded",
        "workspace_id" => workspace.id,
        "original_payment_id" => "pay_to_refund_123",
        # Half refund (2990/2)
        "refund_amount" => "1495",
        "reason" => "partial_dissatisfaction"
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :process_refund!, fn workspace_id,
                                                                           payment_id,
                                                                           amount,
                                                                           reason ->
        assert workspace_id == workspace.id
        assert payment_id == "pay_to_refund_123"
        assert Decimal.equal?(amount, Decimal.new("1495"))
        assert reason == "partial_dissatisfaction"
        {:ok, %{credits_refunded: 250, new_balance: 250}}
      end)

      conn = post(conn, "/api/v1/billing/webhooks/dodo", refund_webhook)

      assert %{
               "status" => "success",
               "credits_refunded" => 250,
               "new_balance" => 250
             } = json_response(conn, 200)

      # Step 3: Verify quota reflects refunded credits
      refunded_quota = %{current_balance: 250, limit: 500, remaining: 250}

      expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, _, _ ->
        {:ok, :within_quota, refunded_quota}
      end)

      conn = get(conn, "/api/v1/billing/quota/analysis")
      assert %{"details" => %{"remaining" => 250}} = json_response(conn, 200)

      # Step 4: Check that usage reflects the refund transaction
      usage_with_refund = %{
        recent_consumption: 250,
        current_balance: 250,
        recent_purchases: 1,
        # purchase + consumption + refund
        transaction_count: 3,
        recent_transactions: [
          %{id: "tx_purchase", transaction_type: "credit", amount: 500},
          %{id: "tx_consumption", transaction_type: "debit", amount: -250},
          %{
            id: "tx_refund",
            transaction_type: "credit",
            amount: -250,
            description: "Refund: partial_dissatisfaction"
          }
        ]
      }

      expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
        {:ok, usage_with_refund}
      end)

      conn = get(conn, "/api/v1/billing/usage")
      response = json_response(conn, 200)
      assert response["current_balance"] == 250
      assert length(response["recent_transactions"]) == 3

      refund_tx =
        Enum.find(response["recent_transactions"], &(&1["type"] == "credit" && &1["amount"] < 0))

      assert refund_tx["description"] == "Refund: partial_dissatisfaction"
    end
  end

  # ============================================================================
  # Customer Portal Integration
  # ============================================================================

  describe "Customer Portal Integration" do
    @tag :integration
    test "complete portal session workflow", %{conn: conn, workspace: workspace} do
      # Step 1: Create portal session
      portal_session = %{
        id: "bps_portal_123",
        url: "https://billing.example.com/portal/bps_portal_123"
      }

      provider_mock = Sparkline.Billing.Providers.DodoMock

      expect(provider_mock, :create_portal_session, fn ^workspace, return_url ->
        assert return_url == "https://app.test/dashboard"
        {:ok, portal_session}
      end)

      Application.put_env(:sparkline, :billing_provider, provider_mock)

      conn =
        post(conn, "/api/v1/billing/portal", %{
          "return_url" => "https://app.test/dashboard"
        })

      assert %{
               "session_id" => "bps_portal_123",
               "url" => "https://billing.example.com/portal/bps_portal_123"
             } = json_response(conn, 200)

      # Step 2: Verify user can access current billing info before portal
      subscription = build(:subscription, workspace: workspace, plan_id: "professional")

      expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
        {:ok, subscription}
      end)

      conn = get(conn, "/api/v1/billing/subscription")
      assert %{"subscription" => %{"plan_id" => "professional"}} = json_response(conn, 200)

      # Step 3: Simulate user making changes in portal (e.g., updating payment method)
      # This would happen outside our API, but we can simulate the result

      updated_payment_method =
        build(:payment_method,
          workspace: workspace,
          type: "card",
          # Different from original
          card_last4: "1234",
          is_default: true
        )

      expect(Sparkline.BillingMock, :list_payment_methods, fn ^workspace ->
        {:ok, [updated_payment_method]}
      end)

      conn = get(conn, "/api/v1/billing/payment_methods")
      response = json_response(conn, 200)
      assert List.first(response["payment_methods"])["card_last4"] == "1234"

      # Step 4: Verify subscription remains unchanged (portal didn't modify it)
      expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
        {:ok, subscription}
      end)

      conn = get(conn, "/api/v1/billing/subscription")
      assert %{"subscription" => %{"plan_id" => "professional"}} = json_response(conn, 200)
    end
  end

  # ============================================================================
  # Helper functions
  # ============================================================================

  defp reset_billing_state(workspace) do
    # Reset any billing state for clean tests
    # This would typically clean up test database records
    :ok
  end
end
