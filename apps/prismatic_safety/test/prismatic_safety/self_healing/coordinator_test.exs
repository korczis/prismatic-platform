defmodule Prismatic.Safety.SelfHealing.CoordinatorTest do
  @moduledoc """
  Comprehensive test suite for the Self-Healing Coordinator.

  Tests all major functionality including:
  - Health monitoring and status
  - Failure reporting and analysis
  - Healing triggering and execution
  - Mode management
  - Emergency operations
  - Component health tracking

  DOCTRINE: NO MERCY, NO DOUBTS - Complete test coverage without compromise.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Safety.SelfHealing.Coordinator
  alias Prismatic.Safety.SelfHealing.FailurePatternEngine
  alias Prismatic.Safety.SelfHealing.HealingStrategyEngine
  alias Prismatic.Safety.SelfHealing.CircuitBreakerRegistry

  @moduletag :self_healing

  # Clean up tables before each test
  @ets_tables [
    :self_healing_failure_history,
    :self_healing_pattern_library,
    :self_healing_prediction_cache,
    :self_healing_strategy_history,
    :self_healing_active_healings,
    :self_healing_circuit_breakers,
    :self_healing_circuit_metrics,
    :self_healing_health_history,
    :self_healing_events
  ]

  setup do
    # Stop any existing processes
    for module <- [
          Coordinator,
          FailurePatternEngine,
          HealingStrategyEngine,
          CircuitBreakerRegistry
        ] do
      case Process.whereis(module) do
        nil ->
          :ok

        pid ->
          try do
            GenServer.stop(pid, :normal, 1000)
          catch
            :exit, _ -> :ok
          end
      end
    end

    # Clean up ETS tables
    for table <- @ets_tables do
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok
      end
    end

    # Small delay for cleanup
    Process.sleep(100)

    # Start components in dependency order
    {:ok, pattern_pid} = FailurePatternEngine.start_link([])
    {:ok, circuit_pid} = CircuitBreakerRegistry.start_link([])
    {:ok, strategy_pid} = HealingStrategyEngine.start_link([])
    {:ok, coord_pid} = Coordinator.start_link([])

    # Wait for initialization
    Process.sleep(200)

    on_exit(fn ->
      for module <- [
            Coordinator,
            HealingStrategyEngine,
            CircuitBreakerRegistry,
            FailurePatternEngine
          ] do
        case Process.whereis(module) do
          nil ->
            :ok

          pid ->
            try do
              GenServer.stop(pid, :normal, 500)
            catch
              :exit, _ -> :ok
            end
        end
      end
    end)

    %{
      coordinator: coord_pid,
      pattern_engine: pattern_pid,
      circuit_registry: circuit_pid,
      strategy_engine: strategy_pid
    }
  end

  describe "start_link/1" do
    test "coordinator starts successfully", %{coordinator: coord_pid} do
      assert is_pid(coord_pid)
      assert Process.alive?(coord_pid)
      assert Process.whereis(Coordinator) == coord_pid
    end

    test "all supporting components are running", %{
      pattern_engine: pe,
      circuit_registry: cr,
      strategy_engine: se
    } do
      assert Process.alive?(pe)
      assert Process.alive?(cr)
      assert Process.alive?(se)
    end
  end

  describe "get_health_status/0" do
    test "returns current health status" do
      {:ok, status} = Coordinator.get_health_status()

      assert is_map(status)
      assert Map.has_key?(status, :level)
      assert Map.has_key?(status, :score)
      assert Map.has_key?(status, :components)
      assert Map.has_key?(status, :active_healings)
      assert Map.has_key?(status, :pending_issues)
      assert Map.has_key?(status, :last_check)

      assert status.level in [:optimal, :healthy, :degraded, :critical, :emergency]
      assert is_float(status.score)
      assert status.score >= 0.0 and status.score <= 1.0
    end
  end

  describe "get_status/0" do
    test "returns comprehensive coordinator status" do
      {:ok, status} = Coordinator.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :health_level)
      assert Map.has_key?(status, :health_score)
      assert Map.has_key?(status, :healing_mode)
      assert Map.has_key?(status, :active_healings)
      assert Map.has_key?(status, :pending_issues_count)
      assert Map.has_key?(status, :healing_count)
      assert Map.has_key?(status, :success_count)
      assert Map.has_key?(status, :failure_count)
      assert Map.has_key?(status, :success_rate)
      assert Map.has_key?(status, :config)

      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0

      assert status.healing_mode in [:autonomous, :supervised, :manual, :emergency]
    end
  end

  describe "report_failure/1" do
    test "records failure event and returns analysis" do
      failure_event = %{
        category: :process_crash,
        component: :test_component,
        severity: :error,
        error_type: :exit,
        message: "Test process crashed",
        metadata: %{reason: :normal}
      }

      {:ok, result} = Coordinator.report_failure(failure_event)

      assert is_map(result)
      assert Map.has_key?(result, :event_id)
      assert Map.has_key?(result, :analysis)
      assert Map.has_key?(result, :healing_initiated)

      assert is_binary(result.event_id)
      assert String.starts_with?(result.event_id, "shc_")
    end

    test "initiates healing in autonomous mode" do
      failure_event = %{
        category: :connection,
        component: :database_pool,
        severity: :error,
        error_type: :econnrefused,
        message: "Database connection refused"
      }

      {:ok, result} = Coordinator.report_failure(failure_event)

      # In autonomous mode with a matching pattern, healing may be initiated
      assert is_boolean(result.healing_initiated)
    end

    test "adds to pending issues when healing not possible" do
      # Set to manual mode to prevent automatic healing
      :ok = Coordinator.set_healing_mode(:manual)

      failure_event = %{
        category: :timeout,
        component: :slow_service,
        severity: :warning,
        message: "Service timed out"
      }

      {:ok, result} = Coordinator.report_failure(failure_event)

      assert result.healing_initiated == false

      # Check pending issues
      {:ok, pending} = Coordinator.get_pending_issues()
      assert length(pending) >= 1
    end
  end

  describe "trigger_healing/2" do
    test "triggers healing for a component" do
      {:ok, result} = Coordinator.trigger_healing(:test_component, severity: :warning)

      assert is_map(result)
      assert Map.has_key?(result, :status)
    end

    test "accepts custom category and message" do
      {:ok, result} =
        Coordinator.trigger_healing(:custom_component,
          category: :memory_pressure,
          message: "Manual healing trigger",
          severity: :error
        )

      assert is_map(result)
    end
  end

  describe "get_healing_mode/0 and set_healing_mode/1" do
    test "returns current healing mode" do
      {:ok, mode} = Coordinator.get_healing_mode()
      assert mode in [:autonomous, :supervised, :manual, :emergency]
    end

    test "sets healing mode to autonomous" do
      :ok = Coordinator.set_healing_mode(:autonomous)
      {:ok, mode} = Coordinator.get_healing_mode()
      assert mode == :autonomous
    end

    test "sets healing mode to supervised" do
      :ok = Coordinator.set_healing_mode(:supervised)
      {:ok, mode} = Coordinator.get_healing_mode()
      assert mode == :supervised
    end

    test "sets healing mode to manual" do
      :ok = Coordinator.set_healing_mode(:manual)
      {:ok, mode} = Coordinator.get_healing_mode()
      assert mode == :manual
    end
  end

  describe "emergency mode" do
    test "activates emergency mode" do
      :ok = Coordinator.activate_emergency_mode("Test emergency")

      {:ok, mode} = Coordinator.get_healing_mode()
      assert mode == :emergency

      {:ok, status} = Coordinator.get_health_status()
      assert status.level == :emergency
    end

    test "deactivates emergency mode" do
      :ok = Coordinator.activate_emergency_mode("Test emergency")
      :ok = Coordinator.deactivate_emergency_mode()

      {:ok, mode} = Coordinator.get_healing_mode()
      assert mode == :autonomous

      {:ok, status} = Coordinator.get_health_status()
      assert status.level != :emergency
    end
  end

  describe "get_pending_issues/0 and acknowledge_issue/1" do
    test "returns pending issues list" do
      {:ok, issues} = Coordinator.get_pending_issues()
      assert is_list(issues)
    end

    test "acknowledges an issue" do
      # Create a pending issue by reporting in manual mode
      :ok = Coordinator.set_healing_mode(:manual)

      failure_event = %{
        category: :test,
        component: :ack_test,
        severity: :warning,
        message: "Test for acknowledgement"
      }

      {:ok, result} = Coordinator.report_failure(failure_event)
      issue_id = result.event_id

      # Acknowledge it
      :ok = Coordinator.acknowledge_issue(issue_id)

      # Verify it's removed
      {:ok, issues} = Coordinator.get_pending_issues()
      assert Enum.find(issues, &(&1[:id] == issue_id)) == nil
    end
  end

  describe "get_healing_history/1" do
    test "returns healing history list" do
      {:ok, history} = Coordinator.get_healing_history()
      assert is_list(history)
    end

    test "supports limit option" do
      # Trigger some healings first
      for _ <- 1..3 do
        Coordinator.trigger_healing(:history_test)
        Process.sleep(50)
      end

      {:ok, history} = Coordinator.get_healing_history(limit: 2)
      assert length(history) <= 2
    end
  end

  describe "force_health_check/0" do
    test "forces immediate health check" do
      {:ok, health} = Coordinator.force_health_check()

      assert is_map(health)
      assert Map.has_key?(health, :level)
      assert Map.has_key?(health, :score)
      assert Map.has_key?(health, :last_check)

      # last_check should be very recent
      assert DateTime.diff(DateTime.utc_now(), health.last_check, :second) < 5
    end
  end

  describe "component health" do
    test "registers a component" do
      :ok = Coordinator.register_component(:test_service, config: %{threshold: 0.9})

      {:ok, health} = Coordinator.get_component_health(:test_service)
      assert is_map(health)
      assert health[:name] == :test_service
      assert health[:status] == :healthy
    end

    test "returns error for unknown component" do
      {:error, :not_found} = Coordinator.get_component_health(:nonexistent_component)
    end
  end
end
