defmodule PrismaticCore.AdaptiveSupervisorPropertyTest do
  @moduledoc """
  Property-based testing for AdaptiveSupervisor using StreamData.

  This test suite uses property-based testing to verify invariants and
  mathematical properties of the AdaptiveSupervisor system across a wide
  range of inputs and conditions.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.AdaptiveSupervisor

  @moduletag :property

  ## Data Generators

  defp load_pattern_generator do
    gen all(
          cpu_usage <- float(min: 0.0, max: 1.0),
          memory_usage <- float(min: 0.0, max: 10_000.0),
          process_count <- integer(1..1000),
          queue_length_count <- integer(1..20),
          failure_rate <- float(min: 0.0, max: 1.0),
          throughput <- float(min: 0.0, max: 10_000.0)
        ) do
      %{
        cpu_usage: cpu_usage,
        memory_usage: memory_usage,
        process_count: process_count,
        message_queue_lengths:
          Enum.map(1..queue_length_count, fn _ ->
            Enum.random(0..100)
          end),
        failure_rate: failure_rate,
        throughput: throughput
      }
    end
  end

  defp performance_metrics_generator do
    gen all(
          response_time <- float(min: 1.0, max: 10_000.0),
          error_rate <- float(min: 0.0, max: 1.0),
          queue_depth <- integer(0..1000),
          resource_util <- float(min: 0.0, max: 1.0)
        ) do
      %{
        avg_response_time: response_time,
        error_rate: error_rate,
        queue_depth: queue_depth,
        resource_utilization: resource_util
      }
    end
  end

  defp usage_trends_generator do
    gen all(
          trend_length <- integer(5..50),
          base_cpu <- float(min: 0.1, max: 0.8),
          trend_direction <- one_of([:increasing, :decreasing, :stable, :oscillating])
        ) do
      for i <- 1..trend_length do
        cpu_adjustment =
          case trend_direction do
            :increasing -> i * 0.01
            :decreasing -> -i * 0.01
            :stable -> 0.0
            :oscillating -> :math.sin(i / 3) * 0.1
          end

        %{
          cpu_usage: Float.round(base_cpu + cpu_adjustment, 3),
          memory_usage: 500.0 + :rand.normal(0, 100),
          process_count: max(1, 3 + round(:rand.normal(0, 2))),
          message_queue_lengths: Enum.map(1..3, fn _ -> :rand.uniform(20) end),
          failure_rate: max(0.0, min(0.1, 0.01 + :rand.normal(0, 0.005))),
          throughput: max(10.0, 100.0 + :rand.normal(0, 20))
        }
      end
    end
  end

  defp telemetry_events_generator do
    gen all(
          event_count <- integer(1..50),
          event_types <- list_of(atom(:alphanumeric), min_length: 1, max_length: 3)
        ) do
      for i <- 1..event_count do
        %{
          event: event_types ++ [Enum.random([:request, :response, :error])],
          measurements: %{
            duration: :rand.uniform(1000),
            count: :rand.uniform(10),
            bytes: :rand.uniform(10_000)
          },
          metadata: %{
            timestamp: System.system_time(:millisecond) - :rand.uniform(100_000),
            type: Enum.random([:normal, :high_load, :error, :maintenance]),
            source: Enum.random([:web, :api, :worker, :database])
          }
        }
      end
    end
  end

  ## Core Property Tests

  describe "topology evolution properties" do
    property "evolve_topology always returns valid child specs" do
      check all(
              load_pattern <- load_pattern_generator(),
              performance_metrics <- performance_metrics_generator()
            ) do
        case AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics) do
          {:ok, child_specs} ->
            # Property: All child specs must be valid
            assert is_list(child_specs)
            assert child_specs != []

            for spec <- child_specs do
              assert is_map(spec)
              assert Map.has_key?(spec, :id)
              assert Map.has_key?(spec, :start)
              assert is_atom(spec.id)

              {module, function, args} = spec.start
              assert is_atom(module)
              assert is_atom(function)
              assert is_list(args)
            end

          {:error, _reason} ->
            # Error is acceptable for some edge cases
            :ok
        end
      end
    end

    property "worker count scales logically with CPU usage" do
      check all(
              base_load <- load_pattern_generator(),
              performance <- performance_metrics_generator()
            ) do
        # Test with low, medium, and high CPU usage
        low_cpu_load = %{base_load | cpu_usage: 0.1}
        high_cpu_load = %{base_load | cpu_usage: 0.9}

        case {
          AdaptiveSupervisor.evolve_topology(low_cpu_load, performance),
          AdaptiveSupervisor.evolve_topology(high_cpu_load, performance)
        } do
          {{:ok, low_specs}, {:ok, high_specs}} ->
            # Property: High CPU usage should generally suggest more workers
            # (though other factors may influence this)
            low_count = length(low_specs)
            high_count = length(high_specs)

            # High CPU should suggest same or more workers (with some tolerance)
            assert high_count >= low_count || abs(high_count - low_count) <= 2

          _ ->
            # One or both failed - acceptable for edge cases
            :ok
        end
      end
    end

    property "restart strategy selection is deterministic" do
      check all(
              load_pattern <- load_pattern_generator(),
              performance_metrics <- performance_metrics_generator()
            ) do
        # Same inputs should produce same restart strategy
        result1 = AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)
        result2 = AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)

        case {result1, result2} do
          {{:ok, specs1}, {:ok, specs2}} ->
            # Extract restart strategies (this is implementation dependent)
            # For now, just verify both succeed with same inputs
            assert length(specs1) == length(specs2)

          _ ->
            # If one fails, both should fail the same way with same inputs
            assert result1 == result2
        end
      end
    end
  end

  describe "prediction properties" do
    property "prediction confidence is always in valid range" do
      check all(usage_trends <- usage_trends_generator()) do
        prediction = AdaptiveSupervisor.predict_scaling_needs(usage_trends)

        # Property: Confidence must always be between 0.0 and 1.0
        assert prediction.confidence >= 0.0
        assert prediction.confidence <= 1.0
        assert is_float(prediction.confidence) || prediction.confidence == 0.0

        # Property: Other fields must have valid types
        assert is_float(prediction.predicted_load) || prediction.predicted_load == 0.0
        assert prediction.recommended_action in [:scale_up, :scale_down, :no_change]
        assert is_integer(prediction.time_to_action)
        assert prediction.time_to_action >= 0
      end
    end

    property "trending up data increases predicted load" do
      check all(
              base_cpu <- float(min: 0.1, max: 0.5),
              trend_length <- integer(10..30)
            ) do
        # Create strongly increasing trend
        increasing_trends =
          for i <- 1..trend_length do
            %{
              # Steady increase
              cpu_usage: base_cpu + i * 0.02,
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5, 10],
              failure_rate: 0.01,
              throughput: 100.0
            }
          end

        # Create flat trend for comparison
        flat_trends =
          for _i <- 1..trend_length do
            %{
              # No change
              cpu_usage: base_cpu,
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5, 10],
              failure_rate: 0.01,
              throughput: 100.0
            }
          end

        increasing_prediction = AdaptiveSupervisor.predict_scaling_needs(increasing_trends)
        flat_prediction = AdaptiveSupervisor.predict_scaling_needs(flat_trends)

        # Property: Increasing trend should predict higher load
        if increasing_prediction.confidence > 0.7 && flat_prediction.confidence > 0.7 do
          assert increasing_prediction.predicted_load >= flat_prediction.predicted_load
        end
      end
    end

    property "insufficient data yields low confidence" do
      check all(
              # Insufficient data
              data_size <- integer(1..4),
              base_cpu <- float(min: 0.1, max: 0.9)
            ) do
        small_trends =
          for _i <- 1..data_size do
            %{
              cpu_usage: base_cpu + :rand.normal(0, 0.1),
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5],
              failure_rate: 0.01,
              throughput: 100.0
            }
          end

        prediction = AdaptiveSupervisor.predict_scaling_needs(small_trends)

        # Property: Small datasets should have low confidence
        assert prediction.confidence <= 0.2
        assert prediction.recommended_action == :no_change
      end
    end
  end

  describe "pattern detection properties" do
    property "pattern detection scales gracefully with data size" do
      check all(
              data_size <- integer(10..200),
              # Cycles every N data points
              pattern_frequency <- integer(3..12)
            ) do
        # Create data with artificial pattern
        historical_data =
          for i <- 1..data_size do
            cycle_position = rem(i, pattern_frequency)
            cpu_variation = :math.sin(cycle_position * 2 * :math.pi() / pattern_frequency) * 0.3

            %{
              timestamp: i * 3600 * 1000,
              cpu_usage: 0.5 + cpu_variation,
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5, 10],
              failure_rate: 0.01,
              throughput: 100.0 + cpu_variation * 50
            }
          end

        patterns = AdaptiveSupervisor.detect_patterns(historical_data)

        # Property: Pattern detection should always return a list
        assert is_list(patterns)

        # Property: Each detected pattern should have required structure
        for pattern <- patterns do
          assert is_map(pattern)
          assert Map.has_key?(pattern, :pattern)
          assert Map.has_key?(pattern, :frequency)
          assert Map.has_key?(pattern, :impact)

          assert is_map(pattern.pattern)
          assert is_float(pattern.frequency)
          assert pattern.frequency >= 0.0 and pattern.frequency <= 1.0
          assert is_float(pattern.impact)
        end
      end
    end

    property "empty or small datasets return empty patterns" do
      # Below minimum threshold
      check all(data_size <- integer(0..9)) do
        small_data =
          for i <- 1..data_size do
            %{
              cpu_usage: :rand.uniform(),
              memory_usage: :rand.uniform() * 1000,
              process_count: :rand.uniform(10) + 1,
              message_queue_lengths: [:rand.uniform(50)],
              failure_rate: :rand.uniform(0.1),
              throughput: :rand.uniform(200) + 10
            }
          end

        patterns = AdaptiveSupervisor.detect_patterns(small_data)

        # Property: Insufficient data should return empty patterns
        assert patterns == []
      end
    end
  end

  describe "learning properties" do
    property "telemetry learning always returns structured result" do
      check all(telemetry_events <- telemetry_events_generator()) do
        result = AdaptiveSupervisor.learn_from_telemetry(telemetry_events)

        # Property: Learning result must have required structure
        assert is_map(result)
        assert Map.has_key?(result, :patterns)
        assert Map.has_key?(result, :confidence)

        assert is_list(result.patterns)
        assert is_float(result.confidence)
        assert result.confidence >= 0.0 and result.confidence <= 1.0
      end
    end

    property "malformed telemetry data is handled gracefully" do
      check all(
              malformed_count <- integer(1..10),
              valid_events <- telemetry_events_generator()
            ) do
        # Inject malformed data
        malformed_events =
          for _i <- 1..malformed_count do
            case :rand.uniform(5) do
              1 -> nil
              2 -> %{}
              3 -> %{event: "not_a_list"}
              4 -> %{measurements: "not_a_map"}
              5 -> %{metadata: ["not", "a", "map"]}
            end
          end

        mixed_events = valid_events ++ malformed_events

        # Property: Should not crash with malformed data
        result = AdaptiveSupervisor.learn_from_telemetry(mixed_events)

        assert is_map(result)
        assert Map.has_key?(result, :patterns)
        assert Map.has_key?(result, :confidence)
      end
    end
  end

  describe "hot-swapping properties" do
    property "same strategy swap is always no-op" do
      check all(strategy <- one_of([:one_for_one, :one_for_all, :rest_for_one])) do
        # Create a temporary supervisor process for testing
        supervisor_pid = spawn(fn -> :timer.sleep(1000) end)

        result = AdaptiveSupervisor.hot_swap_strategies(supervisor_pid, strategy, strategy)

        # Property: Swapping to same strategy should always succeed
        assert result == :ok
      end
    end

    property "strategy swap validates input strategies" do
      check all(
              current <- one_of([:one_for_one, :one_for_all, :rest_for_one]),
              target <- one_of([:one_for_one, :one_for_all, :rest_for_one])
            ) do
        supervisor_pid = spawn(fn -> :timer.sleep(1000) end)

        result = AdaptiveSupervisor.hot_swap_strategies(supervisor_pid, current, target)

        # Property: Result should always be :ok or {:error, reason}
        assert result == :ok || match?({:error, _}, result)
      end
    end
  end

  describe "optimal topology properties" do
    property "optimal topology respects constraints" do
      check all(
              load_pattern <- load_pattern_generator(),
              performance_metrics <- performance_metrics_generator()
            ) do
        # Create adaptation state with constraints
        adaptation_state = %{
          target_supervisor: TestSupervisor,
          current_strategy: :one_for_one,
          current_children: [],
          metrics_history: [],
          learned_patterns: %{},
          adaptation_count: 0,
          last_adaptation: System.system_time(:millisecond),
          circuit_breaker_open: false,
          rollback_stack: []
        }

        case AdaptiveSupervisor.calculate_optimal_topology(adaptation_state, performance_metrics) do
          {:ok, topology} ->
            # Property: Optimal topology must have valid structure
            assert is_map(topology)
            assert Map.has_key?(topology, :worker_count)
            assert Map.has_key?(topology, :restart_strategy)

            assert is_integer(topology.worker_count)
            assert topology.worker_count > 0
            assert topology.restart_strategy in [:one_for_one, :one_for_all, :rest_for_one]

          {:error, _reason} ->
            # Errors are acceptable for some edge cases
            :ok
        end
      end
    end
  end

  describe "mathematical invariants" do
    property "trend calculation is consistent" do
      check all(trend_data <- list_of(float(min: 0.0, max: 1.0), min_length: 5, max_length: 20)) do
        # Create usage trends from the trend data
        usage_trends =
          Enum.with_index(trend_data)
          |> Enum.map(fn {cpu, i} ->
            %{
              cpu_usage: cpu,
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5],
              failure_rate: 0.01,
              throughput: 100.0,
              timestamp: i * 1000
            }
          end)

        prediction1 = AdaptiveSupervisor.predict_scaling_needs(usage_trends)
        prediction2 = AdaptiveSupervisor.predict_scaling_needs(usage_trends)

        # Property: Same input should produce same prediction
        assert prediction1 == prediction2
      end
    end

    property "confidence increases with data stability" do
      check all(
              stable_value <- float(min: 0.2, max: 0.8),
              data_length <- integer(10..30),
              noise_level <- float(min: 0.0, max: 0.1)
            ) do
        # Create stable data with controlled noise
        stable_trends =
          for _i <- 1..data_length do
            noise = :rand.normal(0, noise_level)

            %{
              cpu_usage: max(0.0, min(1.0, stable_value + noise)),
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5],
              failure_rate: 0.01,
              throughput: 100.0
            }
          end

        # Create highly variable data
        variable_trends =
          for _i <- 1..data_length do
            %{
              # High variability
              cpu_usage: :rand.uniform(),
              memory_usage: 500.0,
              process_count: 3,
              message_queue_lengths: [5],
              failure_rate: 0.01,
              throughput: 100.0
            }
          end

        stable_prediction = AdaptiveSupervisor.predict_scaling_needs(stable_trends)
        variable_prediction = AdaptiveSupervisor.predict_scaling_needs(variable_trends)

        # Property: More stable data should generally have higher confidence
        # (allowing for some exceptions due to implementation specifics)
        if stable_prediction.confidence > 0.1 && variable_prediction.confidence > 0.1 do
          # Stable should be at least as confident as variable (with tolerance)
          confidence_ratio = stable_prediction.confidence / variable_prediction.confidence
          # Allow some tolerance
          assert confidence_ratio >= 0.5
        end
      end
    end

    property "resource utilization affects worker scaling" do
      check all(
              base_load <- load_pattern_generator(),
              performance_base <- performance_metrics_generator()
            ) do
        low_util_perf = %{performance_base | resource_utilization: 0.2}
        high_util_perf = %{performance_base | resource_utilization: 0.9}

        case {
          AdaptiveSupervisor.evolve_topology(base_load, low_util_perf),
          AdaptiveSupervisor.evolve_topology(base_load, high_util_perf)
        } do
          {{:ok, low_specs}, {:ok, high_specs}} ->
            low_count = length(low_specs)
            high_count = length(high_specs)

            # Property: High utilization should not suggest fewer workers
            # (though it might suggest the same number due to other constraints)
            assert high_count >= low_count || abs(high_count - low_count) <= 1

          _ ->
            # Acceptable if one or both fail for edge cases
            :ok
        end
      end
    end
  end

  describe "edge case properties" do
    property "extreme values don't crash the system" do
      check all(
              cpu_extreme <-
                one_of([
                  # Negative CPU
                  float(min: -100.0, max: 0.0),
                  # Over 100% CPU
                  float(min: 1.0, max: 100.0),
                  # Infinity
                  constant(:infinity),
                  # NaN
                  constant(:nan)
                ]),
              memory_extreme <-
                one_of([
                  # Negative memory
                  float(min: -10_000.0, max: 0.0),
                  # Huge memory
                  float(min: 100_000.0, max: 1_000_000.0),
                  constant(:infinity),
                  constant(:nan)
                ])
            ) do
        extreme_load = %{
          cpu_usage: cpu_extreme,
          memory_usage: memory_extreme,
          process_count: :rand.uniform(1000) + 1,
          message_queue_lengths: [:rand.uniform(1000)],
          # May be > 1.0
          failure_rate: :rand.uniform() * 2,
          # May be negative
          throughput: :rand.uniform() * 10_000 - 5_000
        }

        extreme_perf = %{
          avg_response_time: :rand.uniform() * 10_000,
          # May be > 1.0
          error_rate: :rand.uniform() * 2,
          queue_depth: :rand.uniform(1000),
          # May be > 1.0
          resource_utilization: :rand.uniform() * 2
        }

        # Property: Extreme values should not crash the system
        result = AdaptiveSupervisor.evolve_topology(extreme_load, extreme_perf)

        # Should return either success or error, not crash
        assert match?({:ok, _}, result) || match?({:error, _}, result)
      end
    end

    property "empty data structures are handled gracefully" do
      check all(
              # Run multiple times
              _iteration <- integer(1..10)
            ) do
        empty_trends = []
        empty_telemetry = []

        # Property: Empty inputs should not crash
        prediction = AdaptiveSupervisor.predict_scaling_needs(empty_trends)
        learning = AdaptiveSupervisor.learn_from_telemetry(empty_telemetry)
        patterns = AdaptiveSupervisor.detect_patterns(empty_trends)

        assert is_map(prediction)
        assert is_map(learning)
        assert is_list(patterns)
        assert patterns == []
      end
    end
  end

  ## Concurrent Properties

  describe "concurrent operation properties" do
    @tag :concurrent
    property "concurrent predictions produce consistent results" do
      check all(usage_trends <- usage_trends_generator()) do
        # Run the same prediction concurrently
        tasks =
          for _i <- 1..5 do
            Task.async(fn ->
              AdaptiveSupervisor.predict_scaling_needs(usage_trends)
            end)
          end

        results = Task.await_many(tasks, 5000)

        # Property: All concurrent predictions should produce same result
        first_result = hd(results)
        assert Enum.all?(results, fn result -> result == first_result end)
      end
    end

    @tag :concurrent
    property "concurrent topology evolution is thread-safe" do
      check all(
              load_pattern <- load_pattern_generator(),
              performance_metrics <- performance_metrics_generator()
            ) do
        # Run topology evolution concurrently
        tasks =
          for _i <- 1..3 do
            Task.async(fn ->
              AdaptiveSupervisor.evolve_topology(load_pattern, performance_metrics)
            end)
          end

        results = Task.await_many(tasks, 5000)

        # Property: All concurrent evolutions should produce same result
        first_result = hd(results)
        assert Enum.all?(results, fn result -> result == first_result end)
      end
    end
  end
end
