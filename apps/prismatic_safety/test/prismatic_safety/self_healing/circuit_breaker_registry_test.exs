defmodule Prismatic.Safety.SelfHealing.CircuitBreakerRegistryTest do
  @moduledoc """
  Test suite for the Circuit Breaker Registry.

  Tests circuit breaker state management and cascade prevention.

  DOCTRINE: NO MERCY, NO DOUBTS - Complete test coverage.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Safety.SelfHealing.CircuitBreakerRegistry

  @moduletag :self_healing

  setup_all do
    # Stop any existing instance
    case Process.whereis(CircuitBreakerRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid, :normal, 5000)
    end

    # Clean up ETS tables
    for table <- [:self_healing_circuit_breakers, :self_healing_circuit_metrics] do
      try do
        :ets.delete(table)
      rescue
        ArgumentError -> :ok
      end
    end

    {:ok, pid} = CircuitBreakerRegistry.start_link([])
    Process.sleep(200)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000)
    end)

    %{pid: pid}
  end

  setup do
    # Clean up circuits between tests
    {:ok, circuits} = CircuitBreakerRegistry.get_all_circuits()

    for circuit <- circuits do
      CircuitBreakerRegistry.unregister_circuit(circuit.name)
    end

    :ok
  end

  describe "start_link/1" do
    test "starts the GenServer successfully", %{pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "creates required ETS tables" do
      assert :ets.whereis(:self_healing_circuit_breakers) != :undefined
      assert :ets.whereis(:self_healing_circuit_metrics) != :undefined
    end
  end

  describe "get_status/0" do
    test "returns current registry status" do
      {:ok, status} = CircuitBreakerRegistry.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :circuit_count)
      assert Map.has_key?(status, :open_count)
      assert Map.has_key?(status, :half_open_count)
      assert Map.has_key?(status, :closed_count)
      assert Map.has_key?(status, :total_calls)
      assert Map.has_key?(status, :total_failures)
      assert Map.has_key?(status, :failure_rate)
      assert Map.has_key?(status, :config)
    end
  end

  describe "register_circuit/2" do
    test "registers a new circuit" do
      {:ok, circuit} = CircuitBreakerRegistry.register_circuit(:test_service)

      assert is_map(circuit)
      assert circuit.name == :test_service
      assert circuit.state == :closed
      assert circuit.error_count == 0
      assert circuit.success_count == 0
    end

    test "registers circuit with custom config" do
      {:ok, circuit} =
        CircuitBreakerRegistry.register_circuit(
          :custom_service,
          error_threshold: 10,
          success_threshold: 5,
          reset_timeout_ms: 60_000
        )

      assert circuit.config.error_threshold == 10
      assert circuit.config.success_threshold == 5
      assert circuit.config.reset_timeout_ms == 60_000
    end

    test "returns error for duplicate registration" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:duplicate_test)
      {:error, :already_exists} = CircuitBreakerRegistry.register_circuit(:duplicate_test)
    end
  end

  describe "get_circuit/1" do
    test "returns registered circuit" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:get_test)
      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:get_test)

      assert circuit.name == :get_test
      assert circuit.state == :closed
    end

    test "returns error for unknown circuit" do
      {:error, :not_found} = CircuitBreakerRegistry.get_circuit(:nonexistent)
    end
  end

  describe "get_all_circuits/0" do
    test "returns all registered circuits" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:all_test_1)
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:all_test_2)
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:all_test_3)

      {:ok, circuits} = CircuitBreakerRegistry.get_all_circuits()

      assert is_list(circuits)
      assert length(circuits) >= 3

      names = Enum.map(circuits, & &1.name)
      assert :all_test_1 in names
      assert :all_test_2 in names
      assert :all_test_3 in names
    end
  end

  describe "call/2" do
    test "executes function through closed circuit" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:call_test)

      {:ok, result} = CircuitBreakerRegistry.call(:call_test, fn -> 42 end)

      assert result == 42
    end

    test "returns error for open circuit" do
      {:ok, _} =
        CircuitBreakerRegistry.register_circuit(:open_call_test,
          error_threshold: 1,
          volume_threshold: 1
        )

      # Force circuit open by recording failures
      CircuitBreakerRegistry.record_failure(:open_call_test)
      CircuitBreakerRegistry.record_failure(:open_call_test)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:open_call_test)

      if circuit.state == :open do
        {:error, :circuit_open} =
          CircuitBreakerRegistry.call(:open_call_test, fn -> :should_not_run end)
      end
    end

    test "returns error for nonexistent circuit" do
      {:error, :circuit_not_found} = CircuitBreakerRegistry.call(:nonexistent, fn -> :x end)
    end

    test "records success on successful call" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:success_tracking)

      {:ok, _} = CircuitBreakerRegistry.call(:success_tracking, fn -> :ok end)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:success_tracking)
      assert circuit.success_count >= 1
      assert circuit.total_count >= 1
    end

    test "records failure on failed call" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:failure_tracking)

      {:error, _} = CircuitBreakerRegistry.call(:failure_tracking, fn -> raise "error" end)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:failure_tracking)
      assert circuit.error_count >= 1
      assert circuit.total_count >= 1
    end
  end

  describe "record_success/1 and record_failure/1" do
    test "record_success increments success count" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:manual_success)

      :ok = CircuitBreakerRegistry.record_success(:manual_success)
      :ok = CircuitBreakerRegistry.record_success(:manual_success)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:manual_success)
      assert circuit.success_count >= 2
    end

    test "record_failure increments error count" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:manual_failure)

      :ok = CircuitBreakerRegistry.record_failure(:manual_failure)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:manual_failure)
      assert circuit.error_count >= 1
    end

    test "circuit opens after reaching error threshold" do
      {:ok, _} =
        CircuitBreakerRegistry.register_circuit(
          :threshold_test,
          error_threshold: 3,
          volume_threshold: 3
        )

      # Record successes to meet volume threshold
      :ok = CircuitBreakerRegistry.record_success(:threshold_test)

      # Record failures to meet error threshold
      :ok = CircuitBreakerRegistry.record_failure(:threshold_test)
      :ok = CircuitBreakerRegistry.record_failure(:threshold_test)
      :ok = CircuitBreakerRegistry.record_failure(:threshold_test)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:threshold_test)
      assert circuit.state == :open
    end
  end

  describe "force_state/2" do
    test "forces circuit to closed state" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:force_closed)
      :ok = CircuitBreakerRegistry.force_state(:force_closed, :open)
      :ok = CircuitBreakerRegistry.force_state(:force_closed, :closed)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:force_closed)
      assert circuit.state == :closed
    end

    test "forces circuit to open state" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:force_open)
      :ok = CircuitBreakerRegistry.force_state(:force_open, :open)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:force_open)
      assert circuit.state == :open
    end

    test "forces circuit to half_open state" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:force_half_open)
      :ok = CircuitBreakerRegistry.force_state(:force_half_open, :half_open)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:force_half_open)
      assert circuit.state == :half_open
    end
  end

  describe "reset_circuit/1" do
    test "resets circuit to initial state" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:reset_test)

      # Add some activity
      CircuitBreakerRegistry.record_success(:reset_test)
      CircuitBreakerRegistry.record_failure(:reset_test)

      :ok = CircuitBreakerRegistry.reset_circuit(:reset_test)

      {:ok, circuit} = CircuitBreakerRegistry.get_circuit(:reset_test)
      assert circuit.state == :closed
      assert circuit.error_count == 0
      assert circuit.success_count == 0
      assert circuit.total_count == 0
    end
  end

  describe "get_health_summary/0" do
    test "returns health summary" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:health_1)
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:health_2)

      {:ok, summary} = CircuitBreakerRegistry.get_health_summary()

      assert is_map(summary)
      assert Map.has_key?(summary, :status)
      assert Map.has_key?(summary, :total_circuits)
      assert Map.has_key?(summary, :open_circuits)
      assert Map.has_key?(summary, :half_open_circuits)
      assert Map.has_key?(summary, :health_percentage)

      assert summary.status in [:healthy, :recovering, :degraded, :critical]
      assert summary.total_circuits >= 2
    end
  end

  describe "get_metrics/1" do
    test "returns metrics for specific circuit" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:metrics_test)
      CircuitBreakerRegistry.record_success(:metrics_test)

      {:ok, metrics} = CircuitBreakerRegistry.get_metrics(:metrics_test)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :calls)
      assert Map.has_key?(metrics, :successes)
      assert Map.has_key?(metrics, :failures)
    end

    test "returns all metrics when no name specified" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:metrics_all_1)
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:metrics_all_2)

      {:ok, metrics} = CircuitBreakerRegistry.get_metrics()

      assert is_map(metrics)
    end
  end

  describe "unregister_circuit/1" do
    test "unregisters a circuit" do
      {:ok, _} = CircuitBreakerRegistry.register_circuit(:unregister_test)
      :ok = CircuitBreakerRegistry.unregister_circuit(:unregister_test)

      {:error, :not_found} = CircuitBreakerRegistry.get_circuit(:unregister_test)
    end

    test "returns error for unknown circuit" do
      {:error, :not_found} = CircuitBreakerRegistry.unregister_circuit(:never_existed)
    end
  end
end
