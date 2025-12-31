defmodule Sparkline.Billing.CreditLedgerRepositoryTest do
  # Not async due to transaction locks
  use Sparkline.DataCase, async: false

  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Workspace.Workspace, as: WorkspaceSchema

  describe "get_balance/1" do
    test "returns zero for new workspace" do
      workspace = insert(:workspace)
      assert {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end

    test "returns current balance after transactions" do
      workspace = insert(:workspace)

      {:ok, _} =
        CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Initial credit")

      {:ok, _} =
        CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(30), "Usage charge")

      assert {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(70))
    end

    test "meets performance target (<5ms)" do
      workspace = insert(:workspace)
      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Test")

      {time, _result} =
        :timer.tc(fn ->
          CreditLedgerRepository.get_balance(workspace.id)
        end)

      assert time < 5000, "Query took #{time}μs, expected <5000μs (5ms)"
    end
  end

  describe "add_credit/4" do
    test "increases balance correctly" do
      workspace = insert(:workspace)

      assert {:ok, balance1} =
               CreditLedgerRepository.add_credit(workspace.id, Decimal.new(50), "First credit")

      assert Decimal.equal?(balance1, Decimal.new(50))

      assert {:ok, balance2} =
               CreditLedgerRepository.add_credit(workspace.id, Decimal.new(25), "Second credit")

      assert Decimal.equal?(balance2, Decimal.new(75))
    end

    test "stores metadata and reference information" do
      workspace = insert(:workspace)
      metadata = %{payment_method: "card", invoice_id: "inv_123"}

      {:ok, _} =
        CreditLedgerRepository.add_credit(
          workspace.id,
          Decimal.new(100),
          "Payment received",
          %{
            reference_type: "purchase",
            reference_id: "pay_123",
            metadata: metadata
          }
        )

      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)
      transaction = hd(transactions)

      assert transaction.reference_type == "purchase"
      assert transaction.reference_id == "pay_123"
      assert transaction.metadata == metadata
    end

    test "handles idempotency key" do
      workspace = insert(:workspace)
      idempotency_key = "unique_key_123"

      # First attempt succeeds
      assert {:ok, _} =
               CreditLedgerRepository.add_credit(
                 workspace.id,
                 Decimal.new(100),
                 "Payment",
                 %{idempotency_key: idempotency_key}
               )

      # Second attempt with same key fails
      assert {:error, _} =
               CreditLedgerRepository.add_credit(
                 workspace.id,
                 Decimal.new(100),
                 "Payment",
                 %{idempotency_key: idempotency_key}
               )
    end
  end

  describe "deduct_credit/4" do
    test "decreases balance correctly" do
      workspace = insert(:workspace)
      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Initial")

      assert {:ok, balance} =
               CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(30), "Usage")

      assert Decimal.equal?(balance, Decimal.new(70))
    end

    test "returns error for insufficient credits" do
      workspace = insert(:workspace)
      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(10), "Initial")

      assert {:error, :insufficient_credits} =
               CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(20), "Usage")
    end

    test "meets performance target (<10ms)" do
      workspace = insert(:workspace)
      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(1000), "Initial")

      {time, _result} =
        :timer.tc(fn ->
          CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(10), "Usage")
        end)

      assert time < 10000, "Query took #{time}μs, expected <10000μs (10ms)"
    end
  end

  describe "get_transactions/2" do
    test "returns transaction history" do
      workspace = insert(:workspace)

      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Credit 1")
      CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(30), "Debit 1")
      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(50), "Credit 2")

      assert {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)
      assert length(transactions) == 3
    end

    test "supports pagination" do
      workspace = insert(:workspace)

      for i <- 1..5 do
        CreditLedgerRepository.add_credit(workspace.id, Decimal.new(i * 10), "Credit #{i}")
      end

      assert {:ok, page1} =
               CreditLedgerRepository.get_transactions(workspace.id, limit: 2, offset: 0)

      assert {:ok, page2} =
               CreditLedgerRepository.get_transactions(workspace.id, limit: 2, offset: 2)

      assert length(page1) == 2
      assert length(page2) == 2
    end

    test "filters by transaction type" do
      workspace = insert(:workspace)

      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Credit")
      CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(30), "Debit")

      assert {:ok, credits} =
               CreditLedgerRepository.get_transactions(workspace.id, transaction_type: "credit")

      assert {:ok, debits} =
               CreditLedgerRepository.get_transactions(workspace.id, transaction_type: "debit")

      assert length(credits) == 1
      assert length(debits) == 1
    end
  end

  describe "reconcile_ledger/1" do
    test "validates transaction chain integrity" do
      workspace = insert(:workspace)

      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Credit 1")
      CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(30), "Debit 1")
      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(50), "Credit 2")

      assert {:ok, result} = CreditLedgerRepository.reconcile_ledger(workspace.id)
      assert result.status == :reconciled
      assert result.transaction_count == 3
      assert Decimal.equal?(result.final_balance, Decimal.new(120))
    end

    test "meets performance target (<50ms)" do
      workspace = insert(:workspace)

      # Create 20 transactions
      for i <- 1..20 do
        CreditLedgerRepository.add_credit(workspace.id, Decimal.new(i), "Transaction #{i}")
      end

      {time, _result} =
        :timer.tc(fn ->
          CreditLedgerRepository.reconcile_ledger(workspace.id)
        end)

      assert time < 50000, "Query took #{time}μs, expected <50000μs (50ms)"
    end
  end

  describe "process_refund/4" do
    test "processes refund by adding credits back" do
      workspace = insert(:workspace)
      original_tx_id = "tx_original"

      CreditLedgerRepository.add_credit(workspace.id, Decimal.new(100), "Initial")

      CreditLedgerRepository.deduct_credit(workspace.id, Decimal.new(50), "Charge", %{
        reference_id: original_tx_id
      })

      assert {:ok, balance} =
               CreditLedgerRepository.process_refund(
                 workspace.id,
                 Decimal.new(50),
                 original_tx_id,
                 "Customer request"
               )

      assert Decimal.equal?(balance, Decimal.new(100))

      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)
      refund = Enum.find(transactions, &(&1.reference_type == "refund"))

      assert refund.reference_id == original_tx_id
      assert refund.metadata["reason"] == "Customer request"
    end
  end

  describe "transfer_credits/4" do
    test "transfers credits between workspaces atomically" do
      from_workspace = insert(:workspace)
      to_workspace = insert(:workspace)

      CreditLedgerRepository.add_credit(from_workspace.id, Decimal.new(100), "Initial")

      assert {:ok, result} =
               CreditLedgerRepository.transfer_credits(
                 from_workspace.id,
                 to_workspace.id,
                 Decimal.new(40),
                 "Account migration"
               )

      assert Decimal.equal?(result.from_balance, Decimal.new(60))
      assert Decimal.equal?(result.to_balance, Decimal.new(40))
    end

    test "rollback on insufficient credits" do
      from_workspace = insert(:workspace)
      to_workspace = insert(:workspace)

      CreditLedgerRepository.add_credit(from_workspace.id, Decimal.new(10), "Initial")

      assert {:error, :insufficient_credits} =
               CreditLedgerRepository.transfer_credits(
                 from_workspace.id,
                 to_workspace.id,
                 Decimal.new(20),
                 "Transfer"
               )

      # Verify no changes were made
      {:ok, from_balance} = CreditLedgerRepository.get_balance(from_workspace.id)
      {:ok, to_balance} = CreditLedgerRepository.get_balance(to_workspace.id)

      assert Decimal.equal?(from_balance, Decimal.new(10))
      assert Decimal.equal?(to_balance, Decimal.new(0))
    end
  end

  # Helper functions
  defp insert(:workspace) do
    import Sparkline.Factory, except: [insert: 1]
    Sparkline.Factory.insert(:workspace)
  end
end
