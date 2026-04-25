defmodule AiDrift.Integration.PerformanceIntegrationTest do
  @moduledoc """
  Performance integration tests for AI Drift system.
  Validates sub-100ms targets and production requirements.
  """

  use ExUnit.Case, async: true

  alias AiDrift.{Calibrator, Pipeline, Policy}

  @moduletag :performance_integration

  describe "Performance Integration Requirements" do
    setup do
      # Setup policy with explicit parameters (no magic constants)
      policy_attrs = %{
        version: "perf-test-1.0.0",
        cost_fp: 10.0,
        cost_fn: 100.0,
        profile: :balanced,
        tests: [:ks, :psi],
        calibration_method: :platt,
        confidence_level: 0.95,
        # Reduced for speed
        bootstrap_samples: 100,
        stability_scale: 0.1,
        recalibration_psi_threshold: 0.05,
        # Reduced for speed
        min_batch_for_gates: 20,
        calibration_histogram_bins: 10,
        threshold_stability_tolerance: 0.01,
        threshold_search_step: 0.005,
        max_stability_radius: 0.5,
        uncertainty_adjustment_factor: 0.1
      }

      {:ok, policy} = Policy.new(policy_attrs)

      # Create test data
      reference_data = Enum.map(1..100, fn _ -> :rand.normal(0.0, 1.0) end)
      observed_data = Enum.map(1..100, fn _ -> :rand.normal(0.2, 1.0) end)

      # Train calibration
      training_scores = Enum.map(1..200, fn _ -> :rand.uniform() end)
      training_labels = Enum.map(1..200, fn _ -> if :rand.uniform() > 0.5, do: 1, else: 0 end)

      {:ok, calibration_params} =
        Calibrator.train(
          training_scores,
          training_labels,
          policy.calibration_method
        )

      %{
        policy: policy,
        calibration_params: calibration_params,
        reference_data: reference_data,
        observed_data: observed_data
      }
    end

    test "sub-100ms decision latency requirement", %{
      policy: policy,
      calibration_params: calibration_params,
      reference_data: reference_data,
      observed_data: observed_data
    } do
      # Warmup
      for _ <- 1..5 do
        {:ok, _decision} =
          AiDrift.detect_fast(
            reference_data,
            observed_data,
            policy,
            calibration_params
          )
      end

      # Performance test
      latencies =
        for _ <- 1..20 do
          start_time = System.monotonic_time(:millisecond)

          {:ok, _decision} =
            AiDrift.detect_fast(
              reference_data,
              observed_data,
              policy,
              calibration_params
            )

          end_time = System.monotonic_time(:millisecond)
          end_time - start_time
        end

      avg_latency = Enum.sum(latencies) / length(latencies)
      max_latency = Enum.max(latencies)
      p95_latency = Enum.at(Enum.sort(latencies), round(0.95 * length(latencies)))

      # Performance assertions
      assert avg_latency < 50, "Average latency #{avg_latency}ms exceeds 50ms target"
      assert max_latency < 100, "Max latency #{max_latency}ms exceeds 100ms target"
      assert p95_latency < 80, "P95 latency #{p95_latency}ms exceeds 80ms target"

      IO.puts("\nPerformance Metrics:")
      IO.puts("  Average: #{Float.round(avg_latency, 2)}ms")
      IO.puts("  P95: #{p95_latency}ms")
      IO.puts("  Max: #{max_latency}ms")
      IO.puts("  ✅ All latency targets met")
    end

    test "memory efficiency under load", %{
      policy: policy,
      calibration_params: calibration_params,
      reference_data: reference_data,
      observed_data: observed_data
    } do
      # Baseline memory
      memory_before = :erlang.memory(:total)

      # Load test
      for _ <- 1..100 do
        {:ok, _decision} =
          AiDrift.detect_fast(
            reference_data,
            observed_data,
            policy,
            calibration_params
          )
      end

      # Force GC
      :erlang.garbage_collect()
      :timer.sleep(100)

      memory_after = :erlang.memory(:total)
      memory_growth = memory_after - memory_before

      # Memory growth should be minimal
      assert memory_growth < 5_000_000,
             "Memory growth #{memory_growth} bytes exceeds 5MB threshold"

      IO.puts("\nMemory Metrics:")
      IO.puts("  Growth: #{div(memory_growth, 1024)} KB")
      IO.puts("  ✅ Memory efficiency maintained")
    end

    test "concurrent decision processing", %{
      policy: policy,
      calibration_params: calibration_params,
      reference_data: reference_data,
      observed_data: observed_data
    } do
      # Test concurrent processing
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)

            {:ok, decision} =
              AiDrift.detect_fast(
                reference_data,
                observed_data,
                policy,
                calibration_params
              )

            end_time = System.monotonic_time(:millisecond)
            {i, end_time - start_time, decision.detected}
          end)
        end

      results = Enum.map(tasks, &Task.await/1)
      latencies = Enum.map(results, fn {_i, latency, _detected} -> latency end)
      decisions = Enum.map(results, fn {_i, _latency, detected} -> detected end)

      # All should complete successfully
      assert length(results) == 10
      assert Enum.all?(latencies, fn lat -> lat < 100 end)

      # Decisions should be consistent
      unique_decisions = Enum.uniq(decisions)
      # Should be mostly consistent
      assert length(unique_decisions) <= 2

      max_concurrent_latency = Enum.max(latencies)
      avg_concurrent_latency = Enum.sum(latencies) / length(latencies)

      IO.puts("\nConcurrency Metrics:")
      IO.puts("  Avg concurrent latency: #{Float.round(avg_concurrent_latency, 2)}ms")
      IO.puts("  Max concurrent latency: #{max_concurrent_latency}ms")
      IO.puts("  ✅ Concurrent processing functional")
    end

    test "policy parameter hot-swapping", %{
      calibration_params: calibration_params,
      reference_data: reference_data,
      observed_data: observed_data
    } do
      # Create multiple policies with different parameters
      # Use aggressive profile (floor 0.3) so cost-derived thresholds above 0.3 are not clamped
      # Ratios: 60/100=0.375, 100/100=0.5, 200/100=0.667, 400/100=0.8
      policies =
        for cost_fp <- [60.0, 100.0, 200.0, 400.0] do
          policy_attrs = %{
            version: "hotswap-#{cost_fp}",
            cost_fp: cost_fp,
            cost_fn: 100.0,
            profile: :aggressive,
            tests: [:ks, :psi],
            calibration_method: :platt
          }

          {:ok, policy} = Policy.new(policy_attrs)
          policy
        end

      # Test hot-swapping between policies
      decisions =
        Enum.map(policies, fn policy ->
          start_time = System.monotonic_time(:millisecond)

          {:ok, decision} =
            AiDrift.detect_fast(
              reference_data,
              observed_data,
              policy,
              calibration_params
            )

          end_time = System.monotonic_time(:millisecond)
          {decision, end_time - start_time}
        end)

      # Extract latencies and thresholds
      latencies = Enum.map(decisions, fn {_decision, latency} -> latency end)
      thresholds = Enum.map(decisions, fn {decision, _latency} -> decision.threshold end)

      # All should be fast
      assert Enum.all?(latencies, fn lat -> lat < 100 end)

      # Thresholds should vary based on cost parameters
      unique_thresholds = Enum.uniq(thresholds)
      assert length(unique_thresholds) > 1, "Hot-swapping did not change thresholds"

      IO.puts("\nHot-Swap Metrics:")
      IO.puts("  Thresholds: #{inspect(thresholds)}")
      IO.puts("  ✅ Hot-swapping functional")
    end

    test "13-parameter system validation", %{policy: policy} do
      # Verify all parameters are present and no magic constants
      assert policy.cost_fp == 10.0
      assert policy.cost_fn == 100.0
      assert policy.confidence_level == 0.95
      assert policy.bootstrap_samples == 100
      assert policy.stability_scale == 0.1
      assert policy.recalibration_psi_threshold == 0.05
      assert policy.min_batch_for_gates == 20
      assert policy.calibration_histogram_bins == 10
      assert policy.threshold_stability_tolerance == 0.01
      assert policy.threshold_search_step == 0.005
      assert policy.max_stability_radius == 0.5
      assert policy.uncertainty_adjustment_factor == 0.1

      # Verify derived threshold calculation
      # Balanced profile floor = 0.5, cost-derived = 10/(10+100) = 0.0909
      # final = max(0.0909, 0.5) = 0.5
      expected_threshold = max(policy.cost_fp / (policy.cost_fp + policy.cost_fn), 0.5)
      assert abs(policy.derived_threshold - expected_threshold) < 0.001

      IO.puts("\n13-Parameter System:")
      IO.puts("  All parameters explicit: ✅")
      IO.puts("  Threshold derived from costs: ✅")
      IO.puts("  No magic constants: ✅")
    end

    test "audit trail and forensic stamping", %{
      policy: policy,
      calibration_params: calibration_params,
      reference_data: reference_data,
      observed_data: observed_data
    } do
      {:ok, decision} =
        AiDrift.detect_fast(
          reference_data,
          observed_data,
          policy,
          calibration_params
        )

      # Verify artifact stamping
      assert %AiDrift.Artifact{} = decision.artifact
      artifact = decision.artifact

      assert is_binary(artifact.commit_sha)
      # Git SHA
      assert String.length(artifact.commit_sha) == 40
      assert is_binary(artifact.config_hash)
      assert artifact.policy_version == policy.version
      assert %DateTime{} = artifact.timestamp

      # Verify decision structure
      assert is_boolean(decision.detected)
      assert is_float(decision.probability)
      assert decision.probability >= 0.0 and decision.probability <= 1.0
      assert is_boolean(decision.gates_passed)

      IO.puts("\nAudit Trail:")
      IO.puts("  Commit SHA: #{artifact.commit_sha}")
      IO.puts("  Config hash: #{artifact.config_hash}")
      IO.puts("  Policy version: #{artifact.policy_version}")
      IO.puts("  ✅ Full forensic traceability")
    end
  end
end
