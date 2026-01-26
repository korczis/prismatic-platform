defmodule PrismaticBifurcation.Supreme.NABLAPipelineIntegrationBenchmarkTest do
  @moduledoc """
  Benchmark tests for NABLA 16-Level Epistemic Pipeline Integration.

  Measures performance characteristics across:
  - Full pipeline processing (all 16 levels)
  - Partial pipeline processing (to specific levels)
  - Axiom validation overhead
  - Concurrent pipeline execution
  - Large-scale processing

  **Performance Targets (ARCHER SUPREME)**:
  - Full 16-level pipeline: < 50ms per detection
  - Partial pipeline (L0-L7): < 20ms per detection
  - Axiom validation: < 5ms per detection
  - Concurrent throughput: > 20 detections/sec
  - Memory efficiency: < 10MB per pipeline execution
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Supreme.NABLAPipelineIntegration

  @moduletag :benchmark
  @moduletag :nabla_pipeline
  @moduletag timeout: 300_000

  # ============================================================================
  # Full Pipeline Benchmarks
  # ============================================================================

  describe "Full Pipeline Performance" do
    test "benchmark: full 16-level pipeline processing time" do
      detection = valid_detection_fixture()
      context = minimal_context()

      # Warmup
      {:ok, _} = NABLAPipelineIntegration.process_full_pipeline(detection, context)

      # Benchmark
      iterations = 100
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..iterations, fn _ ->
        {:ok, _result} = NABLAPipelineIntegration.process_full_pipeline(detection, context)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time
      avg_time = total_time / iterations

      IO.puts("\n[BENCHMARK] Full 16-Level Pipeline")
      IO.puts("  Iterations: #{iterations}")
      IO.puts("  Total Time: #{total_time}ms")
      IO.puts("  Average Time: #{Float.round(avg_time, 2)}ms per detection")
      IO.puts("  Throughput: #{Float.round(1000.0 / avg_time, 1)} detections/sec")

      # Assert performance target
      assert avg_time < 50, "Full pipeline should process in < 50ms, got #{avg_time}ms"
    end

    test "benchmark: pipeline with different bifurcation types" do
      types = [:hopf, :saddle_node, :pitchfork, :crisis, :codimension2]

      results =
        Enum.map(types, fn bif_type ->
          detection = valid_detection_fixture(%{bifurcation_type: bif_type})

          start_time = System.monotonic_time(:millisecond)

          Enum.each(1..50, fn _ ->
            {:ok, _} = NABLAPipelineIntegration.process_full_pipeline(detection)
          end)

          end_time = System.monotonic_time(:millisecond)
          avg_time = (end_time - start_time) / 50.0

          {bif_type, avg_time}
        end)

      IO.puts("\n[BENCHMARK] Pipeline by Bifurcation Type")

      Enum.each(results, fn {type, avg_time} ->
        IO.puts("  #{type}: #{Float.round(avg_time, 2)}ms avg")
      end)

      # All types should process efficiently
      Enum.each(results, fn {type, avg_time} ->
        assert avg_time < 50, "#{type} should process in < 50ms, got #{avg_time}ms"
      end)
    end

    test "benchmark: memory usage during pipeline" do
      detection = valid_detection_fixture()

      # Force GC before measurement
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:processes)

      # Process multiple times
      Enum.each(1..100, fn _ ->
        {:ok, _} = NABLAPipelineIntegration.process_full_pipeline(detection)
      end)

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:processes)
      memory_growth = (final_memory - initial_memory) / 1024 / 1024

      IO.puts("\n[BENCHMARK] Memory Usage")
      IO.puts("  Initial Memory: #{Float.round(initial_memory / 1024 / 1024, 2)}MB")
      IO.puts("  Final Memory: #{Float.round(final_memory / 1024 / 1024, 2)}MB")
      IO.puts("  Memory Growth: #{Float.round(memory_growth, 2)}MB")

      # Should not have excessive memory growth
      assert memory_growth < 100, "Memory growth should be < 100MB, got #{memory_growth}MB"
    end
  end

  # ============================================================================
  # Partial Pipeline Benchmarks
  # ============================================================================

  describe "Partial Pipeline Performance" do
    test "benchmark: processing time by level" do
      detection = valid_detection_fixture()

      levels = [
        {:l0_raw_perception, "L0 (Raw Perception)"},
        {:l3_emotional_modulation, "L3 (Emotional Modulation)"},
        {:l7_paradox_mapping, "L7 (Paradox Mapping)"},
        {:l10_belief_decomposition, "L10 (Belief Decomposition)"},
        {:l13_formal_validation, "L13 (Formal Validation)"},
        {:l_con_consciousness_gate, "L-Con (Consciousness Gate)"}
      ]

      IO.puts("\n[BENCHMARK] Partial Pipeline Processing")

      results =
        Enum.map(levels, fn {level, name} ->
          start_time = System.monotonic_time(:millisecond)

          Enum.each(1..100, fn _ ->
            {:ok, _} = NABLAPipelineIntegration.process_to_level(detection, level)
          end)

          end_time = System.monotonic_time(:millisecond)
          avg_time = (end_time - start_time) / 100.0

          IO.puts("  #{name}: #{Float.round(avg_time, 2)}ms avg")

          {level, avg_time}
        end)

      # Early levels should be faster than later levels
      {_, l0_time} = List.first(results)
      {_, lcon_time} = List.last(results)

      assert lcon_time > l0_time, "Consciousness gate should take longer than raw perception"
    end

    test "benchmark: incremental level processing overhead" do
      detection = valid_detection_fixture()

      # Measure time to process each level individually
      all_levels = [
        :l0_raw_perception,
        :l1_belief_formation,
        :l2_recursive_belief,
        :l3_emotional_modulation,
        :l4_contradiction_detect,
        :l5_social_inference,
        :l6_metacognitive_echo,
        :l7_paradox_mapping,
        :l8_ethical_resonance,
        :l9_self_modeling,
        :l10_belief_decomposition,
        :l11_pattern_recognition,
        :l12_philosophical_override,
        :l13_formal_validation,
        :l_meta_cognitive_loop,
        :l_con_consciousness_gate
      ]

      cumulative_times =
        Enum.map(all_levels, fn level ->
          start_time = System.monotonic_time(:microsecond)

          Enum.each(1..50, fn _ ->
            {:ok, _} = NABLAPipelineIntegration.process_to_level(detection, level)
          end)

          end_time = System.monotonic_time(:microsecond)
          avg_time_us = (end_time - start_time) / 50.0

          {level, avg_time_us / 1000.0}
        end)

      IO.puts("\n[BENCHMARK] Incremental Processing Times")

      Enum.each(cumulative_times, fn {level, time_ms} ->
        IO.puts("  #{level}: #{Float.round(time_ms, 3)}ms")
      end)

      # Calculate per-level overhead
      level_overheads =
        cumulative_times
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [{_l1, t1}, {l2, t2}] ->
          {l2, t2 - t1}
        end)

      IO.puts("\n[BENCHMARK] Per-Level Overhead")

      Enum.each(level_overheads, fn {level, overhead} ->
        IO.puts("  #{level}: #{Float.round(overhead, 3)}ms")
      end)
    end
  end

  # ============================================================================
  # Axiom Validation Benchmarks
  # ============================================================================

  describe "Axiom Validation Performance" do
    test "benchmark: axiom validation overhead" do
      detection = valid_detection_fixture()

      iterations = 1000
      start_time = System.monotonic_time(:microsecond)

      Enum.each(1..iterations, fn _ ->
        NABLAPipelineIntegration.validate_axioms(detection)
      end)

      end_time = System.monotonic_time(:microsecond)
      total_time = (end_time - start_time) / 1000.0
      avg_time = total_time / iterations

      IO.puts("\n[BENCHMARK] Axiom Validation")
      IO.puts("  Iterations: #{iterations}")
      IO.puts("  Total Time: #{Float.round(total_time, 2)}ms")
      IO.puts("  Average Time: #{Float.round(avg_time, 3)}ms per validation")
      IO.puts("  Throughput: #{Float.round(1000.0 / avg_time, 0)} validations/sec")

      # Axiom validation should be very fast
      assert avg_time < 5, "Axiom validation should be < 5ms, got #{avg_time}ms"
    end

    test "benchmark: validation with different compliance levels" do
      # Compliant detection
      compliant = valid_detection_fixture()

      # Non-compliant detections
      single_signal = valid_detection_fixture(%{
        signals: [%{data: "single", timestamp: DateTime.utc_now(), source: "src1"}]
      })

      missing_timestamps = valid_detection_fixture(%{
        signals: [
          %{data: "s1", source: "src1"},
          %{data: "s2", source: "src2"}
        ]
      })

      detections = [
        {"Compliant", compliant},
        {"Single Signal", single_signal},
        {"Missing Timestamps", missing_timestamps}
      ]

      IO.puts("\n[BENCHMARK] Axiom Validation by Compliance")

      Enum.each(detections, fn {name, detection} ->
        start_time = System.monotonic_time(:microsecond)

        Enum.each(1..500, fn _ ->
          NABLAPipelineIntegration.validate_axioms(detection)
        end)

        end_time = System.monotonic_time(:microsecond)
        avg_time = (end_time - start_time) / 500.0 / 1000.0

        IO.puts("  #{name}: #{Float.round(avg_time, 3)}ms avg")
      end)
    end
  end

  # ============================================================================
  # Concurrent Processing Benchmarks
  # ============================================================================

  describe "Concurrent Processing Performance" do
    test "benchmark: concurrent pipeline throughput" do
      detection = valid_detection_fixture()
      concurrent_tasks = 50

      start_time = System.monotonic_time(:millisecond)

      tasks =
        Enum.map(1..concurrent_tasks, fn _ ->
          Task.async(fn ->
            NABLAPipelineIntegration.process_full_pipeline(detection)
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      end_time = System.monotonic_time(:millisecond)
      total_time = max(end_time - start_time, 1)

      successful = Enum.count(results, fn {:ok, _} -> true; _ -> false end)
      throughput = (concurrent_tasks / total_time) * 1000.0

      IO.puts("\n[BENCHMARK] Concurrent Processing")
      IO.puts("  Concurrent Tasks: #{concurrent_tasks}")
      IO.puts("  Total Time: #{total_time}ms")
      IO.puts("  Successful: #{successful}")
      IO.puts("  Throughput: #{Float.round(throughput, 1)} detections/sec")

      assert successful == concurrent_tasks
      assert throughput > 20, "Concurrent throughput should be > 20/sec, got #{throughput}"
    end

    test "benchmark: sustained concurrent load" do
      detection = valid_detection_fixture()
      duration_ms = 5000
      concurrent_workers = 10

      start_time = System.monotonic_time(:millisecond)
      completed = :atomics.new(1, [])

      tasks =
        Enum.map(1..concurrent_workers, fn _ ->
          Task.async(fn ->
            sustain_load(detection, start_time, duration_ms, completed)
          end)
        end)

      Task.await_many(tasks, duration_ms + 5000)

      total_completed = :atomics.get(completed, 1)
      throughput = (total_completed / duration_ms) * 1000.0

      IO.puts("\n[BENCHMARK] Sustained Concurrent Load")
      IO.puts("  Duration: #{duration_ms}ms")
      IO.puts("  Workers: #{concurrent_workers}")
      IO.puts("  Completed: #{total_completed}")
      IO.puts("  Throughput: #{Float.round(throughput, 1)} detections/sec")

      # Should maintain reasonable throughput under load
      assert throughput > 10, "Sustained throughput should be > 10/sec, got #{throughput}"
    end
  end

  # ============================================================================
  # Scalability Benchmarks
  # ============================================================================

  describe "Scalability Performance" do
    test "benchmark: processing large detection batches" do
      batch_sizes = [10, 50, 100, 250, 500]

      IO.puts("\n[BENCHMARK] Batch Processing Scalability")

      Enum.each(batch_sizes, fn batch_size ->
        detections = Enum.map(1..batch_size, fn _ -> valid_detection_fixture() end)

        start_time = System.monotonic_time(:millisecond)

        Enum.each(detections, fn detection ->
          {:ok, _} = NABLAPipelineIntegration.process_full_pipeline(detection)
        end)

        end_time = System.monotonic_time(:millisecond)
        total_time = end_time - start_time
        avg_time = total_time / batch_size
        throughput = (batch_size / total_time) * 1000.0

        IO.puts("  Batch Size #{batch_size}:")
        IO.puts("    Total: #{total_time}ms")
        IO.puts("    Avg: #{Float.round(avg_time, 2)}ms")
        IO.puts("    Throughput: #{Float.round(throughput, 1)} detections/sec")
      end)
    end

    test "benchmark: memory scaling with detection count" do
      batch_sizes = [10, 50, 100]

      IO.puts("\n[BENCHMARK] Memory Scaling")

      Enum.each(batch_sizes, fn batch_size ->
        :erlang.garbage_collect()
        initial_memory = :erlang.memory(:total)

        detections = Enum.map(1..batch_size, fn _ -> valid_detection_fixture() end)

        results =
          Enum.map(detections, fn detection ->
            {:ok, result} = NABLAPipelineIntegration.process_full_pipeline(detection)
            result
          end)

        :erlang.garbage_collect()
        final_memory = :erlang.memory(:total)
        memory_per_detection = (final_memory - initial_memory) / batch_size / 1024

        IO.puts("  Batch Size #{batch_size}:")
        IO.puts("    Total Memory: #{Float.round((final_memory - initial_memory) / 1024 / 1024, 2)}MB")
        IO.puts("    Per Detection: #{Float.round(memory_per_detection, 2)}KB")

        # Prevent optimization removing results
        assert length(results) == batch_size
      end)
    end
  end

  # ============================================================================
  # Comparative Benchmarks
  # ============================================================================

  describe "Comparative Performance" do
    test "benchmark: full pipeline vs partial pipeline" do
      detection = valid_detection_fixture()
      iterations = 100

      # Full pipeline
      start_full = System.monotonic_time(:millisecond)

      Enum.each(1..iterations, fn _ ->
        {:ok, _} = NABLAPipelineIntegration.process_full_pipeline(detection)
      end)

      end_full = System.monotonic_time(:millisecond)
      full_time = (end_full - start_full) / iterations

      # Partial pipeline (L0-L7)
      start_partial = System.monotonic_time(:millisecond)

      Enum.each(1..iterations, fn _ ->
        {:ok, _} = NABLAPipelineIntegration.process_to_level(detection, :l7_paradox_mapping)
      end)

      end_partial = System.monotonic_time(:millisecond)
      partial_time = (end_partial - start_partial) / iterations

      speedup = full_time / partial_time

      IO.puts("\n[BENCHMARK] Full vs Partial Pipeline")
      IO.puts("  Full Pipeline (L0-L-Con): #{Float.round(full_time, 2)}ms avg")
      IO.puts("  Partial Pipeline (L0-L7): #{Float.round(partial_time, 2)}ms avg")
      IO.puts("  Speedup: #{Float.round(speedup, 2)}x faster")

      # Partial should be faster
      assert partial_time < full_time
    end

    test "benchmark: pipeline overhead vs raw detection" do
      # Note: This is conceptual - actual raw detection would need separate implementation
      detection = valid_detection_fixture()
      iterations = 100

      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..iterations, fn _ ->
        {:ok, _} = NABLAPipelineIntegration.process_full_pipeline(detection)
      end)

      end_time = System.monotonic_time(:millisecond)
      pipeline_time = (end_time - start_time) / iterations

      IO.puts("\n[BENCHMARK] Pipeline Processing")
      IO.puts("  Full Epistemic Pipeline: #{Float.round(pipeline_time, 2)}ms avg")
      IO.puts("  Epistemic Processing Overhead: #{Float.round(pipeline_time, 2)}ms")

      # Document the epistemic processing overhead
      assert pipeline_time < 100, "Epistemic overhead should be reasonable"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp sustain_load(detection, start_time, duration_ms, completed) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time < duration_ms do
      case NABLAPipelineIntegration.process_full_pipeline(detection) do
        {:ok, _} ->
          :atomics.add(completed, 1, 1)
          sustain_load(detection, start_time, duration_ms, completed)

        _ ->
          sustain_load(detection, start_time, duration_ms, completed)
      end
    end
  end

  defp valid_detection_fixture(overrides \\ %{}) do
    base = %{
      bifurcation_type: :hopf,
      confidence: 0.85,
      eigenvalues: [%{real: 0.1, imag: 0.5}, %{real: 0.1, imag: -0.5}],
      indicators: %{oscillation_strength: 0.7},
      signals: [
        %{
          data: "eigenvalue_analysis",
          timestamp: DateTime.utc_now(),
          source: "eigenvalue_detector"
        },
        %{
          data: "oscillation_detection",
          timestamp: DateTime.utc_now(),
          source: "oscillation_detector"
        }
      ],
      timestamp: DateTime.utc_now(),
      source: "unified_detector",
      provenance: [:eigenvalue_analysis, :oscillation_detection]
    }

    Map.merge(base, overrides)
  end

  defp minimal_context do
    %{
      source: :test,
      agent_id: "benchmark_agent"
    }
  end
end
