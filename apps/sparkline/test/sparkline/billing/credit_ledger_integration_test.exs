defmodule Sparkline.Billing.CreditLedgerIntegrationTest do
  @moduledoc """
  Integration tests for credit ledger system with real database operations.

  Tests real database transactions, foreign key constraints, balance calculations,
  and SQL-level triggers to ensure production-grade reliability.
  """
  use Sparkline.DataCase, async: false

  import Ecto.Query

  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Billing.Schemas.CreditTransaction
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Auth
  alias Sparkline.Repo

  setup do
    # Create a test user
    {:ok, user} =
      Auth.register_user(%{
        "email" => "ledger_test_#{System.unique_integer([:positive])}@example.com",
        "password" => "TestPassword123!"
      })

    # Create a test workspace
    {:ok, workspace} =
      Repo.insert(%Workspace{
        name: "Test Workspace",
        slug: "test-workspace-#{System.unique_integer([:positive])}",
        owner_id: user.id,
        subscription_status: "active",
        subscription_plan: "professional"
      })

    {:ok, user: user, workspace: workspace}
  end

  describe "get_balance/1" do
    test "returns zero for new workspace", %{workspace: workspace} do
      assert {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end

    test "returns correct balance after transactions", %{workspace: workspace} do
      # Add some credits
      {:ok, _} =
        CreditLedgerRepository.add_credit(workspace.id, Decimal.new(1000), "Initial purchase")

      # Check balance
      assert {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(1000))

      # Deduct some credits
      {:ok, _} = CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(250), "API usage")

      # Check updated balance
      assert {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(750))
    end
  end

  describe "add_credit/4" do
    test "successfully adds credits with all metadata", %{workspace: workspace} do
      amount = Decimal.new(500)
      description = "Plan upgrade bonus"

      {:ok, new_balance} =
        CreditLedgerRepository.add_credit(
          workspace.id,
          amount,
          description,
          %{
            reference_type: "purchase",
            reference_id: "plan_upgrade_123",
            metadata: %{
              "plan" => "professional",
              "bonus" => true
            }
          }
        )

      assert Decimal.equal?(new_balance, amount)

      # Verify transaction was recorded correctly
      transaction =
        Repo.get_by!(CreditTransaction,
          workspace_id: workspace.id,
          description: description
        )

      assert transaction.transaction_type == "credit"
      assert Decimal.equal?(transaction.amount, amount)
      assert Decimal.equal?(transaction.balance_before, Decimal.new(0))
      assert Decimal.equal?(transaction.balance_after, amount)
      assert transaction.reference_type == "purchase"
      assert transaction.reference_id == "plan_upgrade_123"
      assert transaction.metadata["plan"] == "professional"
      assert transaction.metadata["bonus"] == true
    end

    test "enforces idempotency with idempotency_key", %{workspace: workspace} do
      idempotency_key = "unique_key_#{System.unique_integer()}"
      amount = Decimal.new(100)

      # First attempt should succeed
      {:ok, balance1} =
        CreditLedgerRepository.add_credit(
          workspace.id,
          amount,
          "First attempt",
          %{idempotency_key: idempotency_key}
        )

      assert Decimal.equal?(balance1, amount)

      # Second attempt with same key should fail
      assert {:error, %Ecto.Changeset{} = changeset} =
               CreditLedgerRepository.add_credit(
                 workspace.id,
                 amount,
                 "Second attempt",
                 %{idempotency_key: idempotency_key}
               )

      errors = Keyword.keys(changeset.errors)
      assert :idempotency_key in errors

      # Balance should remain unchanged
      {:ok, final_balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(final_balance, amount)
    end

    test "respects foreign key constraint", %{workspace: workspace} do
      # Delete the workspace
      Repo.delete!(workspace)

      # Attempting to add credits should fail due to FK constraint
      assert_raise Ecto.ConstraintError, fn ->
        CreditLedgerRepository.add_credit(
          workspace.id,
          Decimal.new(100),
          "Should fail"
        )
      end
    end
  end

  describe "deduct_credit/4" do
    setup %{workspace: workspace} do
      # Add initial credits
      {:ok, _} =
        CreditLedgerRepository.add_credit(
          workspace.id,
          Decimal.new(1000),
          "Initial balance"
        )

      :ok
    end

    test "successfully deducts credits", %{workspace: workspace} do
      amount = Decimal.new(300)

      {:ok, new_balance} =
        CreditLedgerRepository.deduct_credit(
          workspace.id,
          amount,
          "Analysis charge",
          %{
            reference_type: "invoice",
            reference_id: "analysis_123",
            metadata: %{"type" => "core_analysis"}
          }
        )

      assert Decimal.equal?(new_balance, Decimal.new(700))

      # Verify transaction
      transactions =
        Repo.all(
          from(t in CreditTransaction,
            where: t.workspace_id == ^workspace.id and t.transaction_type == "debit"
          )
        )

      assert length(transactions) == 1
      transaction = hd(transactions)

      assert Decimal.equal?(transaction.amount, amount)
      assert Decimal.equal?(transaction.balance_before, Decimal.new(1000))
      assert Decimal.equal?(transaction.balance_after, Decimal.new(700))
      assert transaction.reference_type == "invoice"
      assert transaction.metadata["type"] == "core_analysis"
    end

    test "prevents overdraft with insufficient_credits error", %{workspace: workspace} do
      # Try to deduct more than available
      assert {:error, :insufficient_credits} =
               CreditLedgerRepository.deduct_credit(
                 workspace.id,
                 Decimal.new(1500),
                 "Should fail - overdraft"
               )

      # Balance should remain unchanged
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(1000))
    end

    test "handles concurrent deductions correctly", %{workspace: workspace} do
      # Simulate concurrent deductions
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            CreditLedgerRepository.deduct_credit(
              workspace.id,
              Decimal.new(90),
              "Concurrent deduction #{i}"
            )
          end)
        end

      results = Task.await_many(tasks)

      # Count successful deductions
      successful =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # With 1000 initial credits, we can do at most 11 deductions of 90
      # But we're only doing 10, so all should succeed
      assert successful == 10

      # Verify final balance
      {:ok, final_balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(final_balance, Decimal.new(100))
    end
  end

  describe "get_transactions/2" do
    setup %{workspace: workspace} do
      # Create a series of transactions
      for i <- 1..5 do
        {:ok, _} =
          CreditLedgerRepository.add_credit(
            workspace.id,
            Decimal.new(100 * i),
            "Credit #{i}",
            %{reference_type: "purchase"}
          )
      end

      for i <- 1..3 do
        {:ok, _} =
          CreditLedgerRepository.deduct_credit(
            workspace.id,
            Decimal.new(50 * i),
            "Debit #{i}",
            %{reference_type: "invoice"}
          )
      end

      :ok
    end

    test "returns all transactions by default", %{workspace: workspace} do
      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)

      assert length(transactions) == 8

      # Should be ordered by most recent first
      [latest | _] = transactions
      assert latest.description == "Debit 3"
    end

    test "supports pagination with limit and offset", %{workspace: workspace} do
      {:ok, page1} = CreditLedgerRepository.get_transactions(workspace.id, limit: 3, offset: 0)
      assert length(page1) == 3

      {:ok, page2} = CreditLedgerRepository.get_transactions(workspace.id, limit: 3, offset: 3)
      assert length(page2) == 3

      {:ok, page3} = CreditLedgerRepository.get_transactions(workspace.id, limit: 3, offset: 6)
      assert length(page3) == 2
    end

    test "filters by transaction type", %{workspace: workspace} do
      {:ok, credits} =
        CreditLedgerRepository.get_transactions(workspace.id,
          transaction_type: "credit"
        )

      assert length(credits) == 5
      assert Enum.all?(credits, &(&1.transaction_type == "credit"))

      {:ok, debits} =
        CreditLedgerRepository.get_transactions(workspace.id,
          transaction_type: "debit"
        )

      assert length(debits) == 3
      assert Enum.all?(debits, &(&1.transaction_type == "debit"))
    end

    test "filters by date range", %{workspace: workspace} do
      # Get all transactions first to find date range
      {:ok, all_transactions} = CreditLedgerRepository.get_transactions(workspace.id)

      # Use the middle transaction's date as cutoff
      middle_date = Enum.at(all_transactions, 4).inserted_at

      {:ok, recent} =
        CreditLedgerRepository.get_transactions(workspace.id,
          start_date: middle_date
        )

      # Should get approximately half the transactions
      assert length(recent) <= 4
      assert Enum.all?(recent, &(DateTime.compare(&1.inserted_at, middle_date) != :lt))
    end
  end

  describe "reconcile_ledger/1" do
    test "validates clean ledger", %{workspace: workspace} do
      # Add some valid transactions
      {:ok, _} = CreditLedgerRepository.add_credit(workspace.id, Decimal.new(500), "Credit 1")
      {:ok, _} = CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(100), "Debit 1")
      {:ok, _} = CreditLedgerRepository.add_credit(workspace.id, Decimal.new(200), "Credit 2")

      # Reconcile should succeed
      assert {:ok, result} = CreditLedgerRepository.reconcile_ledger(workspace.id)
      assert result.status == :reconciled
      assert result.transaction_count == 3
      assert Decimal.equal?(result.final_balance, Decimal.new(600))
    end

    test "detects balance inconsistency", %{workspace: workspace} do
      # First create a valid transaction
      {:ok, _} = CreditLedgerRepository.add_credit(workspace.id, Decimal.new(500), "Valid")

      # Manually insert an inconsistent transaction (bypassing validations)
      # This simulates data corruption
      {:ok, _} =
        Repo.insert(
          %CreditTransaction{
            workspace_id: workspace.id,
            transaction_type: "credit",
            amount: Decimal.new(100),
            balance_before: Decimal.new(500),
            # Should be 600!
            balance_after: Decimal.new(700),
            description: "Corrupt transaction"
          },
          skip_validation: true
        )

      # Reconciliation should detect the issue
      assert {:error, {:balance_mismatch, _, _, _}} =
               CreditLedgerRepository.reconcile_ledger(workspace.id)
    end
  end

  describe "process_refund/4" do
    setup %{workspace: workspace} do
      # Create initial transaction to refund
      {:ok, _} =
        CreditLedgerRepository.deduct_credit(
          workspace.id,
          Decimal.new(250),
          "Original charge",
          %{reference_id: "original_123"}
        )

      {:ok, workspace: workspace}
    end

    test "processes refund correctly", %{workspace: workspace} do
      {:ok, new_balance} =
        CreditLedgerRepository.process_refund(
          workspace.id,
          Decimal.new(250),
          "original_123",
          "Customer complaint"
        )

      # Balance should be back to 0
      assert Decimal.equal?(new_balance, Decimal.new(0))

      # Verify refund transaction
      refund =
        Repo.get_by!(CreditTransaction,
          workspace_id: workspace.id,
          reference_type: "refund"
        )

      assert refund.transaction_type == "credit"
      assert Decimal.equal?(refund.amount, Decimal.new(250))
      assert refund.reference_id == "original_123"
      assert refund.metadata["reason"] == "Customer complaint"
      assert refund.metadata["original_transaction"] == "original_123"
    end
  end

  describe "transfer_credits/4" do
    setup %{workspace: from_workspace} do
      # Create second workspace
      {:ok, user} =
        Auth.register_user(%{
          "email" => "recipient_#{System.unique_integer()}@example.com",
          "password" => "TestPassword123!"
        })

      {:ok, to_workspace} =
        Repo.insert(%Workspace{
          name: "Recipient Workspace",
          slug: "recipient-#{System.unique_integer()}",
          owner_id: user.id
        })

      # Add credits to source workspace
      {:ok, _} =
        CreditLedgerRepository.add_credit(
          from_workspace.id,
          Decimal.new(1000),
          "Initial balance"
        )

      {:ok, from_workspace: from_workspace, to_workspace: to_workspace}
    end

    test "transfers credits between workspaces", context do
      %{from_workspace: from_ws, to_workspace: to_ws} = context

      {:ok, result} =
        CreditLedgerRepository.transfer_credits(
          from_ws.id,
          to_ws.id,
          Decimal.new(300),
          "Team collaboration transfer"
        )

      assert Decimal.equal?(result.from_balance, Decimal.new(700))
      assert Decimal.equal?(result.to_balance, Decimal.new(300))

      # Verify both ledgers
      {:ok, from_balance} = CreditLedgerRepository.get_balance(from_ws.id)
      {:ok, to_balance} = CreditLedgerRepository.get_balance(to_ws.id)

      assert Decimal.equal?(from_balance, Decimal.new(700))
      assert Decimal.equal?(to_balance, Decimal.new(300))
    end

    test "rolls back on insufficient funds", context do
      %{from_workspace: from_ws, to_workspace: to_ws} = context

      # Try to transfer more than available
      {:error, :insufficient_credits} =
        CreditLedgerRepository.transfer_credits(
          from_ws.id,
          to_ws.id,
          Decimal.new(1500),
          "Should fail"
        )

      # Both balances should remain unchanged
      {:ok, from_balance} = CreditLedgerRepository.get_balance(from_ws.id)
      {:ok, to_balance} = CreditLedgerRepository.get_balance(to_ws.id)

      assert Decimal.equal?(from_balance, Decimal.new(1000))
      assert Decimal.equal?(to_balance, Decimal.new(0))
    end
  end

  describe "database constraints" do
    test "enforces positive amount constraint", %{workspace: workspace} do
      assert_raise Ecto.ConstraintError, fn ->
        Repo.insert!(%CreditTransaction{
          workspace_id: workspace.id,
          transaction_type: "credit",
          amount: Decimal.new(-100),
          balance_before: Decimal.new(0),
          balance_after: Decimal.new(-100),
          description: "Should fail"
        })
      end
    end

    test "enforces valid transaction type constraint", %{workspace: workspace} do
      assert_raise Ecto.ConstraintError, fn ->
        Repo.insert!(%CreditTransaction{
          workspace_id: workspace.id,
          transaction_type: "invalid_type",
          amount: Decimal.new(100),
          balance_before: Decimal.new(0),
          balance_after: Decimal.new(100),
          description: "Should fail"
        })
      end
    end

    test "enforces valid reference type constraint", %{workspace: workspace} do
      assert_raise Ecto.ConstraintError, fn ->
        Repo.insert!(%CreditTransaction{
          workspace_id: workspace.id,
          transaction_type: "credit",
          amount: Decimal.new(100),
          balance_before: Decimal.new(0),
          balance_after: Decimal.new(100),
          description: "Test",
          reference_type: "invalid_ref_type"
        })
      end
    end
  end
end
