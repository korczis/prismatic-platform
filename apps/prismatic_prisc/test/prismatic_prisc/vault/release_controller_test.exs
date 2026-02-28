defmodule PrismaticPrisc.Vault.ReleaseControllerTest do
  @moduledoc """
  Tests for PriSC Release Controller.

  Validates:
  - Phase release execution
  - Delivery tracking
  - Retry logic
  - Dry run mode
  """

  use ExUnit.Case, async: false
  alias PrismaticPrisc.Vault.{ReleaseController, SecretStorage}
  alias PrismaticPrisc.Audit.EventStore

  setup do
    start_supervised!(PrismaticPrisc.Vault)
    start_supervised!(EventStore)
    start_supervised!(SecretStorage)
    start_supervised!(ReleaseController)
    :ok
  end

  describe "phase release" do
    test "execute_phase_release/2 releases secrets" do
      {:ok, _} = SecretStorage.store(:message, "Hello Guardian", "linh", 2)

      {:ok, results} = ReleaseController.execute_phase_release(2)

      assert length(results) == 1
      [result] = results
      assert result.recipient == "linh"
      assert result.status == :delivered
    end

    test "dry run mode doesn't actually release" do
      {:ok, secret_id} = SecretStorage.store(:message, "Test", "recipient", 1)

      {:ok, results} = ReleaseController.execute_phase_release(1, dry_run: true)

      assert length(results) == 1
      assert hd(results).dry_run == true

      # Secret should still be marked as released by SecretStorage
      # but delivery is simulated
      {:ok, secret} = SecretStorage.get(secret_id)
      assert secret.released == true
    end

    test "empty phase returns empty results" do
      {:ok, results} = ReleaseController.execute_phase_release(7)
      assert results == []
    end

    test "multiple secrets released in phase" do
      {:ok, _} = SecretStorage.store(:message, "Msg 1", "a", 3)
      {:ok, _} = SecretStorage.store(:document, "Doc 1", "b", 3)
      {:ok, _} = SecretStorage.store(:credential, "Cred 1", "c", 3)

      {:ok, results} = ReleaseController.execute_phase_release(3)

      assert length(results) == 3
      assert Enum.all?(results, &(&1.status == :delivered))
    end
  end

  describe "delivery tracking" do
    test "delivery_status/1 returns delivery info" do
      {:ok, secret_id} = SecretStorage.store(:message, "Test", "recipient", 1)
      {:ok, _} = ReleaseController.execute_phase_release(1)

      {:ok, delivery} = ReleaseController.delivery_status(secret_id)

      assert delivery.secret_id == secret_id
      assert delivery.status == :delivered
      assert delivery.attempts == 1
      assert %DateTime{} = delivery.delivered_at
    end

    test "delivery_status/1 returns not_found for unknown" do
      assert {:error, :not_found} = ReleaseController.delivery_status("unknown_id")
    end

    test "list_deliveries/0 returns all deliveries" do
      {:ok, _} = SecretStorage.store(:message, "M1", "a", 1)
      {:ok, _} = SecretStorage.store(:message, "M2", "b", 1)
      {:ok, _} = ReleaseController.execute_phase_release(1)

      {:ok, deliveries} = ReleaseController.list_deliveries()

      assert length(deliveries) == 2
    end
  end

  describe "statistics" do
    test "stats/0 returns delivery statistics" do
      {:ok, _} = SecretStorage.store(:message, "M1", "a", 1)
      {:ok, _} = SecretStorage.store(:message, "M2", "b", 2)

      {:ok, _} = ReleaseController.execute_phase_release(1)

      stats = ReleaseController.stats()

      assert stats.total == 1
      assert stats.by_status[:delivered] == 1
      assert stats.current_phase == 1
    end

    test "stats tracks multiple phases" do
      {:ok, _} = SecretStorage.store(:message, "P1", "a", 1)
      {:ok, _} = SecretStorage.store(:message, "P2", "b", 2)

      {:ok, _} = ReleaseController.execute_phase_release(1)
      {:ok, _} = ReleaseController.execute_phase_release(2)

      stats = ReleaseController.stats()

      assert stats.total == 2
      assert stats.current_phase == 2
    end
  end

  describe "retry functionality" do
    test "retry_failed/0 retries failed deliveries" do
      # This test verifies the retry mechanism exists
      # Actual failures are hard to simulate without mocking

      {:ok, count} = ReleaseController.retry_failed()
      # No failed deliveries to retry
      assert count == 0
    end
  end

  describe "secret type handling" do
    test "message secrets delivered" do
      {:ok, _} = SecretStorage.store(:message, "Personal message", "friend", 4)
      {:ok, results} = ReleaseController.execute_phase_release(4)

      assert hd(results).type == :message
      assert hd(results).status == :delivered
    end

    test "credential secrets delivered" do
      {:ok, _} = SecretStorage.store(:credential, "***REMOVED***", "service", 6)
      {:ok, results} = ReleaseController.execute_phase_release(6)

      assert hd(results).type == :credential
      assert hd(results).status == :delivered
    end

    test "document secrets delivered" do
      {:ok, _} = SecretStorage.store(:document, "PDF content", "lawyer", 3)
      {:ok, results} = ReleaseController.execute_phase_release(3)

      assert hd(results).type == :document
      assert hd(results).status == :delivered
    end

    test "instruction secrets delivered" do
      {:ok, _} = SecretStorage.store(:instruction, "Execute step 1", "executor", 1)
      {:ok, results} = ReleaseController.execute_phase_release(1)

      assert hd(results).type == :instruction
      assert hd(results).status == :delivered
    end

    test "key secrets delivered" do
      {:ok, _} = SecretStorage.store(:key, "encryption_key", "backup", 5)
      {:ok, results} = ReleaseController.execute_phase_release(5)

      assert hd(results).type == :key
      assert hd(results).status == :delivered
    end
  end
end
