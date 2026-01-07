defmodule Sparkline.Billing.LedgerIntegrationTest do
  @moduledoc """
  Comprehensive test suite for the billing/ledger integration system.

  Tests the complete credit-based billing workflow including:
  - Credit balance management
  - Atomic credit consumption
  - Payment processing via webhooks
  - Quota enforcement
  - Plan management
  """
  use Sparkline.DataCase

  alias Sparkline.Billing.{LedgerIntegration, CreditLedgerRepository}
  alias Sparkline.Auth.User
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Repo

  setup do
    # Create and insert a test user first (unique email per test)
    unique_id = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)

    user_attrs = %{
      email: "test-#{unique_id}@example.com",
      password: "Password123!",
      confirmed_at: ~N[2023-01-01 00:00:00]
    }

    {:ok, user} =
      %User{}
      |> User.registration_changeset(user_attrs)
      |> Repo.insert()

    # Create and insert a test workspace with the proper owner FK
    workspace_attrs = %{
      name: "Test Workspace #{unique_id}",
      slug: "test-workspace-#{unique_id}",
      owner_id: user.id,
      subscription_status: "active",
      subscription_plan: "professional"
    }

    {:ok, workspace} =
      %Workspace{}
      |> Workspace.changeset(workspace_attrs)
      |> Repo.insert()

    {:ok, user: user, workspace: workspace}
  end

  describe "credit balance management" do
    test "gets zero balance for new workspace", %{workspace: workspace} do
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end

    test "credit_purchase! adds credits to workspace", %{workspace: workspace} do
      payment_id = "pay_123_#{System.unique_integer([:positive])}"
      plan_id = "starter_6"

      assert {:ok, result} =
               LedgerIntegration.credit_purchase!(
                 workspace.id,
                 plan_id,
                 payment_id,
                 provider: "dodo"
               )

      assert result.credits_added == Decimal.new(6)
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(6))
    end

    test "credit_purchase! is idempotent", %{workspace: workspace} do
      payment_id = "pay_123_idempotent_#{System.unique_integer([:positive])}"
      plan_id = "starter_6"

      # First purchase
      assert {:ok, _result} =
               LedgerIntegration.credit_purchase!(
                 workspace.id,
                 plan_id,
                 payment_id,
                 provider: "dodo"
               )

      # Second purchase with same payment_id should not double credit
      assert {:error, _changeset} =
               LedgerIntegration.credit_purchase!(
                 workspace.id,
                 plan_id,
                 payment_id,
                 provider: "dodo"
               )

      # Balance should still be 6, not 12
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(6))
    end
  end

  describe "atomic credit consumption" do
    setup %{workspace: workspace} do
      # Add credits to workspace
      LedgerIntegration.credit_purchase!(
        workspace.id,
        "starter_6",
        "setup_pay_#{System.unique_integer([:positive])}",
        provider: "test"
      )

      :ok
    end

    test "consume_credits! deducts credits successfully", %{workspace: workspace} do
      request_id = "req_123_#{System.unique_integer([:positive])}"

      assert :ok = LedgerIntegration.consume_credits!(workspace.id, request_id)

      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(5))
    end

    test "consume_credits! is idempotent", %{workspace: workspace} do
      request_id = "req_123_idempotent_#{System.unique_integer([:positive])}"

      # First consumption
      assert :ok = LedgerIntegration.consume_credits!(workspace.id, request_id)

      # Second consumption with same request_id should not double deduct
      assert :ok = LedgerIntegration.consume_credits!(workspace.id, request_id)

      # Balance should be 5, not 4
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(5))
    end

    test "consume_credits! throws exception on insufficient credits", %{workspace: workspace} do
      # Consume all credits first
      unique_base = System.unique_integer([:positive])

      for i <- 1..6 do
        LedgerIntegration.consume_credits!(workspace.id, "req_#{unique_base}_#{i}")
      end

      # Next consumption should fail
      assert_raise Sparkline.Billing.InsufficientCreditsException, fn ->
        LedgerIntegration.consume_credits!(
          workspace.id,
          "req_fail_#{System.unique_integer([:positive])}"
        )
      end

      # Balance should be zero
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end
  end

  describe "quota checking" do
    setup %{workspace: workspace} do
      # Add credits to workspace
      LedgerIntegration.credit_purchase!(
        workspace.id,
        "pro_25",
        "setup_pay_456_#{System.unique_integer([:positive])}",
        provider: "test"
      )

      :ok
    end

    test "check_quota succeeds with sufficient credits", %{workspace: workspace} do
      assert {:ok, :within_quota, details} =
               LedgerIntegration.check_quota(
                 workspace.id,
                 "analysis",
                 1
               )

      assert Decimal.equal?(details.current_balance, Decimal.new(25))
      assert Decimal.equal?(details.required, Decimal.new(1))
      assert Decimal.equal?(details.remaining, Decimal.new(24))
    end

    test "check_quota fails with insufficient credits", %{workspace: workspace} do
      assert {:error, :quota_exceeded, details} =
               LedgerIntegration.check_quota(
                 workspace.id,
                 "analysis",
                 # More than available (25)
                 30
               )

      assert Decimal.equal?(details.current_balance, Decimal.new(25))
      assert Decimal.equal?(details.required, Decimal.new(30))
      assert Decimal.equal?(details.shortfall, Decimal.new(5))
    end
  end

  describe "plan management" do
    test "get_plans returns correct plan information" do
      plans = LedgerIntegration.get_plans()

      assert Map.has_key?(plans, "starter_6")
      assert Map.has_key?(plans, "pro_25")

      starter = plans["starter_6"]
      assert starter.name == "Starter Plan"
      assert starter.price_cents == 1000
      assert starter.credits == 6

      pro = plans["pro_25"]
      assert pro.name == "Professional Plan"
      assert pro.price_cents == 3000
      assert pro.credits == 25
    end

    test "get_plan! returns specific plan" do
      plan = LedgerIntegration.get_plan!("starter_6")
      assert plan.name == "Starter Plan"
      assert plan.price_cents == 1000
      assert plan.credits == 6
    end

    test "get_plan! raises for unknown plan" do
      assert_raise ArgumentError, ~r/Unknown plan/, fn ->
        LedgerIntegration.get_plan!("nonexistent")
      end
    end
  end

  describe "usage summary" do
    setup %{workspace: workspace} do
      # Add credits and consume some
      LedgerIntegration.credit_purchase!(
        workspace.id,
        "pro_25",
        "setup_pay_789_#{System.unique_integer([:positive])}",
        provider: "test"
      )

      unique_base = System.unique_integer([:positive])
      LedgerIntegration.consume_credits!(workspace.id, "req_#{unique_base}_1")
      LedgerIntegration.consume_credits!(workspace.id, "req_#{unique_base}_2")

      :ok
    end

    test "get_usage_summary returns correct data", %{workspace: workspace} do
      assert {:ok, summary} = LedgerIntegration.get_usage_summary(workspace.id)

      assert Decimal.equal?(summary.current_balance, Decimal.new(23))
      assert Decimal.equal?(summary.recent_consumption, Decimal.new(2))
      assert Decimal.equal?(summary.recent_purchases, Decimal.new(25))
      # 1 credit + 2 debits
      assert summary.transaction_count == 3
    end
  end

  describe "refund processing" do
    setup %{workspace: workspace} do
      # Create initial purchase
      LedgerIntegration.credit_purchase!(
        workspace.id,
        "starter_6",
        "original_pay_123_#{System.unique_integer([:positive])}",
        provider: "test"
      )

      :ok
    end

    test "process_refund! adds credits back", %{workspace: workspace} do
      refund_amount = Decimal.new(3)
      reason = "Customer requested refund"

      assert {:ok, result} =
               LedgerIntegration.process_refund!(
                 workspace.id,
                 "original_pay_123_#{System.unique_integer([:positive])}",
                 refund_amount,
                 reason
               )

      assert Decimal.equal?(result.credits_refunded, Decimal.new(3))
      assert Decimal.equal?(result.new_balance, Decimal.new(9))

      # Verify balance
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(9))
    end
  end

  describe "edge cases and error handling" do
    test "handles non-existent workspace gracefully" do
      fake_workspace_id = Ecto.UUID.generate()

      assert {:ok, balance} = LedgerIntegration.get_balance(fake_workspace_id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end

    test "consumption fails with invalid workspace", %{workspace: workspace} do
      # Create workspace but don't persist it
      fake_workspace_id = Ecto.UUID.generate()

      assert_raise RuntimeError, fn ->
        LedgerIntegration.consume_credits!(
          fake_workspace_id,
          "req_invalid_#{System.unique_integer([:positive])}"
        )
      end
    end
  end

  describe "concurrent access safety" do
    setup %{workspace: workspace} do
      # Add credits to workspace
      LedgerIntegration.credit_purchase!(
        workspace.id,
        "starter_6",
        "concurrent_setup_#{System.unique_integer([:positive])}",
        provider: "test"
      )

      :ok
    end

    test "concurrent credit consumption is atomic", %{workspace: workspace} do
      # Simulate concurrent requests trying to consume the last few credits
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            try do
              unique_base = System.unique_integer([:positive])

              LedgerIntegration.consume_credits!(
                workspace.id,
                "concurrent_req_#{unique_base}_#{i}"
              )

              :success
            rescue
              Sparkline.Billing.InsufficientCreditsException ->
                :insufficient_credits
            end
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Count successful consumptions
      successful_count = Enum.count(results, &(&1 == :success))
      failed_count = Enum.count(results, &(&1 == :insufficient_credits))

      # Should have exactly 6 successes (all available credits) and 4 failures
      assert successful_count == 6
      assert failed_count == 4

      # Final balance should be zero
      assert {:ok, balance} = LedgerIntegration.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end
  end
end
