defmodule Prismatic.NestedLoopTest do
  use ExUnit.Case, async: true

  alias Prismatic.NestedLoop
  alias Prismatic.NestedLoop.{CircuitBreaker, Executor, Telemetry}

  describe "unified nested loop behavior" do
    test "executes simple nested workflow successfully" do
      levels = [
        %{
          name: :level1,
          handler: fn input, context ->
            {:continue, %{result: input * 2}, context}
          end
        },
        %{
          name: :level2,
          handler: fn %{result: result}, context ->
            {:complete, result + 10}
          end
        }
      ]

      assert {:ok, [%{result: 20}, 30]} = NestedLoop.execute_nested(levels, 10)
    end

    test "respects maximum depth limits" do
      deep_levels = Enum.map(1..15, fn i ->
        %{
          name: :"level#{i}",
          handler: fn input, context ->
            {:continue, input + 1, context}
          end
        }
      end)

      # Should hit max depth limit (default 10)
      assert {:error, {:max_depth_exceeded, _partial_results}} =
        NestedLoop.execute_nested(deep_levels, 0)
    end

    test "handles early completion correctly" do
      levels = [
        %{
          name: :level1,
          handler: fn input, context ->
            {:continue, input * 2, context}
          end
        },
        %{
          name: :level2,
          handler: fn input, context ->
            {:complete, input + 100}  # Complete early
          end
        },
        %{
          name: :level3,
          handler: fn _input, _context ->
            # This should never be reached
            flunk("Level 3 should not be executed")
          end
        }
      ]

      assert {:ok, [20, 120]} = NestedLoop.execute_nested(levels, 10)
    end

    test "propagates errors correctly" do
      levels = [
        %{
          name: :level1,
          handler: fn input, context ->
            {:continue, input, context}
          end
        },
        %{
          name: :level2,
          handler: fn _input, _context ->
            {:error, :something_went_wrong}
          end
        }
      ]

      assert {:error, {:process_failed, :level2, :something_went_wrong}} =
        NestedLoop.execute_nested(levels, 10)
    end

    test "calculates optimal depth based on system conditions" do
      # Test with normal conditions
      optimal_depth = NestedLoop.calculate_optimal_depth(15)
      assert is_integer(optimal_depth)
      assert optimal_depth <= 15
      assert optimal_depth > 0
    end
  end

  describe "circuit breaker protection" do
    test "protects against timeout" do
      slow_execution = fn ->
        # Simulate slow nested loop
        :timer.sleep(100)
        {:ok, :result}
      end

      assert {:error, :timeout} =
        CircuitBreaker.protect(slow_execution, timeout: 50)
    end

    test "handles circuit breaker states" do
      {:ok, breaker} = CircuitBreaker.start_link(
        name: :test_breaker,
        failure_threshold: 2,
        recovery_timeout: 100
      )

      # Should work normally first time
      success_fn = fn -> {:ok, :success} end
      assert {:ok, :success} = CircuitBreaker.protect(success_fn, breaker: :test_breaker)

      # Cause failures to open circuit
      failure_fn = fn -> {:error, :failure} end
      assert {:error, :failure} = CircuitBreaker.protect(failure_fn, breaker: :test_breaker)
      assert {:error, :failure} = CircuitBreaker.protect(failure_fn, breaker: :test_breaker)

      # Circuit should now be open
      assert {:error, :circuit_breaker_open} =
        CircuitBreaker.protect(success_fn, breaker: :test_breaker)

      GenServer.stop(breaker)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events during execution" do
      # Attach test handler
      test_pid = self()
      handler_id = "test-nested-loop-handler"

      :telemetry.attach(
        handler_id,
        [:prismatic, :nested_loop, :execution, :start],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        %{}
      )

      levels = [
        %{
          name: :test_level,
          handler: fn input, context ->
            {:complete, input}
          end
        }
      ]

      NestedLoop.execute_nested(levels, :test_input)

      # Should receive telemetry event
      assert_receive {:telemetry_event, [:prismatic, :nested_loop, :execution, :start], _measurements, metadata}
      assert Map.has_key?(metadata, :execution_id)

      :telemetry.detach(handler_id)
    end
  end

  describe "psychological transformation pattern" do
    test "executes six nested loops pattern" do
      # Simplified version of the six nested loops
      transformation_result = NestedLoop.Examples.psychological_transformation(
        %{client: "test", issue: "confidence"},
        %{goal: "increased_confidence"}
      )

      assert {:ok, result} = transformation_result
      assert Map.has_key?(result, :integrated)
    end
  end

  describe "operational intelligence pattern" do
    test "executes nested persona loops" do
      operation_context = %{
        mission_type: :intelligence_gathering,
        target: "test_target",
        clearance_level: :classified
      }

      mission_objective = %{
        primary: :gather_intelligence,
        secondary: :remain_undetected
      }

      operation_result = NestedLoop.Examples.intelligence_operation(
        operation_context,
        mission_objective
      )

      assert {:ok, result} = operation_result
      assert result.mission_status == :completed
      assert Map.has_key?(result, :intelligence)
    end
  end

  describe "technical recursive processing" do
    test "processes complex data structures" do
      data_structure = %{
        type: :tree,
        nodes: [
          %{id: 1, children: [2, 3]},
          %{id: 2, children: []},
          %{id: 3, children: [4]},
          %{id: 4, children: []}
        ]
      }

      optimization_target = :memory_efficiency

      processing_result = NestedLoop.Examples.technical_processing(
        data_structure,
        optimization_target
      )

      assert {:ok, result} = processing_result
      assert Map.has_key?(result, :optimized)
    end
  end

  describe "epistemic nested loops" do
    test "handles uncertainty-aware processing" do
      evidence = [
        %{type: :observation, confidence: 0.8, data: "evidence_a"},
        %{type: :measurement, confidence: 0.9, data: "evidence_b"},
        %{type: :testimony, confidence: 0.6, data: "evidence_c"}
      ]

      hypothesis = %{
        claim: "test_hypothesis",
        prior_probability: 0.5
      }

      analysis_result = NestedLoop.Examples.epistemic_analysis(evidence, hypothesis)

      assert {:ok, result} = analysis_result
      assert Map.has_key?(result, :final_confidence)
      assert Map.has_key?(result, :uncertainty)
      assert Map.has_key?(result, :confidence_intervals)
    end

    test "skips deeper levels when confidence is sufficient" do
      # High confidence evidence should skip some deeper analysis
      high_confidence_evidence = [
        %{type: :direct_measurement, confidence: 0.95, data: "strong_evidence"}
      ]

      hypothesis = %{claim: "well_supported_hypothesis", prior_probability: 0.8}

      analysis_result = NestedLoop.Examples.epistemic_analysis(
        high_confidence_evidence,
        hypothesis
      )

      assert {:ok, result} = analysis_result
      # Should complete faster with high confidence
      assert result.final_confidence > 0.8
    end
  end

  describe "adaptive optimization" do
    test "adjusts depth based on system resources" do
      # Test that depth calculation adapts to available resources
      base_depth = 20
      optimal = NestedLoop.calculate_optimal_depth(base_depth)

      # Should be less than or equal to base depth
      assert optimal <= base_depth
      assert optimal > 0
    end

    test "handles memory pressure gracefully" do
      # This would be more sophisticated in production
      # with actual memory monitoring
      levels = create_memory_intensive_levels(10)

      # Should not crash the system
      result = NestedLoop.execute_nested(levels, :test_input, max_depth: 5)

      # Should either succeed or fail gracefully
      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
        {:timeout, _} -> :ok
      end
    end
  end

  # Helper functions

  defp create_memory_intensive_levels(count) do
    Enum.map(1..count, fn i ->
      %{
        name: :"memory_level_#{i}",
        handler: fn input, context ->
          # Simulate some memory usage
          data = String.duplicate("x", 1000)
          {:continue, %{input: input, data: data, level: i}, context}
        end
      }
    end)
  end
end
