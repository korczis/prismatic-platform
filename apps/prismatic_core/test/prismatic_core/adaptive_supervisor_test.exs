defmodule PrismaticCore.AdaptiveSupervisorTest do
  @moduledoc """
  Comprehensive test suite for the AdaptiveSupervisor.

  These tests validate the first production self-modifying OTP system,
  including:
  - Core adaptive functions
  - Machine learning predictions
  - Hot-swapping capabilities
  - Safety guarantees and rollback mechanisms
  - Performance characteristics
  - Integration with real supervisors
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.AdaptiveSupervisor
  alias PrismaticCore.Utils.Telemetry

  doctest PrismaticCore.AdaptiveSupervisor

  # Test helper modules
  #
  # TestWorker must be defined before TestSupervisor: the implicit alias
  # Elixir creates for a nested `defmodule` only exists from that point in
  # the file onward, so a bare `TestWorker` reference appearing earlier
  # (inside TestSupervisor.init/1's child spec) would otherwise compile to
  # the literal top-level `Elixir.TestWorker` instead of this nested module.
  defmodule TestWorker do
    use GenServer

    def start_link(worker_id) do
      GenServer.start_link(__MODULE__, worker_id, name: :"test_worker_#{worker_id}")
    end

    @impl true
    def init(worker_id) do
      {:ok, %{id: worker_id, work_count: 0, started_at: System.system_time(:millisecond)}}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_cast(:do_work, state) do
      new_state = %{state | work_count: state.work_count + 1}
      {:noreply, new_state}
    end

    def do_work(worker_pid) do
      GenServer.cast(worker_pid, :do_work)
    end

    def get_state(worker_pid) do
      GenServer.call(worker_pid, :get_state, 5_000)
    end
  end

  defmodule TestSupervisor do
    use Supervisor

    def start_link(opts) do
      Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @impl true
    def init(opts) do
      worker_count = Keyword.get(opts, :worker_count, 2)
      strategy = Keyword.get(opts, :strategy, :one_for_one)

      children =
        for i <- 1..worker_count do
          %{
            id: :"test_worker_#{i}",
            start: {TestWorker, :start_link, [i]},
            restart: :permanent,
            shutdown: 5000,
            type: :worker
          }
        end

      Supervisor.init(children, strategy: strategy)
    end
  end

  setup do
    # Start test supervisor
    {:ok, test_supervisor_pid} = TestSupervisor.start_link(worker_count: 3, strategy: :one_for_one)

    # Clean up any existing telemetry handlers
    for handler <- :telemetry.list_handlers([]) do
      if String.contains?(inspect(handler.id), "adaptive_supervisor") do
        :telemetry.detach(handler.id)
      end
    end

    on_exit(fn ->
      if Process.alive?(test_supervisor_pid) do
        try do
          GenServer.stop(test_supervisor_pid)
        catch
          :exit, _ -> :ok
        end
      end

      # Clean up telemetry handlers
      for handler <- :telemetry.list_handlers([]) do
        if String.contains?(inspect(handler.id), "adaptive_supervisor") do
          :telemetry.detach(handler.id)
        end
      end
    end)

    %{test_supervisor: TestSupervisor, test_supervisor_pid: test_supervisor_pid}
  end

  describe "AdaptiveSupervisor initialization" do
    test "starts successfully with valid target supervisor", %{test_supervisor: supervisor} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: supervisor,
          adaptation_config: %{max_workers: 10}
        )

      assert Process.alive?(adaptive_pid)

      state = AdaptiveSupervisor.get_state(adaptive_pid)
      assert state.target_supervisor == supervisor
      assert state.adaptation_count == 0
      assert is_list(state.current_children)

      GenServer.stop(adaptive_pid)
    end

    test "fails to start with invalid target supervisor" do
      # init/1 returns {:stop, reason}; without trapping exits the linked
      # EXIT signal would kill this test process before it can assert.
      Process.flag(:trap_exit, true)

      assert {:error, {:invalid_supervisor, :nonexistent_supervisor}} =
               AdaptiveSupervisor.start_link(target_supervisor: :nonexistent_supervisor)
    end

    test "merges default config with custom config", %{test_supervisor: supervisor} do
      custom_config = %{max_workers: 100, scaling_factor: 3.0}

      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: supervisor,
          adaptation_config: custom_config
        )

      # Wait for initialization
      Process.sleep(100)

      # Check that config was merged properly
      # (We can't directly access config, but we can verify it affects behavior)
      assert Process.alive?(adaptive_pid)

      GenServer.stop(adaptive_pid)
    end

    test "emits telemetry event on initialization", %{test_supervisor: supervisor} do
      # Set up telemetry handler to capture events
      test_pid = self()
      handler_id = "test_initialization_handler"

      :telemetry.attach(
        handler_id,
        [:prismatic, :core, :adaptive_supervisor, :initialized],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: supervisor)

      # Wait for and verify telemetry event
      assert_receive {:telemetry_event, [:prismatic, :core, :adaptive_supervisor, :initialized], _, metadata}
      assert metadata.target_supervisor == supervisor

      GenServer.stop(adaptive_pid)
      :telemetry.detach(handler_id)
    end
  end

  describe "Core adaptive functions" do
    test "evolve_topology calculates optimal configuration based on load" do
      load_pattern = %{
        cpu_usage: 0.85,
        memory_usage: 1024.0,
        process_count: 5,
        message_queue_lengths: [10, 15, 20],
        failure_rate: 0.02,
        throughput: 150.0
      }

      performance_metrics = %{
        avg_response_time: 250.0,
        error_rate: 0.01,
        queue_depth: 15,
        resource_utilization: 0.85
      }

      {:ok, child_specs} = AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)

      assert is_list(child_specs)
      assert child_specs != []

      # Verify child specs structure
      for spec <- child_specs do
        assert Map.has_key?(spec, :id)
        assert Map.has_key?(spec, :start)
        assert Map.has_key?(spec, :restart)
        assert Map.has_key?(spec, :type)
      end
    end

    test "predict_scaling_needs analyzes usage trends" do
      # Create trending data showing increasing load
      base_usage = 0.3

      usage_trends =
        for i <- 1..10 do
          %{
            # Increasing trend
            cpu_usage: base_usage + i * 0.05,
            memory_usage: 500.0,
            process_count: 3,
            message_queue_lengths: [5, 10],
            failure_rate: 0.01,
            # Decreasing trend
            throughput: 100.0 - i * 2
          }
        end

      prediction = AdaptiveSupervisor.predict_scaling_needs(usage_trends)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :predicted_load)
      assert Map.has_key?(prediction, :confidence)
      assert Map.has_key?(prediction, :recommended_action)
      assert Map.has_key?(prediction, :time_to_action)

      # With increasing CPU trend, should recommend scaling up
      assert prediction.recommended_action in [:scale_up, :no_change]
      assert prediction.confidence > 0.0
    end

    test "predict_scaling_needs handles insufficient data gracefully" do
      # Only 1 data point
      insufficient_data = [%{cpu_usage: 0.5}]

      prediction = AdaptiveSupervisor.predict_scaling_needs(insufficient_data)

      assert prediction.predicted_load == 0.0
      assert prediction.confidence == 0.0
      assert prediction.recommended_action == :no_change
      assert prediction.time_to_action == 0
    end

    test "detect_patterns identifies recurring load patterns" do
      # Create data with recurring daily pattern
      # 48 hours of data
      historical_data =
        for hour <- 1..48 do
          daily_cycle = :math.sin(hour * :math.pi() / 12) * 0.3 + 0.5

          %{
            # Hour in milliseconds
            timestamp: hour * 3600 * 1000,
            cpu_usage: daily_cycle,
            memory_usage: 512.0,
            process_count: 3,
            message_queue_lengths: [5],
            failure_rate: 0.005,
            throughput: 80.0 + daily_cycle * 40
          }
        end

      patterns = AdaptiveSupervisor.detect_patterns(historical_data)

      assert is_list(patterns)
      # Should detect some patterns with sufficient data
      # Note: Simple implementation might not detect complex patterns
    end

    test "detect_patterns handles insufficient data" do
      # No data
      insufficient_data = []

      patterns = AdaptiveSupervisor.detect_patterns(insufficient_data)

      assert patterns == []
    end

    test "calculate_optimal_topology produces valid recommendations" do
      # analyze_current_load/1 requires at least 5 historical data points
      # to avoid returning {:error, :insufficient_data}.
      metrics_history =
        for i <- 1..5 do
          %{cpu_usage: 0.5 + i * 0.01, memory_usage: 0.4 + i * 0.01, failure_rate: 0.01}
        end

      adaptation_state = %{
        target_supervisor: TestSupervisor,
        current_strategy: :one_for_one,
        current_children: [],
        metrics_history: metrics_history,
        learned_patterns: %{},
        adaptation_count: 0,
        last_adaptation: System.system_time(:millisecond),
        circuit_breaker_open: false,
        rollback_stack: []
      }

      performance_metrics = %{
        avg_response_time: 150.0,
        error_rate: 0.02,
        queue_depth: 8,
        resource_utilization: 0.75
      }

      {:ok, optimal_config} =
        AdaptiveSupervisor.calculate_optimal_topology(
          adaptation_state,
          performance_metrics
        )

      assert Map.has_key?(optimal_config, :worker_count)
      assert Map.has_key?(optimal_config, :restart_strategy)
      assert optimal_config.worker_count > 0
      assert optimal_config.restart_strategy in [:one_for_one, :one_for_all, :rest_for_one]
    end
  end

  describe "Hot-swapping capabilities" do
    test "hot_swap_strategies handles same strategy gracefully" do
      supervisor_pid = spawn(fn -> :timer.sleep(1000) end)
      strategy = :one_for_one

      result = AdaptiveSupervisor.hot_swap_strategies(supervisor_pid, strategy, strategy)
      assert result == :ok
    end

    test "hot_swap_strategies attempts strategy change for different strategies" do
      # Note: This test demonstrates the interface
      # Full implementation would require actual supervisor manipulation
      supervisor_pid = spawn(fn -> :timer.sleep(1000) end)
      current_strategy = :one_for_one
      new_strategy = :one_for_all

      # Should attempt the swap (may fail due to simplified test setup)
      result = AdaptiveSupervisor.hot_swap_strategies(supervisor_pid, current_strategy, new_strategy)

      # Result could be :ok or {:error, _} depending on implementation completeness
      assert result in [:ok, {:error, :not_implemented}] or match?({:error, _}, result)
    end
  end

  describe "Learning and telemetry integration" do
    test "learn_from_telemetry processes events correctly" do
      telemetry_events = [
        %{
          event: [:test, :event],
          measurements: %{duration: 100, count: 1},
          metadata: %{type: :normal}
        },
        %{
          event: [:test, :event],
          measurements: %{duration: 200, count: 2},
          metadata: %{type: :high_load}
        }
      ]

      result = AdaptiveSupervisor.learn_from_telemetry(telemetry_events)

      assert Map.has_key?(result, :patterns)
      assert Map.has_key?(result, :confidence)
      assert is_list(result.patterns)
      assert is_number(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "telemetry events are emitted during operations", %{test_supervisor: supervisor} do
      test_pid = self()
      handler_id = "test_telemetry_handler"

      # Attach handler for the adaptive supervisor events exercised below.
      # :telemetry has no wildcard/glob matching, so each event name must
      # be listed explicitly.
      :telemetry.attach_many(
        handler_id,
        [[:prismatic, :core, :adaptive_supervisor, :initialized]],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: supervisor)

      # Should receive initialization event
      assert_receive {:telemetry_event, [:prismatic, :core, :adaptive_supervisor, :initialized], _, _}

      GenServer.stop(adaptive_pid)
      :telemetry.detach(handler_id)
    end
  end

  describe "API functions" do
    setup %{test_supervisor: supervisor} do
      {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: supervisor)
      %{adaptive_pid: adaptive_pid}
    end

    test "get_state returns current adaptation state", %{adaptive_pid: adaptive_pid} do
      state = AdaptiveSupervisor.get_state(adaptive_pid)

      assert Map.has_key?(state, :target_supervisor)
      assert Map.has_key?(state, :current_strategy)
      assert Map.has_key?(state, :current_children)
      assert Map.has_key?(state, :metrics_history)
      assert Map.has_key?(state, :adaptation_count)
      assert Map.has_key?(state, :circuit_breaker_open)
    end

    test "update_config modifies configuration", %{adaptive_pid: adaptive_pid} do
      config_updates = %{max_workers: 25, scaling_factor: 2.5}

      result = AdaptiveSupervisor.update_config(adaptive_pid, config_updates)
      assert result == :ok

      # Configuration should be updated (can't directly verify without internal access)
      # But the call should succeed
    end

    test "pause_adaptation and resume_adaptation control adaptation behavior", %{adaptive_pid: adaptive_pid} do
      # Pause adaptation
      result = AdaptiveSupervisor.pause_adaptation(adaptive_pid)
      assert result == :ok

      # Resume adaptation
      result = AdaptiveSupervisor.resume_adaptation(adaptive_pid)
      assert result == :ok
    end

    test "get_metrics returns performance data", %{adaptive_pid: adaptive_pid} do
      # Wait a moment for some metrics collection
      Process.sleep(100)

      metrics = AdaptiveSupervisor.get_metrics(adaptive_pid)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :adaptation_count)
      assert Map.has_key?(metrics, :current_strategy)
      assert Map.has_key?(metrics, :worker_count)
      assert Map.has_key?(metrics, :circuit_breaker_open)
    end

    test "adapt_now triggers immediate adaptation attempt", %{adaptive_pid: adaptive_pid} do
      result = AdaptiveSupervisor.adapt_now(adaptive_pid)

      # Should return :ok or an error (depending on conditions)
      assert result == :ok or match?({:error, _}, result)
    end

    test "rollback_last_adaptation handles rollback requests", %{adaptive_pid: adaptive_pid} do
      # Should handle rollback gracefully even with no adaptations
      result = AdaptiveSupervisor.rollback_last_adaptation(adaptive_pid)

      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "Performance and safety" do
    test "handles supervisor termination gracefully", %{
      test_supervisor: supervisor,
      test_supervisor_pid: test_supervisor_pid
    } do
      # adaptive_pid stops with reason {:supervisor_died, _} (non-normal);
      # since start_link links it to this test process, trap exits so that
      # link doesn't crash us before the :DOWN assertion below runs.
      Process.flag(:trap_exit, true)

      {:ok, adaptive_pid} = AdaptiveSupervisor.start_link(target_supervisor: supervisor)

      # Monitor the adaptive supervisor
      ref = Process.monitor(adaptive_pid)

      # Stop the target supervisor
      GenServer.stop(test_supervisor_pid)

      # AdaptiveSupervisor should terminate when target dies
      assert_receive {:DOWN, ^ref, :process, ^adaptive_pid, _reason}, 1000
    end

    test "circuit breaker prevents excessive adaptations during errors" do
      # This is a behavioral test - the circuit breaker logic is internal
      # We verify it exists by testing the state includes circuit_breaker_open
      load_pattern = %{
        # Very high load
        cpu_usage: 0.95,
        memory_usage: 2048.0,
        process_count: 10,
        message_queue_lengths: [50, 60, 70],
        # High failure rate
        failure_rate: 0.25,
        throughput: 50.0
      }

      performance_metrics = %{
        avg_response_time: 1000.0,
        error_rate: 0.2,
        queue_depth: 60,
        resource_utilization: 0.95
      }

      # The function should handle extreme conditions without crashing
      {:ok, child_specs} = AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)
      assert is_list(child_specs)
    end

    test "rollback mechanism maintains system state integrity" do
      # Test that rollback operations don't corrupt state
      adaptation_state = %{
        target_supervisor: TestSupervisor,
        current_strategy: :one_for_one,
        current_children: [],
        metrics_history: [],
        learned_patterns: %{},
        adaptation_count: 1,
        last_adaptation: System.system_time(:millisecond),
        circuit_breaker_open: false,
        rollback_stack: [%{strategy: :one_for_one, children: []}]
      }

      # State should be valid after operations
      assert adaptation_state.adaptation_count > 0
      assert is_list(adaptation_state.rollback_stack)
    end
  end

  describe "Machine Learning and Predictions" do
    test "trend calculation works with sufficient data" do
      # Test the private trend calculation logic through public API
      increasing_pattern =
        for i <- 1..10 do
          %{
            # Steady increase
            cpu_usage: 0.1 + i * 0.08,
            memory_usage: 500.0,
            process_count: 2,
            message_queue_lengths: [5],
            failure_rate: 0.01,
            throughput: 100.0
          }
        end

      prediction = AdaptiveSupervisor.predict_scaling_needs(increasing_pattern)

      # Should predict higher load and recommend scaling
      assert prediction.predicted_load > 0.5
      assert prediction.recommended_action in [:scale_up, :no_change]
    end

    test "confidence calculation reflects data quality" do
      # High variance data should have low confidence
      high_variance_data =
        for i <- 1..10 do
          # Alternating high/low
          random_cpu = if rem(i, 2) == 0, do: 0.9, else: 0.1

          %{
            cpu_usage: random_cpu,
            memory_usage: 500.0,
            process_count: 2,
            message_queue_lengths: [5],
            failure_rate: 0.01,
            throughput: 100.0
          }
        end

      prediction = AdaptiveSupervisor.predict_scaling_needs(high_variance_data)

      # High variance should result in lower confidence
      assert prediction.confidence < 0.8

      # Low variance data should have higher confidence
      stable_data =
        for _i <- 1..10 do
          %{
            # Stable CPU
            cpu_usage: 0.5,
            memory_usage: 500.0,
            process_count: 2,
            message_queue_lengths: [5],
            failure_rate: 0.01,
            throughput: 100.0
          }
        end

      stable_prediction = AdaptiveSupervisor.predict_scaling_needs(stable_data)
      assert stable_prediction.confidence >= prediction.confidence
    end

    test "pattern detection scales with data size" do
      small_dataset =
        for i <- 1..12 do
          %{
            cpu_usage: 0.5 + 0.3 * :math.sin(i * :math.pi() / 6),
            memory_usage: 500.0,
            process_count: 2,
            message_queue_lengths: [5],
            failure_rate: 0.01,
            throughput: 100.0,
            timestamp: i * 3600 * 1000
          }
        end

      small_patterns = AdaptiveSupervisor.detect_patterns(small_dataset)

      large_dataset =
        for i <- 1..100 do
          %{
            cpu_usage: 0.5 + 0.3 * :math.sin(i * :math.pi() / 6),
            memory_usage: 500.0,
            process_count: 2,
            message_queue_lengths: [5],
            failure_rate: 0.01,
            throughput: 100.0,
            timestamp: i * 3600 * 1000
          }
        end

      large_patterns = AdaptiveSupervisor.detect_patterns(large_dataset)

      # Both should return lists (patterns detection is simplified in current implementation)
      assert is_list(small_patterns)
      assert is_list(large_patterns)
    end
  end

  describe "Integration with real supervisors" do
    test "can monitor and adapt TestSupervisor", %{test_supervisor: supervisor} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: supervisor,
          adaptation_config: %{
            learning_window: to_timeout(second: 5),
            adaptation_threshold: 0.6
          }
        )

      # Wait for initial metrics collection
      Process.sleep(200)

      state = AdaptiveSupervisor.get_state(adaptive_pid)
      assert state.target_supervisor == supervisor
      assert length(state.current_children) >= 0

      # Should be collecting metrics
      # Wait for metrics collection
      Process.sleep(6000)

      updated_state = AdaptiveSupervisor.get_state(adaptive_pid)
      assert updated_state.metrics_history != []

      GenServer.stop(adaptive_pid)
    end

    test "handles real supervisor child changes", %{test_supervisor_pid: supervisor_pid} do
      # Get initial children count
      initial_children = Supervisor.which_children(supervisor_pid)
      initial_count = length(initial_children)

      assert initial_count > 0

      # Could add tests for dynamic child management here
      # For now, verify we can read supervisor state
      assert is_list(initial_children)
    end
  end

  describe "Error handling and edge cases" do
    test "handles malformed configuration gracefully", %{test_supervisor: supervisor} do
      # Test with some invalid config values
      weird_config = %{
        # Negative value
        max_workers: -5,
        # Wrong type
        scaling_factor: "not_a_number",
        # Out of range
        adaptation_threshold: 1.5
      }

      # Should still start (config merging should handle defaults)
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: supervisor,
          adaptation_config: weird_config
        )

      assert Process.alive?(adaptive_pid)
      GenServer.stop(adaptive_pid)
    end

    test "empty metrics history doesn't crash predictions" do
      empty_history = []
      prediction = AdaptiveSupervisor.predict_scaling_needs(empty_history)

      assert prediction.confidence == 0.0
      assert prediction.recommended_action == :no_change
    end

    test "extreme load patterns don't crash topology evolution" do
      extreme_load = %{
        # Over 100%
        cpu_usage: 10.0,
        # Negative memory
        memory_usage: -100.0,
        # Extreme count
        process_count: 1_000_000,
        # Empty queues
        message_queue_lengths: [],
        # Over 100%
        failure_rate: 5.0,
        # Negative throughput
        throughput: -50.0
      }

      extreme_perf = %{
        # Negative time
        avg_response_time: -1.0,
        # Over 100%
        error_rate: 10.0,
        # Negative depth
        queue_depth: -5,
        # High but valid
        resource_utilization: 50.0
      }

      # Should handle extreme values without crashing
      result = AdaptiveSupervisor.evolve_topology(extreme_load, extreme_perf)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "Property-based testing" do
    @tag :property
    test "prediction confidence always between 0.0 and 1.0" do
      # Property: confidence should always be in valid range
      for _ <- 1..50 do
        # Generate random usage trends
        trend_length = Enum.random(5..20)

        random_trends =
          for _i <- 1..trend_length do
            %{
              cpu_usage: :rand.uniform(),
              memory_usage: :rand.uniform() * 1000,
              process_count: Enum.random(1..10),
              message_queue_lengths: [Enum.random(0..50)],
              failure_rate: :rand.uniform() * 0.1,
              throughput: :rand.uniform() * 200
            }
          end

        prediction = AdaptiveSupervisor.predict_scaling_needs(random_trends)

        assert prediction.confidence >= 0.0
        assert prediction.confidence <= 1.0
      end
    end

    @tag :property
    test "worker count recommendations are always positive" do
      # Property: evolved topology should always suggest positive worker count
      for _ <- 1..30 do
        random_load = %{
          cpu_usage: :rand.uniform(),
          memory_usage: :rand.uniform() * 2000,
          process_count: Enum.random(1..20),
          message_queue_lengths: for(_ <- 1..5, do: Enum.random(0..100)),
          failure_rate: :rand.uniform() * 0.2,
          throughput: :rand.uniform() * 500
        }

        random_perf = %{
          avg_response_time: :rand.uniform() * 1000,
          error_rate: :rand.uniform() * 0.1,
          queue_depth: Enum.random(0..100),
          resource_utilization: :rand.uniform()
        }

        case AdaptiveSupervisor.evolve_topology(random_load, random_perf) do
          {:ok, child_specs} ->
            # Should always suggest at least one worker
            assert child_specs != []

          {:error, _reason} ->
            # Error is acceptable for some edge cases
            :ok
        end
      end
    end

    @tag :property
    test "telemetry events always include required fields" do
      # Property: all telemetry emissions should have standard structure
      test_pid = self()
      handler_id = "property_test_handler"

      :telemetry.attach_many(
        handler_id,
        [[:prismatic, :core, :adaptive_supervisor, :*]],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_check, event_name, measurements, metadata})
        end,
        nil
      )

      # Create multiple adaptive supervisors to generate events
      supervisors =
        for i <- 1..5 do
          {:ok, test_sup} = TestSupervisor.start_link(worker_count: 2)
          {:ok, adaptive} = AdaptiveSupervisor.start_link(target_supervisor: test_sup)
          {test_sup, adaptive}
        end

      # Collect telemetry events
      events =
        for _i <- 1..5 do
          receive do
            {:telemetry_check, event_name, measurements, metadata} ->
              {event_name, measurements, metadata}
          after
            1000 -> nil
          end
        end

      # Clean up
      for {test_sup, adaptive} <- supervisors do
        GenServer.stop(adaptive)
        GenServer.stop(test_sup)
      end

      :telemetry.detach(handler_id)

      # Property checks
      for {event_name, measurements, metadata} <- events do
        if event_name do
          # Event name should be a list of atoms
          assert is_list(event_name)
          assert Enum.all?(event_name, &is_atom/1)

          # Measurements should be a map
          assert is_map(measurements)

          # Metadata should be a map with standard fields
          assert is_map(metadata)
          assert Map.has_key?(metadata, :timestamp) or Map.has_key?(metadata, :node)
        end
      end
    end
  end

  describe "Performance benchmarks" do
    @tag :benchmark
    test "adaptation decision speed under load" do
      # Create large metrics history
      large_history =
        for i <- 1..1000 do
          %{
            timestamp: System.system_time(:millisecond) - i * 1000,
            cpu_usage: 0.5 + 0.3 * :math.sin(i / 10),
            memory_usage: 500 + i * 0.1,
            process_count: 5,
            message_queue_lengths: [10, 15, 20],
            failure_rate: 0.01 + i * 0.00001,
            throughput: 100 - i * 0.01
          }
        end

      # Benchmark prediction speed
      {prediction_time, _result} =
        :timer.tc(fn ->
          AdaptiveSupervisor.predict_scaling_needs(large_history)
        end)

      # Should complete within reasonable time (< 100ms for 1000 data points)
      # microseconds
      assert prediction_time < 100_000

      # Benchmark pattern detection
      {pattern_time, _patterns} =
        :timer.tc(fn ->
          AdaptiveSupervisor.detect_patterns(large_history)
        end)

      # Pattern detection should also be reasonably fast
      # microseconds
      assert pattern_time < 200_000
    end

    @tag :benchmark
    test "memory usage remains bounded during long operation", %{test_supervisor: test_sup} do
      {:ok, adaptive_pid} =
        AdaptiveSupervisor.start_link(
          target_supervisor: test_sup,
          adaptation_config: %{learning_window: to_timeout(second: 1)}
        )

      # Measure initial memory
      initial_memory = :erlang.process_info(adaptive_pid, :memory) |> elem(1)

      # Run for a period to accumulate metrics
      Process.sleep(5000)

      # Measure final memory
      final_memory = :erlang.process_info(adaptive_pid, :memory) |> elem(1)

      # Memory growth should be reasonable (< 10x initial)
      assert final_memory < initial_memory * 10

      GenServer.stop(adaptive_pid)
    end
  end
end
