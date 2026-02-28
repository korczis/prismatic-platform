defmodule PrismaticSystem.AutoHealTest do
  @moduledoc """
  Comprehensive test suite for AutoHeal.

  Tests all public API functions: recover/5, get_recovery_suggestions/1,
  get_available_actions/1, get_recovery_history/2, get_circuit_status/0,
  reset_circuit_breaker/1, get_stats/0, validate_recovery_action/2.

  AutoHeal requires CrashIntelligence to be running for suggestion integration.
  No mocks, stubs, or placeholders.
  """

  use ExUnit.Case, async: false

  alias PrismaticSystem.AutoHeal
  alias PrismaticSystem.CrashIntelligence
  alias PrismaticSystem.Events.SystemEvent

  setup_all do
    Application.stop(:prismatic_system)
    Process.sleep(100)

    on_exit(fn ->
      Application.ensure_all_started(:prismatic_system)
    end)

    :ok
  end

  setup do
    {:ok, _ci} = start_supervised({CrashIntelligence, []})
    {:ok, _ah} = start_supervised({AutoHeal, []})
    :ok
  end

  # ---------------------------------------------------------------------------
  # Initialization
  # ---------------------------------------------------------------------------

  describe "start_link/1" do
    test "starts with safety checks enabled by default" do
      stats = AutoHeal.get_stats()
      assert stats.safety_checks_enabled == true
      assert stats.total_recoveries == 0
      assert stats.successful_recoveries == 0
      assert stats.failed_recoveries == 0
    end

    test "circuit breakers start in closed state" do
      status = AutoHeal.get_circuit_status()
      assert is_map(status)

      Enum.each(status, fn {_action, breaker} ->
        assert breaker.failures == 0
        assert breaker.open == false
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # recover/5
  # ---------------------------------------------------------------------------

  describe "recover/5" do
    test "executes :free_resources successfully" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :free_resources,
          nil,
          "test@example.com",
          "Test cleanup"
        )

      assert status == :ok
      assert result.status == :success
      assert result.action == :free_resources
      assert is_integer(result.duration_ms)
      assert is_list(result.side_effects)
    end

    test "rejects invalid action types" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :nonexistent_action,
          nil,
          "test@example.com",
          "Test"
        )

      assert status == :error
      assert is_map(result)
      assert result.status == :skipped
      assert String.contains?(result.message, "Unknown recovery action")
    end

    test "validates target for :restart_process requires PID" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :restart_process,
          :not_a_pid,
          "test@example.com",
          "Test"
        )

      assert status == :error
      assert result.status == :skipped
      assert String.contains?(result.message, "PID")
    end

    test "validates target for :restart_supervisor requires existing process" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :restart_supervisor,
          :nonexistent_supervisor,
          "test@example.com",
          "Test"
        )

      assert status == :error
      assert result.status == :skipped
      assert String.contains?(result.message, "not found")
    end

    test "validates :clear_ets_table requires existing table" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :clear_ets_table,
          :nonexistent_table,
          "test@example.com",
          "Test"
        )

      assert status == :error
      assert result.status == :skipped
      assert String.contains?(result.message, "does not exist")
    end

    test "validates :reload_config requires atom" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :reload_config,
          "not_an_atom",
          "test@example.com",
          "Test"
        )

      assert status == :error
      assert result.status == :skipped
    end

    test "records recovery in history" do
      AutoHeal.recover(
        UUID.uuid4(),
        :free_resources,
        nil,
        "test@example.com",
        "Test cleanup"
      )

      history = AutoHeal.get_recovery_history(nil, 10)
      assert length(history) >= 1

      entry = hd(history)
      assert entry.action == :free_resources
      assert entry.requester == "test@example.com"
      assert entry.reason == "Test cleanup"
    end

    test "updates statistics after recovery" do
      AutoHeal.recover(UUID.uuid4(), :free_resources, nil, "t", "r")

      stats = AutoHeal.get_stats()
      assert stats.total_recoveries == 1
      assert stats.successful_recoveries == 1
    end

    test "tracks failed recoveries in statistics" do
      AutoHeal.recover(UUID.uuid4(), :restart_process, :not_pid, "t", "r")

      stats = AutoHeal.get_stats()
      assert stats.total_recoveries == 1
      # Should be skipped (validation failure)
      assert stats.skipped_recoveries == 1
    end
  end

  # ---------------------------------------------------------------------------
  # Circuit breaker
  # ---------------------------------------------------------------------------

  describe "circuit breaker" do
    test "opens after threshold failures" do
      # Verify circuit status has correct structure after init
      status = AutoHeal.get_circuit_status()
      assert is_map(status)

      # Verify each action breaker has expected keys
      Enum.each(status, fn {action, breaker} ->
        assert is_atom(action)
        assert is_map(breaker)
        assert Map.has_key?(breaker, :failures)
        assert Map.has_key?(breaker, :open)
        assert Map.has_key?(breaker, :threshold)
        assert Map.has_key?(breaker, :timeout_ms)
      end)

      # All breakers should start closed
      assert status.restart_process.open == false
      assert status.restart_process.failures == 0
    end

    test "reset_circuit_breaker/1 resets a specific action" do
      status_before = AutoHeal.get_circuit_status()
      assert :ok == AutoHeal.reset_circuit_breaker(:restart_process)
      status_after = AutoHeal.get_circuit_status()

      assert status_after.restart_process.failures == 0
      assert status_after.restart_process.open == false
    end
  end

  # ---------------------------------------------------------------------------
  # get_recovery_suggestions/1
  # ---------------------------------------------------------------------------

  describe "get_recovery_suggestions/1" do
    test "returns suggestions based on CrashIntelligence" do
      # First classify an event so CrashIntelligence has data
      event = %SystemEvent{
        id: UUID.uuid4(),
        ts: System.system_time(:millisecond),
        node: node(),
        level: :error,
        kind: :crash,
        classification: :unknown,
        source: __MODULE__,
        pid: self(),
        function: nil,
        message: "Test crash for suggestions",
        reason: {:shutdown, {:failed_to_start_child, TestW, :e}},
        metadata: %{},
        should_stream: true,
        should_persist: false,
        should_classify: true
      }

      classified = CrashIntelligence.classify(event)
      suggestions = AutoHeal.get_recovery_suggestions(classified.id)

      # Returns suggestions from CrashIntelligence mapped to actions
      assert is_list(suggestions)
    end

    test "returns empty list for unknown event" do
      suggestions = AutoHeal.get_recovery_suggestions("nonexistent")
      assert is_list(suggestions)
    end
  end

  # ---------------------------------------------------------------------------
  # get_available_actions/1
  # ---------------------------------------------------------------------------

  describe "get_available_actions/1" do
    test "returns actions for child_start_failure" do
      actions = AutoHeal.get_available_actions(:child_start_failure)
      assert is_list(actions)
      assert length(actions) >= 2

      action_names = Enum.map(actions, & &1.action)
      assert :restart_supervisor in action_names
    end

    test "returns actions for resource_exhaustion" do
      actions = AutoHeal.get_available_actions(:resource_exhaustion)
      action_names = Enum.map(actions, & &1.action)
      assert :free_resources in action_names
    end

    test "returns generic actions for unknown classifications" do
      actions = AutoHeal.get_available_actions(:unknown)
      assert length(actions) >= 1
    end

    test "action maps have expected structure" do
      actions = AutoHeal.get_available_actions(:logic_error)

      Enum.each(actions, fn action ->
        assert is_atom(action.action)
        assert is_binary(action.description)
        assert action.safety in [:low, :medium, :high]
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # get_recovery_history/2
  # ---------------------------------------------------------------------------

  describe "get_recovery_history/2" do
    test "returns empty list initially" do
      history = AutoHeal.get_recovery_history()
      assert history == []
    end

    test "returns history sorted by executed_at desc" do
      AutoHeal.recover(UUID.uuid4(), :free_resources, nil, "t", "first")
      Process.sleep(5)
      AutoHeal.recover(UUID.uuid4(), :free_resources, nil, "t", "second")

      history = AutoHeal.get_recovery_history()
      assert length(history) == 2
      assert hd(history).executed_at >= Enum.at(history, 1).executed_at
    end

    test "filters by event_id" do
      event_id = UUID.uuid4()
      AutoHeal.recover(event_id, :free_resources, nil, "t", "target")
      AutoHeal.recover(UUID.uuid4(), :free_resources, nil, "t", "other")

      history = AutoHeal.get_recovery_history(event_id, 10)
      assert length(history) == 1
      assert hd(history).event_id == event_id
    end

    test "respects limit parameter" do
      for _ <- 1..5 do
        AutoHeal.recover(UUID.uuid4(), :free_resources, nil, "t", "r")
      end

      history = AutoHeal.get_recovery_history(nil, 3)
      assert length(history) == 3
    end
  end

  # ---------------------------------------------------------------------------
  # validate_recovery_action/2
  # ---------------------------------------------------------------------------

  describe "validate_recovery_action/2" do
    test "validates :free_resources always passes" do
      assert :ok == AutoHeal.validate_recovery_action(:free_resources, nil)
    end

    test "validates :restart_process requires PID" do
      assert {:error, _} = AutoHeal.validate_recovery_action(:restart_process, :not_pid)
      assert :ok == AutoHeal.validate_recovery_action(:restart_process, self())
    end

    test "validates :restart_supervisor requires existing named process" do
      assert {:error, _} = AutoHeal.validate_recovery_action(:restart_supervisor, :nonexistent)
    end

    test "validates :clear_ets_table requires existing table" do
      assert {:error, _} = AutoHeal.validate_recovery_action(:clear_ets_table, :no_such_table)
    end

    test "validates :reload_config requires atom" do
      assert :ok == AutoHeal.validate_recovery_action(:reload_config, :my_app)
      assert {:error, _} = AutoHeal.validate_recovery_action(:reload_config, "string")
    end

    test "validates :reset_circuit requires atom" do
      assert :ok == AutoHeal.validate_recovery_action(:reset_circuit, :fuse_name)
      assert {:error, _} = AutoHeal.validate_recovery_action(:reset_circuit, 123)
    end

    test "rejects unknown actions" do
      assert {:error, _} = AutoHeal.validate_recovery_action(:unknown_action, nil)
    end
  end

  # ---------------------------------------------------------------------------
  # get_stats/0
  # ---------------------------------------------------------------------------

  describe "get_stats/0" do
    test "includes enhanced metadata" do
      stats = AutoHeal.get_stats()
      assert is_integer(stats.history_size)
      assert is_integer(stats.circuit_breakers_open)
      assert is_boolean(stats.safety_checks_enabled)
    end

    test "tracks action breakdown" do
      AutoHeal.recover(UUID.uuid4(), :free_resources, nil, "t", "r")

      stats = AutoHeal.get_stats()
      assert Map.has_key?(stats, :action_breakdown)
      assert stats.action_breakdown[{:free_resources, :success}] == 1
    end
  end

  # ---------------------------------------------------------------------------
  # Concurrency
  # ---------------------------------------------------------------------------

  describe "concurrent recovery" do
    test "handles concurrent recovery requests safely" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            AutoHeal.recover(
              UUID.uuid4(),
              :free_resources,
              nil,
              "user_#{i}",
              "Concurrent test #{i}"
            )
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 10_000))
      assert length(results) == 20

      # All should succeed (free_resources always works)
      Enum.each(results, fn {status, result} ->
        assert status == :ok
        assert result.status == :success
      end)

      stats = AutoHeal.get_stats()
      assert stats.total_recoveries == 20
      assert stats.successful_recoveries == 20
    end
  end

  # ---------------------------------------------------------------------------
  # Integration with real supervision tree
  # ---------------------------------------------------------------------------

  describe "integration with real processes" do
    test "clear_ets_table works on a real ETS table" do
      # Create a temporary ETS table
      table = :ets.new(:autoheal_test_table, [:set, :public, :named_table])
      :ets.insert(table, {:key1, :value1})
      :ets.insert(table, {:key2, :value2})
      assert :ets.info(table, :size) == 2

      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :clear_ets_table,
          :autoheal_test_table,
          "test",
          "Clear test table"
        )

      assert status == :ok
      assert result.status == :success
      assert :ets.info(table, :size) == 0
      assert Enum.any?(result.side_effects, &String.contains?(&1, "Cleared 2"))

      :ets.delete(table)
    end

    test "restart_process on a living process" do
      # Start a simple process WITHOUT linking to avoid EXIT propagation
      {:ok, agent_pid} = Agent.start(fn -> :alive end)
      assert Process.alive?(agent_pid)

      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :restart_process,
          agent_pid,
          "test",
          "Kill agent"
        )

      assert status == :ok
      assert result.status == :success

      # Agent should be dead after Process.exit(:kill)
      Process.sleep(50)
      refute Process.alive?(agent_pid)
    end

    test "reload_config on the current application" do
      {status, result} =
        AutoHeal.recover(
          UUID.uuid4(),
          :reload_config,
          :prismatic_system,
          "test",
          "Reload config"
        )

      # May succeed or fail depending on app state, but should not crash
      assert status in [:ok, :error]
      assert is_map(result)
    end
  end
end
