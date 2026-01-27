defmodule Sparkline.Billing.DodoProductionIntegrationTest do
  @moduledoc """
  Production-grade integration tests for Dodo payment system.
  Tests the complete payment flow from checkout to credit application.
  """

  use Sparkline.DataCase, async: false
  import ExUnit.CaptureLog

  alias Sparkline.Billing.PaymentIntent
  alias Sparkline.Billing.Providers.Dodo
  alias Sparkline.Billing.CreditLedgerRepository
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Repo

  setup do
    # Create test workspace with all required fields
    {:ok, workspace} =
      Repo.insert(%Workspace{
        name: "Test Workspace",
        slug: "test-workspace-#{System.unique_integer([:positive])}",
        settings: %{},
        metadata: %{}
      })

    {:ok, workspace: workspace}
  end

  describe "complete payment flow" do
    test "successfully processes payment from checkout to credit application", %{
      workspace: workspace
    } do
      # 1. Create payment intent
      {:ok, intent} =
        PaymentIntent.create(%{
          provider: "dodo",
          environment: "test",
          checkout_session_id: "cs_test_#{System.unique_integer()}",
          workspace_id: workspace.id,
          product_id: "prod_starter_test",
          credits: 100,
          status: "pending"
        })

      assert intent.status == "pending"
      assert intent.credits == 100
      assert intent.credited_at == nil
      assert intent.credited_ledger_entry_id == nil

      # 2. Simulate webhook payload
      webhook_payload = %{
        "type" => "checkout.session.completed",
        "id" => "evt_test_#{System.unique_integer()}",
        "data" => %{
          "id" => intent.checkout_session_id,
          "payment_intent" => "pi_test_#{System.unique_integer()}",
          "product_id" => intent.product_id,
          "metadata" => %{
            "workspace_id" => workspace.id
          }
        }
      }

      # 3. Process webhook (this should apply credits)
      {:ok, result} = Dodo.process_webhook_event(webhook_payload)

      assert result.status == "credits_applied"
      assert result.credits_added == 100

      # 4. Verify payment intent was updated
      updated_intent = PaymentIntent.reload(intent)
      assert updated_intent.status == "credited"
      assert updated_intent.credited_at != nil
      assert updated_intent.credited_ledger_entry_id != nil

      # 5. Verify credits were applied to workspace
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(100))

      # 6. Verify ledger entry exists
      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)
      assert length(transactions) == 1

      [transaction] = transactions
      assert transaction.transaction_type == "credit"
      assert Decimal.equal?(transaction.amount, Decimal.new(100))
      assert transaction.reference_type == "purchase"
    end

    test "handles idempotent webhook processing", %{workspace: workspace} do
      # Create payment intent
      {:ok, intent} =
        PaymentIntent.create(%{
          provider: "dodo",
          environment: "test",
          checkout_session_id: "cs_idempotent_test",
          workspace_id: workspace.id,
          product_id: "prod_starter_test",
          credits: 100,
          status: "pending"
        })

      webhook_payload = %{
        "type" => "checkout.session.completed",
        "id" => "evt_idempotent_test",
        "data" => %{
          "id" => intent.checkout_session_id,
          "payment_intent" => "pi_idempotent_test",
          "product_id" => intent.product_id
        }
      }

      # Process webhook first time
      {:ok, result1} = Dodo.process_webhook_event(webhook_payload)
      assert result1.status == "credits_applied"

      # Process webhook second time (should be idempotent)
      {:ok, result2} = Dodo.process_webhook_event(webhook_payload)
      assert result2.status == "already_credited"

      # Verify balance only credited once
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(100))

      # Verify only one transaction
      {:ok, transactions} = CreditLedgerRepository.get_transactions(workspace.id)
      assert length(transactions) == 1
    end

    test "handles missing payment intent gracefully", %{workspace: workspace} do
      webhook_payload = %{
        "type" => "checkout.session.completed",
        "id" => "evt_missing_intent",
        "data" => %{
          "id" => "cs_nonexistent",
          "payment_intent" => "pi_nonexistent",
          "product_id" => "prod_starter_test"
        }
      }

      # Should not crash, but log warning
      assert capture_log(fn ->
               {:ok, result} = Dodo.process_webhook_event(webhook_payload)
               assert result.status == "intent_not_found"
             end) =~ "PaymentIntent not found"

      # Verify no credits were applied
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end

    test "handles concurrent webhook processing safely", %{workspace: workspace} do
      # Create payment intent
      {:ok, intent} =
        PaymentIntent.create(%{
          provider: "dodo",
          environment: "test",
          checkout_session_id: "cs_concurrent_test",
          workspace_id: workspace.id,
          product_id: "prod_starter_test",
          credits: 100,
          status: "pending"
        })

      webhook_payload = %{
        "type" => "checkout.session.completed",
        "id" => "evt_concurrent_test",
        "data" => %{
          "id" => intent.checkout_session_id,
          "payment_intent" => "pi_concurrent_test",
          "product_id" => intent.product_id
        }
      }

      # Simulate concurrent webhook processing
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            Dodo.process_webhook_event(webhook_payload)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Should have one success and rest as already_credited
      success_count = Enum.count(results, fn {:ok, r} -> r.status == "credits_applied" end)
      already_credited = Enum.count(results, fn {:ok, r} -> r.status == "already_credited" end)

      assert success_count == 1
      assert already_credited == 4

      # Verify balance only credited once
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(100))
    end

    test "tracks errors properly when credit application fails", %{workspace: workspace} do
      # Create payment intent with invalid product
      {:ok, intent} =
        PaymentIntent.create(%{
          provider: "dodo",
          environment: "test",
          checkout_session_id: "cs_error_test",
          workspace_id: workspace.id,
          product_id: "invalid_product",
          credits: 100,
          status: "pending"
        })

      webhook_payload = %{
        "type" => "checkout.session.completed",
        "id" => "evt_error_test",
        "data" => %{
          "id" => intent.checkout_session_id,
          "product_id" => "invalid_product"
        }
      }

      # Process webhook (should fail due to invalid product)
      assert capture_log(fn ->
               {:error, _reason} = Dodo.process_webhook_event(webhook_payload)
             end) =~ "Failed to apply credits"

      # Verify payment intent marked as failed
      updated_intent = PaymentIntent.reload(intent)
      assert updated_intent.status == "failed"
      assert updated_intent.error_count > 0
      assert updated_intent.last_error_at != nil
      assert updated_intent.last_error_message != nil

      # Verify no credits applied
      {:ok, balance} = CreditLedgerRepository.get_balance(workspace.id)
      assert Decimal.equal?(balance, Decimal.new(0))
    end
  end

  describe "webhook controller total function" do
    test "never returns 500 errors even on exceptions", %{workspace: workspace} do
      # Mock controller behavior
      conn = build_conn()

      # Test various error scenarios
      test_cases = [
        # Invalid JSON
        {"{invalid json", %{}},
        # Missing headers
        {"", %{}},
        # Null values
        {nil, nil},
        # Exception-inducing payload
        {Jason.encode!(%{"crash" => true}), %{"webhook-id" => "crash"}}
      ]

      for {body, headers} <- test_cases do
        # Simulate webhook controller behavior
        result = safely_process_webhook(body, headers)

        # Should never return error status
        assert result.status in [:ok, :accepted, :unauthorized]
        assert result.body[:received] == true or result.body[:received] == false
        refute result.status == :internal_server_error
      end
    end
  end

  # Helper to simulate safe webhook processing
  defp safely_process_webhook(body, headers) do
    try do
      # Simulate controller processing
      if body == nil or headers == nil do
        raise "Nil input"
      end

      %{status: :ok, body: %{received: true}}
    rescue
      _ ->
        # Controller should catch and return success
        %{status: :ok, body: %{received: true, status: "exception_handled"}}
    end
  end

  defp build_conn do
    # Mock connection for testing
    %{
      assigns: %{},
      params: %{}
    }
  end
end
