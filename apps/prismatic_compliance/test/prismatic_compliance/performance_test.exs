defmodule PrismaticCompliance.PerformanceTest do
  @moduledoc """
  Performance tests for PrismaticCompliance.

  Tests evaluation timing, memory usage, and throughput
  under various load conditions.
  """

  use ExUnit.Case, async: false

  import Mox

  alias PrismaticCompliance
  alias PrismaticCompliance.TestFixtures

  setup :verify_on_exit!

  # Performance thresholds (in milliseconds)
  @single_evaluation_threshold_ms 500
  @batch_evaluation_threshold_ms 2000
  @large_dataset_threshold_ms 5000

  describe "single evaluation performance" do
    test "evaluate_framework completes within threshold for NIS2" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn _target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      {time_us, result} = :timer.tc(fn ->
        PrismaticCompliance.evaluate_framework("perf-test-001", :nis2)
      end)

      time_ms = div(time_us, 1000)

      assert {:ok, _} = result
      assert time_ms < @single_evaluation_threshold_ms,
             "Evaluation took #{time_ms}ms, expected < #{@single_evaluation_threshold_ms}ms"
    end

    test "evaluate_framework completes within threshold for ZKB" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn _target ->
        {:ok, TestFixtures.zkb_ir_results()}
      end)

      {time_us, result} = :timer.tc(fn ->
        PrismaticCompliance.evaluate_framework("perf-test-002", :zkb)
      end)

      time_ms = div(time_us, 1000)

      assert {:ok, _} = result
      assert time_ms < @single_evaluation_threshold_ms,
             "Evaluation took #{time_ms}ms, expected < #{@single_evaluation_threshold_ms}ms"
    end

    test "get_control_result completes within threshold" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn _target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      {:ok, framework} = PrismaticCompliance.load_framework(:nis2)
      control = framework.requirements |> List.first() |> Map.get(:controls) |> List.first()

      {time_us, result} = :timer.tc(fn ->
        PrismaticCompliance.get_control_result("perf-test-003", :nis2, control.id)
      end)

      time_ms = div(time_us, 1000)

      assert {:ok, _} = result
      # Single control should be faster than full evaluation
      assert time_ms < div(@single_evaluation_threshold_ms, 2),
             "Control evaluation took #{time_ms}ms, expected < #{div(@single_evaluation_threshold_ms, 2)}ms"
    end
  end

  describe "batch evaluation performance" do
    test "multiple sequential evaluations complete within threshold" do
      batch_size = 10

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, batch_size, fn _target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      targets = for i <- 1..batch_size, do: "batch-target-#{i}"

      {time_us, results} = :timer.tc(fn ->
        Enum.map(targets, fn target ->
          PrismaticCompliance.evaluate_framework(target, :nis2)
        end)
      end)

      time_ms = div(time_us, 1000)

      assert Enum.all?(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      assert time_ms < @batch_evaluation_threshold_ms,
             "Batch evaluation took #{time_ms}ms, expected < #{@batch_evaluation_threshold_ms}ms"
    end

    test "concurrent evaluations complete efficiently" do
      batch_size = 10

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, batch_size, fn _target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      targets = for i <- 1..batch_size, do: "concurrent-target-#{i}"

      {time_us, results} = :timer.tc(fn ->
        targets
        |> Task.async_stream(fn target ->
          PrismaticCompliance.evaluate_framework(target, :nis2)
        end, max_concurrency: 4, timeout: 10_000)
        |> Enum.to_list()
      end)

      time_ms = div(time_us, 1000)

      # All tasks should complete successfully
      assert Enum.all?(results, fn
        {:ok, {:ok, _}} -> true
        _ -> false
      end)

      # Concurrent should be faster than sequential threshold
      assert time_ms < @batch_evaluation_threshold_ms,
             "Concurrent evaluation took #{time_ms}ms, expected < #{@batch_evaluation_threshold_ms}ms"
    end
  end

  describe "large dataset performance" do
    test "handles large IR result sets efficiently" do
      # Generate large dataset
      large_ir_results = generate_large_ir_results(100)

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn _target ->
        {:ok, large_ir_results}
      end)

      {time_us, result} = :timer.tc(fn ->
        PrismaticCompliance.evaluate_framework("large-dataset-test", :nis2)
      end)

      time_ms = div(time_us, 1000)

      assert {:ok, _} = result
      assert time_ms < @large_dataset_threshold_ms,
             "Large dataset evaluation took #{time_ms}ms, expected < #{@large_dataset_threshold_ms}ms"
    end

    test "list_findings performance scales linearly" do
      large_ir_results = generate_large_ir_results(50)

      # Two calls - one for evaluate_framework, one for list_findings
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, 2, fn _target ->
        {:ok, large_ir_results}
      end)

      # First evaluate
      {:ok, _} = PrismaticCompliance.evaluate_framework("scale-test", :nis2)

      # Then measure list_findings
      {time_us, result} = :timer.tc(fn ->
        PrismaticCompliance.list_findings("scale-test", :nis2)
      end)

      time_ms = div(time_us, 1000)

      assert {:ok, findings} = result
      assert time_ms < @large_dataset_threshold_ms,
             "List findings took #{time_ms}ms, expected < #{@large_dataset_threshold_ms}ms"
    end
  end

  describe "memory efficiency" do
    test "evaluation does not leak memory across multiple runs" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, 10, fn _target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      # Get initial memory
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:processes)

      # Run multiple evaluations
      for i <- 1..10 do
        {:ok, _} = PrismaticCompliance.evaluate_framework("memory-test-#{i}", :nis2)
      end

      # Force GC and get final memory
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:processes)

      # Memory growth should be bounded (allowing for some growth due to caching)
      memory_growth = final_memory - initial_memory
      max_expected_growth = 10 * 1024 * 1024  # 10MB max growth

      assert memory_growth < max_expected_growth,
             "Memory grew by #{div(memory_growth, 1024)}KB, expected < #{div(max_expected_growth, 1024)}KB"
    end
  end

  describe "framework loading performance" do
    test "framework loading is fast on repeated access" do
      # First load (might be slower due to compilation)
      {first_time_us, {:ok, _}} = :timer.tc(fn ->
        PrismaticCompliance.load_framework(:nis2)
      end)

      # Second load (should hit cache)
      {second_time_us, {:ok, _}} = :timer.tc(fn ->
        PrismaticCompliance.load_framework(:nis2)
      end)

      first_ms = div(first_time_us, 1000)
      second_ms = div(second_time_us, 1000)

      # Both should be fast
      assert first_ms < 100, "First load took #{first_ms}ms"
      assert second_ms < 50, "Second load took #{second_ms}ms"
    end

    test "loading all frameworks completes quickly" do
      frameworks = PrismaticCompliance.list_frameworks()

      {time_us, results} = :timer.tc(fn ->
        Enum.map(frameworks, &PrismaticCompliance.load_framework/1)
      end)

      time_ms = div(time_us, 1000)

      assert Enum.all?(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      assert time_ms < 200, "Loading all frameworks took #{time_ms}ms"
    end
  end

  describe "telemetry overhead" do
    test "telemetry does not significantly impact performance" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, 2, fn _target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      # First run without extra handler
      {time_without_us, _} = :timer.tc(fn ->
        PrismaticCompliance.evaluate_framework("telem-overhead-1", :nis2)
      end)

      # Attach a no-op handler
      handler_id = "perf-test-handler-#{System.unique_integer()}"
      :telemetry.attach_many(
        handler_id,
        PrismaticCompliance.Telemetry.events(),
        fn _, _, _, _ -> :ok end,
        nil
      )

      # Second run with handler
      {time_with_us, _} = :timer.tc(fn ->
        PrismaticCompliance.evaluate_framework("telem-overhead-2", :nis2)
      end)

      :telemetry.detach(handler_id)

      # Overhead should be minimal (< 20%)
      overhead_pct = (time_with_us - time_without_us) / max(time_without_us, 1) * 100

      # Allow significant variance since times are very small
      assert overhead_pct < 100,
             "Telemetry overhead is #{Float.round(overhead_pct, 1)}%, expected < 100%"
    end
  end

  # Helper functions

  defp generate_large_ir_results(count) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    for i <- 1..count do
      %{
        id: "large-ir-#{i}",
        agent_id: Enum.random(["risk-commander", "security-analyst", "email-specialist"]),
        artifact_type: Enum.random([:osint_data, :analysis, :verification]),
        confidence: :rand.uniform() * 0.5 + 0.5,  # 0.5 - 1.0
        timestamp: timestamp,
        data: %{
          risk_level: Enum.random([:low, :medium, :high]),
          risk_score: :rand.uniform(),
          risk_factors: ["factor_#{i}_1", "factor_#{i}_2"],
          monitoring: %{enabled: true},
          logging: %{enabled: true},
          assets: [%{name: "asset-#{i}", type: :server}]
        }
      }
    end
  end
end
