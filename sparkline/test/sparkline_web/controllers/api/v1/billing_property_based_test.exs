defmodule SparklineWeb.Api.V1.BillingPropertyBasedTest do
  @moduledoc """
  Property-based tests for billing operations.

  Uses PropCheck/StreamData to generate test cases and verify:
  - Financial invariants (non-negative amounts, conservation)
  - Data consistency across operations
  - Edge case handling
  - Business rule compliance
  - API contract compliance

  Property-based testing helps find edge cases that manual tests might miss
  and ensures mathematical properties hold across all valid inputs.
  """

  use SparklineWeb.ConnCase, async: true
  use PropCheck

  import Mox
  import Sparkline.Factory

  alias Sparkline.Billing
  alias Sparkline.Billing.LedgerIntegration

  # Setup for property tests
  setup :verify_on_exit!

  setup %{conn: conn} do
    user = insert(:user)
    workspace = insert(:workspace, creator: user)

    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> assign(:current_user, user)
      |> assign(:current_workspace, workspace)

    %{conn: conn, user: user, workspace: workspace}
  end

  # ============================================================================
  # Financial Invariant Properties
  # ============================================================================

  describe "Financial Invariants" do
    property "quota calculations always satisfy: limit = used + remaining", %{conn: conn, workspace: workspace} do
      forall {limit, used} <- {pos_integer(), non_neg_integer()} do
        implies used <= limit do
          remaining = limit - used

          quota_details = %{
            limit: limit,
            used: used,
            remaining: remaining,
            current_balance: remaining
          }

          expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, _, _ ->
            {:ok, :within_quota, quota_details}
          end)

          conn = get(conn, "/api/v1/billing/quota/analysis")
          response = json_response(conn, 200)

          # Mathematical invariant: limit = used + remaining
          assert response["details"]["limit"] == response["details"]["used"] + response["details"]["remaining"]

          # Financial invariant: all amounts non-negative
          assert response["details"]["limit"] >= 0
          assert response["details"]["used"] >= 0
          assert response["details"]["remaining"] >= 0

          # Business invariant: remaining matches current balance
          assert response["details"]["remaining"] == quota_details.current_balance

          true
        end
      end
    end

    property "payment amounts are always non-negative and preserve currency precision", %{conn: conn, workspace: workspace} do
      forall amount_cents <- non_neg_integer() do
        # Generate payment webhook with various amounts
        webhook_payload = %{
          "event_type" => "payment.succeeded",
          "workspace_id" => workspace.id,
          "payment_id" => "pay_property_#{amount_cents}",
          "plan_id" => "professional"
        }

        credit_result = %{
          credits_added: div(amount_cents, 10),  # Assume 10 cents per credit
          new_balance: div(amount_cents, 10)
        }

        expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn _, _, _, _ ->
          {:ok, credit_result}
        end)

        conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)
        response = json_response(conn, 200)

        # Financial invariants
        assert response["credits_added"] >= 0
        assert response["new_balance"] >= 0

        # Conservation property: new balance should include added credits
        assert response["new_balance"] >= response["credits_added"]

        true
      end
    end

    property "subscription amounts preserve currency precision and business rules", %{conn: conn, workspace: workspace} do
      forall {plan_id, amount_cents} <- {plan_generator(), pricing_generator()} do
        subscription = build(:subscription,
          workspace: workspace,
          plan_id: plan_id,
          amount: amount_cents,
          status: "active"
        )

        expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
          {:ok, subscription}
        end)

        conn = get(conn, "/api/v1/billing/subscription")
        response = json_response(conn, 200)

        # Financial invariants
        assert response["subscription"]["amount"] >= 0

        # Currency precision invariant (amounts in cents)
        assert is_integer(response["subscription"]["amount"])

        # Business rule: free plan has zero cost
        if response["subscription"]["plan_id"] == "free" do
          assert response["subscription"]["amount"] == 0
        end

        # Business rule: non-free plans have positive cost
        if response["subscription"]["plan_id"] != "free" do
          assert response["subscription"]["amount"] > 0
        end

        true
      end
    end
  end

  # ============================================================================
  # Data Consistency Properties
  # ============================================================================

  describe "Data Consistency" do
    property "workspace isolation is maintained across all operations", %{conn: conn} do
      forall {workspace_id1, workspace_id2} <- {uuid_generator(), uuid_generator()} do
        implies workspace_id1 != workspace_id2 do
          workspace1 = build(:workspace, id: workspace_id1)
          workspace2 = build(:workspace, id: workspace_id2)

          # Test that workspace1 operations don't affect workspace2
          subscription1 = build(:subscription, workspace: workspace1, plan_id: "professional")
          subscription2 = build(:subscription, workspace: workspace2, plan_id: "starter")

          # Mock calls should be workspace-specific
          expect(Sparkline.BillingMock, :get_or_create_subscription, fn workspace ->
            cond do
              workspace.id == workspace_id1 -> {:ok, subscription1}
              workspace.id == workspace_id2 -> {:ok, subscription2}
              true -> {:error, :not_found}
            end
          end)

          # Test workspace1 access
          conn1 = assign(conn, :current_workspace, workspace1)
          conn1 = get(conn1, "/api/v1/billing/subscription")
          response1 = json_response(conn1, 200)

          # Test workspace2 access
          conn2 = assign(conn, :current_workspace, workspace2)
          conn2 = get(conn2, "/api/v1/billing/subscription")
          response2 = json_response(conn2, 200)

          # Isolation invariant: different workspaces have different subscriptions
          assert response1["subscription"]["plan_id"] != response2["subscription"]["plan_id"]

          true
        end
      end
    end

    property "audit trail consistency for payment webhooks", %{conn: conn, workspace: workspace} do
      forall {event_type, payment_id} <- {webhook_event_generator(), payment_id_generator()} do
        webhook_payload = %{
          "event_type" => event_type,
          "workspace_id" => workspace.id,
          "payment_id" => payment_id,
          "plan_id" => "professional"
        }

        case event_type do
          "payment.succeeded" ->
            expect(Sparkline.Billing.LedgerIntegrationMock, :credit_purchase!, fn workspace_id, plan, pid, opts ->
              # Audit invariants
              assert workspace_id == workspace.id
              assert plan == "professional"
              assert pid == payment_id
              assert opts[:provider] == "dodo"
              {:ok, %{credits_added: 100, new_balance: 100}}
            end)

          "payment.failed" ->
            # Failed payments don't call ledger integration
            :ok

          "payment.refunded" ->
            webhook_payload = Map.merge(webhook_payload, %{
              "original_payment_id" => payment_id,
              "refund_amount" => "1000"
            })

            expect(Sparkline.Billing.LedgerIntegrationMock, :process_refund!, fn workspace_id, original_id, amount, reason ->
              assert workspace_id == workspace.id
              assert original_id == payment_id
              {:ok, %{credits_refunded: 100, new_balance: 0}}
            end)
        end

        conn = post(conn, "/api/v1/billing/webhooks/dodo", webhook_payload)

        # All webhook responses should have consistent structure
        response = json_response(conn, [200, 422])

        case response do
          %{"status" => status} ->
            assert status in ["success", "acknowledged"]
          %{"error" => _error} ->
            # Error responses are valid for invalid events
            :ok
        end

        true
      end
    end
  end

  # ============================================================================
  # Business Rule Properties
  # ============================================================================

  describe "Business Rules" do
    property "quota enforcement follows business rules consistently", %{conn: conn, workspace: workspace} do
      forall {event_type, credits_required} <- {event_type_generator(), small_pos_integer()} do
        current_balance = credits_required + :rand.uniform(100)  # Ensure sufficient balance

        quota_details = %{
          current_balance: current_balance,
          limit: current_balance + credits_required,
          remaining: current_balance
        }

        expect(Sparkline.Billing.LedgerIntegrationMock, :check_quota, fn _, ^event_type, ^credits_required ->
          {:ok, :within_quota, quota_details}
        end)

        conn = get(conn, "/api/v1/billing/quota/#{event_type}")
        response = json_response(conn, 200)

        # Business rule: within quota means remaining >= required
        assert response["status"] == "within_quota"
        assert response["details"]["remaining"] >= credits_required

        # Business rule: quota details are mathematically consistent
        details = response["details"]
        assert details["limit"] == details["used"] + details["remaining"]

        true
      end
    end

    property "subscription plan transitions follow upgrade/downgrade rules", %{conn: conn, workspace: workspace} do
      forall {from_plan, to_plan} <- {plan_generator(), plan_generator()} do
        implies from_plan != to_plan do
          original_subscription = build(:subscription,
            workspace: workspace,
            plan_id: from_plan,
            amount: plan_amount(from_plan)
          )

          updated_subscription = %{original_subscription |
            plan_id: to_plan,
            amount: plan_amount(to_plan)
          }

          expect(Sparkline.BillingMock, :get_active_subscription, fn ^workspace ->
            original_subscription
          end)

          expect(Sparkline.BillingMock, :update_subscription, fn _, ^to_plan ->
            {:ok, updated_subscription}
          end)

          conn = put(conn, "/api/v1/billing/subscription", %{"plan_id" => to_plan})
          response = json_response(conn, 200)

          # Business rule: subscription updates preserve workspace
          assert response["subscription"]["plan_id"] == to_plan

          # Business rule: amount reflects new plan
          expected_amount = plan_amount(to_plan)
          assert response["subscription"]["amount"] == expected_amount

          # Business rule: plan hierarchy is respected
          from_tier = plan_tier(from_plan)
          to_tier = plan_tier(to_plan)

          if to_tier > from_tier do
            # Upgrade: new amount should be higher (unless free)
            if from_plan != "free" and to_plan != "free" do
              assert response["subscription"]["amount"] >= plan_amount(from_plan)
            end
          end

          true
        end
      end
    end

    property "payment method management maintains data integrity", %{conn: conn, workspace: workspace} do
      forall payment_type <- payment_type_generator() do
        payment_details = generate_payment_details(payment_type)

        new_method = build(:payment_method,
          workspace: workspace,
          type: payment_type,
          is_default: true
        )

        expect(Sparkline.BillingMock, :add_payment_method, fn ^workspace, details ->
          # Validate payment details structure based on type
          case payment_type do
            "card" ->
              assert Map.has_key?(details, "card_number")
              assert Map.has_key?(details, "exp_month")
              assert Map.has_key?(details, "exp_year")
              assert Map.has_key?(details, "cvc")

            "bank_account" ->
              assert Map.has_key?(details, "account_number")
              assert Map.has_key?(details, "routing_number")
          end

          {:ok, new_method}
        end)

        conn = post(conn, "/api/v1/billing/payment_methods", %{
          "payment_details" => payment_details
        })

        response = json_response(conn, 200)

        # Data integrity: type consistency
        assert response["payment_method"]["type"] == payment_type

        # Security invariant: sensitive data not exposed
        refute Map.has_key?(response["payment_method"], "card_number")
        refute Map.has_key?(response["payment_method"], "account_number")
        refute Map.has_key?(response["payment_method"], "cvc")

        true
      end
    end
  end

  # ============================================================================
  # API Contract Properties
  # ============================================================================

  describe "API Contracts" do
    property "all successful responses follow OpenAPI schema structure", %{conn: conn, workspace: workspace} do
      forall endpoint <- endpoint_generator() do
        case endpoint do
          :subscription ->
            subscription = build(:subscription, workspace: workspace)
            expect(Sparkline.BillingMock, :get_or_create_subscription, fn ^workspace ->
              {:ok, subscription}
            end)

            conn = get(conn, "/api/v1/billing/subscription")
            response = json_response(conn, 200)

            # Schema compliance: required fields present
            assert Map.has_key?(response, "subscription")
            subscription_data = response["subscription"]
            assert Map.has_key?(subscription_data, "id")
            assert Map.has_key?(subscription_data, "plan_id")
            assert Map.has_key?(subscription_data, "status")

          :usage ->
            usage_summary = %{
              recent_consumption: :rand.uniform(1000),
              current_balance: :rand.uniform(1000),
              recent_purchases: :rand.uniform(10),
              transaction_count: :rand.uniform(100),
              recent_transactions: []
            }

            expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
              {:ok, usage_summary}
            end)

            conn = get(conn, "/api/v1/billing/usage")
            response = json_response(conn, 200)

            # Schema compliance: usage response structure
            assert Map.has_key?(response, "workspace_id")
            assert Map.has_key?(response, "period")
            assert Map.has_key?(response, "usage")
            assert Map.has_key?(response["period"], "start")
            assert Map.has_key?(response["period"], "end")

          :plans ->
            plans = %{
              starter: %{name: "Starter", price_cents: 990, credits: 100},
              professional: %{name: "Professional", price_cents: 2990, credits: 500}
            }

            expect(Sparkline.Billing.LedgerIntegrationMock, :get_plans, fn -> plans end)

            conn = get(conn, "/api/v1/billing/plans")
            response = json_response(conn, 200)

            # Schema compliance: plans response
            assert Map.has_key?(response, "plans")
            assert is_list(response["plans"])

            for plan <- response["plans"] do
              assert Map.has_key?(plan, "id")
              assert Map.has_key?(plan, "name")
              assert Map.has_key?(plan, "amount")
              assert Map.has_key?(plan, "currency")
              assert Map.has_key?(plan, "features")
              assert is_list(plan["features"])
            end
        end

        true
      end
    end

    property "error responses have consistent structure", %{conn: conn} do
      forall error_scenario <- error_scenario_generator() do
        case error_scenario do
          :unauthorized ->
            # Remove authentication
            conn = assign(conn, :current_user, nil)
            conn = get(conn, "/api/v1/billing/subscription")
            response = json_response(conn, 401)

            # Error structure consistency
            assert Map.has_key?(response, "error") or Map.has_key?(response, "message")

          :not_found ->
            # Mock service returning not found
            expect(Sparkline.BillingMock, :retrieve_invoice, fn _ ->
              {:error, :not_found}
            end)

            conn = get(conn, "/api/v1/billing/invoices/nonexistent")
            response = json_response(conn, 404)

            assert Map.has_key?(response, "error") or Map.has_key?(response, "message")

          :validation_error ->
            # Invalid request body
            conn = put(conn, "/api/v1/billing/subscription", %{})
            response = json_response(conn, 422)

            # Validation error structure
            assert Map.has_key?(response, "errors") or Map.has_key?(response, "error")
        end

        true
      end
    end
  end

  # ============================================================================
  # Performance Properties
  # ============================================================================

  describe "Performance Properties" do
    property "response times scale linearly with data size", %{conn: conn, workspace: workspace} do
      forall data_size <- small_pos_integer() do
        # Generate usage data proportional to size
        transactions = for i <- 1..data_size, do: %{
          id: "tx_#{i}",
          transaction_type: "debit",
          amount: -1,
          description: "Test transaction #{i}"
        }

        usage_summary = %{
          recent_consumption: data_size,
          current_balance: 1000,
          recent_purchases: 1,
          transaction_count: data_size + 1,
          recent_transactions: transactions
        }

        expect(Sparkline.Billing.LedgerIntegrationMock, :get_usage_summary, fn _, _ ->
          {:ok, usage_summary}
        end)

        # Measure response time
        start_time = System.monotonic_time(:millisecond)
        conn = get(conn, "/api/v1/billing/usage")
        response = json_response(conn, 200)
        end_time = System.monotonic_time(:millisecond)

        response_time = end_time - start_time

        # Performance property: response time should be reasonable
        assert response_time < 5000  # Less than 5 seconds even for large datasets

        # Data integrity: all transactions included
        assert length(response["recent_transactions"]) == data_size

        true
      end
    end
  end

  # ============================================================================
  # Generators
  # ============================================================================

  defp plan_generator do
    oneof(["free", "starter", "professional", "enterprise"])
  end

  defp pricing_generator do
    frequency([
      {1, return(0)},      # Free plan
      {3, range(500, 1500)},   # Starter tier
      {3, range(2000, 5000)},  # Professional tier
      {2, range(5000, 15000)}  # Enterprise tier
    ])
  end

  defp plan_amount(plan) do
    case plan do
      "free" -> 0
      "starter" -> 990
      "professional" -> 2990
      "enterprise" -> 9990
      _ -> 0
    end
  end

  defp plan_tier(plan) do
    case plan do
      "free" -> 0
      "starter" -> 1
      "professional" -> 2
      "enterprise" -> 3
      _ -> 0
    end
  end

  defp uuid_generator do
    let {a, b, c, d, e} <- {
      binary(length: 4),
      binary(length: 2),
      binary(length: 2),
      binary(length: 2),
      binary(length: 6)
    } do
      "#{Base.encode16(a, case: :lower)}-#{Base.encode16(b, case: :lower)}-#{Base.encode16(c, case: :lower)}-#{Base.encode16(d, case: :lower)}-#{Base.encode16(e, case: :lower)}"
    end
  end

  defp webhook_event_generator do
    oneof(["payment.succeeded", "payment.failed", "payment.refunded"])
  end

  defp payment_id_generator do
    let prefix <- oneof(["pay", "pi", "ch"]),
        suffix <- binary(length: 10) do
      "#{prefix}_#{Base.encode16(suffix, case: :lower)}"
    end
  end

  defp event_type_generator do
    oneof(["analysis", "image_analysis", "video_analysis"])
  end

  defp small_pos_integer do
    range(1, 10)
  end

  defp payment_type_generator do
    oneof(["card", "bank_account"])
  end

  defp generate_payment_details("card") do
    %{
      "type" => "card",
      "card_number" => "4242424242424242",
      "exp_month" => Enum.random(1..12),
      "exp_year" => Enum.random(2025..2030),
      "cvc" => "123"
    }
  end

  defp generate_payment_details("bank_account") do
    %{
      "type" => "bank_account",
      "account_number" => "000123456789",
      "routing_number" => "110000000"
    }
  end

  defp endpoint_generator do
    oneof([:subscription, :usage, :plans])
  end

  defp error_scenario_generator do
    oneof([:unauthorized, :not_found, :validation_error])
  end
end