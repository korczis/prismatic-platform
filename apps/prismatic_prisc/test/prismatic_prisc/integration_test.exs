defmodule PrismaticPrisc.IntegrationTest do
  @moduledoc """
  Integration tests for PriSC system.

  Tests complete workflows across multiple components.
  """

  use ExUnit.Case, async: false

  alias PrismaticPrisc.StateMachine
  alias PrismaticPrisc.Guardian.Council
  alias PrismaticPrisc.Vault.{SecretStorage, ReleaseController}
  alias PrismaticPrisc.Audit.EventStore

  setup do
    # Start all services
    start_supervised!(PrismaticPrisc.Vault)
    start_supervised!(EventStore)
    start_supervised!(SecretStorage)
    start_supervised!(ReleaseController)
    start_supervised!(Council)
    start_supervised!({StateMachine, autostart: false})

    :ok
  end

  describe "complete lifecycle" do
    test "system starts in alive state with healthy components" do
      state = StateMachine.get_state()
      assert state == :alive

      assert {:ok, :verified} = SecretStorage.verify_integrity()
      assert :ok = EventStore.verify_integrity()
    end

    test "heartbeat maintains alive state" do
      heartbeat = %{
        type: :git_commit,
        timestamp: DateTime.utc_now(),
        signature: "commit_sig",
        payload: %{commit_hash: "abc123"}
      }

      {:ok, :alive} = StateMachine.submit_heartbeat(heartbeat)
      state = StateMachine.get_state()
      assert state == :alive
    end
  end

  describe "guardian intervention workflow" do
    test "guardian can pause system" do
      {:ok, :paused} = Council.request_pause(:linh, "Security review")

      assert StateMachine.paused?() == true
    end
  end

  describe "secret management workflow" do
    test "secrets stored, released by phase" do
      # Store secrets for different phases
      {:ok, _} = SecretStorage.store(:message, "Phase 1 executor", "executor", 1)
      {:ok, _} = SecretStorage.store(:message, "Phase 2 guardian", "linh", 2)
      {:ok, _} = SecretStorage.store(:document, "Phase 3 family", "family", 3)

      # Verify storage
      stats = SecretStorage.stats()
      assert stats.total == 3
      assert stats.pending == 3

      # Release phase 1
      {:ok, phase1_results} = ReleaseController.execute_phase_release(1)
      assert length(phase1_results) == 1
      assert hd(phase1_results).recipient == "executor"
    end

    test "full phase sequence execution" do
      # Setup secrets across all phases
      for phase <- 1..7 do
        {:ok, _} =
          SecretStorage.store(
            :message,
            "Phase #{phase} secret",
            "recipient_#{phase}",
            phase
          )
      end

      # Execute phases in sequence
      for phase <- 1..7 do
        {:ok, results} = ReleaseController.execute_phase_release(phase)
        assert length(results) == 1
        assert hd(results).status == :delivered
      end

      # All released
      stats = SecretStorage.stats()
      assert stats.released == 7
      assert stats.pending == 0
    end
  end

  describe "audit trail completeness" do
    test "events recorded and chain valid" do
      # Perform various operations
      StateMachine.submit_heartbeat(%{
        type: :git_commit,
        timestamp: DateTime.utc_now(),
        signature: "sig",
        payload: %{}
      })

      {:ok, _} = SecretStorage.store(:message, "Test", "test", 1)
      {:ok, _} = ReleaseController.execute_phase_release(1)

      # Allow async events
      Process.sleep(100)

      # Chain should be valid
      assert :ok = EventStore.verify_integrity()
    end
  end

  describe "guardian quorum scenarios" do
    test "2-of-3 quorum for expedite" do
      {:ok, :vote_recorded} = Council.vote(:linh, :expedite, "Ready")

      result = Council.vote(:klob, :expedite, "Confirmed")
      assert match?({:ok, _}, result)
    end
  end
end
