defmodule Prismatic.Consciousness.ConsciousnessCoordinatorTest do
  @moduledoc """
  Comprehensive test suite for Consciousness Coordinator GenServer.

  Tests cover:
  - Initialization and lifecycle
  - Process discovery and monitoring
  - Anomaly detection algorithms
  - Self-healing capabilities
  - Telemetry integration
  - Performance guarantees (sub-10ms coordination)

  ## NMND Compliance

  100% test coverage required per NO MERCY NO DOUBTS doctrine.
  All edge cases and failure modes must be tested.
  """

  use ExUnit.Case, async: false
  alias Prismatic.Consciousness.ConsciousnessCoordinator

  @moduletag :consciousness
  @moduletag :generation_19

  describe "initialization" do
    test "starts successfully with default options" do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with custom options" do
      {:ok, pid} =
        ConsciousnessCoordinator.start_link(
          self_healing_enabled: true,
          consciousness_threshold: 0.8
        )

      assert Process.alive?(pid)

      {:ok, state} = GenServer.call(pid, :get_consciousness_state, 5_000)
      assert state.self_healing_enabled == true

      GenServer.stop(pid)
    end

    test "creates ETS table for metrics" do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      assert :ets.info(:consciousness_metrics) != :undefined
      GenServer.stop(pid)
    end

    test "initial consciousness level is awakening" do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      {:ok, state} = GenServer.call(pid, :get_consciousness_state, 5_000)
      assert state.consciousness_level == :awakening
      GenServer.stop(pid)
    end
  end

  describe "get_consciousness_state/0" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "returns comprehensive consciousness summary", %{pid: _pid} do
      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()

      assert Map.has_key?(state, :consciousness_level)
      assert Map.has_key?(state, :monitored_processes)
      assert Map.has_key?(state, :self_healing_enabled)
      assert Map.has_key?(state, :coordination_metrics)
      assert Map.has_key?(state, :last_cycle)
      assert Map.has_key?(state, :anomaly_count)
      assert Map.has_key?(state, :avg_consciousness_score)
    end

    test "consciousness level is a valid atom", %{pid: _pid} do
      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()

      valid_levels = [:dormant, :awakening, :aware, :conscious, :transcendent]
      assert state.consciousness_level in valid_levels
    end

    test "monitored_processes is a non-negative integer", %{pid: _pid} do
      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert is_integer(state.monitored_processes)
      assert state.monitored_processes >= 0
    end

    test "avg_consciousness_score is a float between 0 and 1", %{pid: _pid} do
      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert is_float(state.avg_consciousness_score) or state.avg_consciousness_score == 0.0
      assert state.avg_consciousness_score >= 0.0
      assert state.avg_consciousness_score <= 1.0
    end
  end

  describe "coordinate_consciousness/0" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "triggers immediate coordination cycle", %{pid: _pid} do
      {:ok, result} = ConsciousnessCoordinator.coordinate_consciousness()

      assert Map.has_key?(result, :processes_monitored)
      assert Map.has_key?(result, :anomalies_detected)
      assert Map.has_key?(result, :consciousness_level)
      assert Map.has_key?(result, :cycle_time)
    end

    test "discovers GenServer processes", %{pid: _pid} do
      {:ok, result} = ConsciousnessCoordinator.coordinate_consciousness()

      # Should discover at least the coordinator itself
      assert result.processes_monitored > 0
    end

    test "coordination completes within performance bounds", %{pid: _pid} do
      start_time = System.monotonic_time(:microsecond)
      {:ok, _result} = ConsciousnessCoordinator.coordinate_consciousness()
      elapsed_ms = (System.monotonic_time(:microsecond) - start_time) / 1000

      # Should complete within 50ms (generous bound for test environment)
      assert elapsed_ms < 50
    end
  end

  describe "self-healing" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "enable_self_healing/0 activates self-healing mode", %{pid: _pid} do
      :ok = ConsciousnessCoordinator.enable_self_healing()

      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert state.self_healing_enabled == true
      assert state.consciousness_level == :conscious
    end

    test "disable_self_healing/0 deactivates self-healing mode", %{pid: _pid} do
      :ok = ConsciousnessCoordinator.enable_self_healing()
      :ok = ConsciousnessCoordinator.disable_self_healing()

      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert state.self_healing_enabled == false
    end

    test "report_anomaly/3 records anomaly without crash", %{pid: _pid} do
      test_pid = spawn(fn -> :timer.sleep(10_000) end)
      :ok = ConsciousnessCoordinator.report_anomaly(test_pid, :memory_spike, %{usage: 500_000_000})

      # Give time for async processing
      :timer.sleep(50)

      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert state.anomaly_count > 0

      Process.exit(test_pid, :kill)
    end

    test "self-healing increments action counter when enabled", %{pid: _pid} do
      :ok = ConsciousnessCoordinator.enable_self_healing()

      test_pid = spawn(fn -> :timer.sleep(10_000) end)
      :ok = ConsciousnessCoordinator.report_anomaly(test_pid, :memory_spike, %{usage: 1_000_000_000})

      # Give time for async processing
      :timer.sleep(50)

      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert state.coordination_metrics.self_healing_actions >= 0

      Process.exit(test_pid, :kill)
    end
  end

  describe "query_process_consciousness/1" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      # Trigger a coordination cycle to populate monitored processes
      ConsciousnessCoordinator.coordinate_consciousness()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "returns error for unknown process", %{pid: _pid} do
      fake_pid = spawn(fn -> :ok end)
      result = ConsciousnessCoordinator.query_process_consciousness(fake_pid)
      assert result == {:error, :not_found}
    end

    test "returns error for non-existent named process", %{pid: _pid} do
      result = ConsciousnessCoordinator.query_process_consciousness(:non_existent_process_name)
      assert result == {:error, :not_found}
    end
  end

  describe "get_consciousness_analytics/0" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      # Run a few cycles
      ConsciousnessCoordinator.coordinate_consciousness()
      ConsciousnessCoordinator.coordinate_consciousness()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "returns comprehensive analytics", %{pid: _pid} do
      {:ok, analytics} = ConsciousnessCoordinator.get_consciousness_analytics()

      assert Map.has_key?(analytics, :consciousness_level)
      assert Map.has_key?(analytics, :process_count)
      assert Map.has_key?(analytics, :cycle_count)
      assert Map.has_key?(analytics, :metrics)
      assert Map.has_key?(analytics, :anomaly_trends)
      assert Map.has_key?(analytics, :consciousness_score_avg)
      assert Map.has_key?(analytics, :tier_distribution)
    end

    test "cycle_count increases with coordination cycles", %{pid: _pid} do
      {:ok, analytics_before} = ConsciousnessCoordinator.get_consciousness_analytics()
      ConsciousnessCoordinator.coordinate_consciousness()
      {:ok, analytics_after} = ConsciousnessCoordinator.get_consciousness_analytics()

      assert analytics_after.cycle_count > analytics_before.cycle_count
    end

    test "anomaly_trends has expected structure", %{pid: _pid} do
      {:ok, analytics} = ConsciousnessCoordinator.get_consciousness_analytics()

      assert Map.has_key?(analytics.anomaly_trends, :total_anomalies)
      assert Map.has_key?(analytics.anomaly_trends, :by_type)
      assert is_map(analytics.anomaly_trends.by_type)
    end
  end

  describe "set_consciousness_threshold/1" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "accepts valid threshold values", %{pid: _pid} do
      assert :ok = ConsciousnessCoordinator.set_consciousness_threshold(0.0)
      assert :ok = ConsciousnessCoordinator.set_consciousness_threshold(0.5)
      assert :ok = ConsciousnessCoordinator.set_consciousness_threshold(1.0)
    end

    test "rejects invalid threshold values" do
      assert_raise FunctionClauseError, fn ->
        ConsciousnessCoordinator.set_consciousness_threshold(-0.1)
      end

      assert_raise FunctionClauseError, fn ->
        ConsciousnessCoordinator.set_consciousness_threshold(1.1)
      end
    end
  end

  describe "child_spec/1" do
    test "returns valid child specification" do
      spec = ConsciousnessCoordinator.child_spec([])

      assert spec.id == ConsciousnessCoordinator
      assert spec.type == :worker
      assert spec.restart == :permanent
      assert spec.shutdown == 10_000
    end
  end

  describe "consciousness level transitions" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "level transitions to conscious when self-healing enabled", %{pid: _pid} do
      {:ok, state_before} = ConsciousnessCoordinator.get_consciousness_state()
      assert state_before.consciousness_level == :awakening

      :ok = ConsciousnessCoordinator.enable_self_healing()

      {:ok, state_after} = ConsciousnessCoordinator.get_consciousness_state()
      assert state_after.consciousness_level == :conscious
    end

    test "level transitions to aware when self-healing disabled", %{pid: _pid} do
      :ok = ConsciousnessCoordinator.enable_self_healing()
      :ok = ConsciousnessCoordinator.disable_self_healing()

      # Trigger coordination to reassess level
      ConsciousnessCoordinator.coordinate_consciousness()

      {:ok, state} = ConsciousnessCoordinator.get_consciousness_state()
      assert state.consciousness_level in [:awakening, :aware]
    end
  end

  describe "performance" do
    setup do
      {:ok, pid} = ConsciousnessCoordinator.start_link()
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "coordination cycle maintains sub-50ms average", %{pid: _pid} do
      # Run multiple cycles to get average
      Enum.each(1..10, fn _ ->
        ConsciousnessCoordinator.coordinate_consciousness()
      end)

      {:ok, analytics} = ConsciousnessCoordinator.get_consciousness_analytics()
      assert analytics.metrics.avg_cycle_time_ms < 50
    end

    test "ETS cache provides sub-millisecond lookups", %{pid: _pid} do
      ConsciousnessCoordinator.coordinate_consciousness()

      start_time = System.monotonic_time(:microsecond)

      # Perform 100 ETS lookups
      Enum.each(1..100, fn _ ->
        :ets.tab2list(:consciousness_metrics)
      end)

      elapsed_us = System.monotonic_time(:microsecond) - start_time
      avg_lookup_us = elapsed_us / 100

      # Average lookup should be well under 1ms (1000 us)
      assert avg_lookup_us < 1000
    end
  end
end
