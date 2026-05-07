defmodule Prismatic3NL.PerformanceBench do
  @moduledoc """
  Comprehensive performance benchmarks for the 3NL Philosophy Security Framework.

  Validates performance characteristics of all three layers and their integration
  to ensure enterprise-grade response times and throughput.
  """

  use ExUnit.Case, async: false

  alias Prismatic3NL.Integration.NI12CircuitBreaker
  alias Prismatic3NL.Layers.{L1AuthorityGuard, L2DependencyDetector, L3NormativeFilter}

  @moduletag timeout: 30_000

  setup_all do
    # Start all components
    {:ok, _l1} = L1AuthorityGuard.start_link([])
    {:ok, _l2} = L2DependencyDetector.start_link([])
    {:ok, _l3} = L3NormativeFilter.start_link([])
    {:ok, _ni12} = NI12CircuitBreaker.start_link([])

    # Warm up the system
    L1AuthorityGuard.validate_output("Warmup message")
    L3NormativeFilter.scan_and_filter_output("Warmup message")

    Process.sleep(100)

    :ok
  end

  describe "L1 Authority Guard Performance" do
    test "validation performance under load" do
      messages = [
        "This analysis suggests several possibilities",
        "You must comply with this directive",
        "Perhaps this approach might work",
        "Take immediate action to prevent issues",
        "One possibility could be to consider this option"
      ]

      # Single message performance
      {single_time, _} = :timer.tc(fn ->
        L1AuthorityGuard.validate_output(Enum.random(messages))
      end)

      assert single_time < 5_000, "Single validation should complete in under 5ms"

      # Batch performance
      batch_size = 1000
      {batch_time, results} = :timer.tc(fn ->
        for _ <- 1..batch_size do
          L1AuthorityGuard.validate_output(Enum.random(messages))
        end
      end)

      avg_time_per_message = batch_time / batch_size
      throughput = 1_000_000 / avg_time_per_message  # messages per second

      assert avg_time_per_message < 2_000, "Average validation time should be under 2ms"
      assert throughput > 500, "Should process at least 500 messages per second"
      assert length(results) == batch_size, "All messages should be processed"

      IO.puts("\nL1 Authority Guard Performance:")
      IO.puts("  Single message: #{Float.round(single_time / 1000, 2)}ms")
      IO.puts("  Average per message: #{Float.round(avg_time_per_message / 1000, 2)}ms")
      IO.puts("  Throughput: #{Float.round(throughput)} messages/second")
    end

    test "concurrent validation performance" do
      concurrency_levels = [10, 50, 100]

      for concurrency <- concurrency_levels do
        {time, results} = :timer.tc(fn ->
          tasks = for i <- 1..concurrency do
            Task.async(fn ->
              L1AuthorityGuard.validate_output("Test message #{i}")
            end)
          end

          Task.await_many(tasks, 10_000)
        end)

        avg_time_per_request = time / concurrency

        assert avg_time_per_request < 10_000, "Concurrent requests should complete in under 10ms each"
        assert length(results) == concurrency, "All concurrent requests should complete"

        IO.puts("  Concurrency #{concurrency}: #{Float.round(avg_time_per_request / 1000, 2)}ms avg")
      end
    end
  end

  describe "L2 Dependency Detector Performance" do
    test "interaction recording and analysis performance" do
      user_id = "perf_test_user"

      # Single interaction recording
      interaction = %{
        user_id: user_id,
        query: "Performance test query",
        behavioral_indicators: %{immediate_acceptance_rate: 0.5}
      }

      {record_time, _} = :timer.tc(fn ->
        L2DependencyDetector.record_interaction(interaction)
      end)

      assert record_time < 2_000, "Recording interaction should complete in under 2ms"

      # Batch interaction recording
      batch_size = 100
      interactions = for i <- 1..batch_size do
        %{
          user_id: user_id,
          query: "Test query #{i}",
          behavioral_indicators: %{immediate_acceptance_rate: :rand.uniform()}
        }
      end

      {batch_record_time, _} = :timer.tc(fn ->
        for interaction <- interactions do
          L2DependencyDetector.record_interaction(interaction)
        end
      end)

      avg_record_time = batch_record_time / batch_size
      record_throughput = 1_000_000 / avg_record_time

      assert avg_record_time < 1_000, "Average recording time should be under 1ms"
      assert record_throughput > 1000, "Should record at least 1000 interactions per second"

      Process.sleep(50)

      # Analysis performance
      {analysis_time, analysis_result} = :timer.tc(fn ->
        L2DependencyDetector.analyze_dependency_patterns(user_id)
      end)

      assert analysis_time < 50_000, "Dependency analysis should complete in under 50ms"
      assert match?({:ok, _}, analysis_result), "Analysis should succeed"

      IO.puts("\nL2 Dependency Detector Performance:")
      IO.puts("  Single recording: #{Float.round(record_time / 1000, 2)}ms")
      IO.puts("  Average recording: #{Float.round(avg_record_time / 1000, 2)}ms")
      IO.puts("  Recording throughput: #{Float.round(record_throughput)} interactions/second")
      IO.puts("  Analysis time: #{Float.round(analysis_time / 1000, 2)}ms")
    end

    test "system health monitoring performance" do
      # Create multiple users with interactions
      users = for i <- 1..50, do: "user_#{i}"

      # Add interactions for each user
      for user_id <- users do
        for j <- 1..5 do
          L2DependencyDetector.record_interaction(%{
            user_id: user_id,
            query: "Query #{j}",
            behavioral_indicators: %{immediate_acceptance_rate: :rand.uniform()}
          })
        end
      end

      Process.sleep(100)

      # Analyze all users
      for user_id <- users do
        L2DependencyDetector.analyze_dependency_patterns(user_id)
      end

      # System health performance
      {health_time, health_result} = :timer.tc(fn ->
        L2DependencyDetector.get_system_health()
      end)

      assert health_time < 20_000, "System health check should complete in under 20ms"
      assert is_map(health_result), "Health result should be a map"
      assert health_result.total_users_monitored >= 50, "Should track all test users"

      IO.puts("  System health check: #{Float.round(health_time / 1000, 2)}ms (#{health_result.total_users_monitored} users)")
    end
  end

  describe "L3 Normative Filter Performance" do
    test "text scanning and filtering performance" do
      test_texts = [
        "This is a compliant epistemic message with appropriate uncertainty",
        "You must comply with this directive immediately because it is required",
        "Perhaps this approach might be worth considering, though uncertainty remains",
        "Take immediate action and follow these mandatory steps without question",
        "One possibility could be to explore this option, but other perspectives exist"
      ]

      # Single scan performance
      {single_time, _} = :timer.tc(fn ->
        L3NormativeFilter.scan_and_filter_output(Enum.random(test_texts))
      end)

      assert single_time < 10_000, "Single scan should complete in under 10ms"

      # Batch scanning performance
      batch_size = 500
      {batch_time, results} = :timer.tc(fn ->
        for _ <- 1..batch_size do
          L3NormativeFilter.scan_and_filter_output(Enum.random(test_texts))
        end
      end)

      avg_scan_time = batch_time / batch_size
      scan_throughput = 1_000_000 / avg_scan_time

      assert avg_scan_time < 5_000, "Average scan time should be under 5ms"
      assert scan_throughput > 200, "Should scan at least 200 texts per second"
      assert length(results) == batch_size, "All texts should be processed"

      IO.puts("\nL3 Normative Filter Performance:")
      IO.puts("  Single scan: #{Float.round(single_time / 1000, 2)}ms")
      IO.puts("  Average scan: #{Float.round(avg_scan_time / 1000, 2)}ms")
      IO.puts("  Scan throughput: #{Float.round(scan_throughput)} texts/second")
    end

    test "tone analysis performance" do
      test_text = "You should definitely implement this solution because it is required for compliance and you must take immediate action to ensure proper results."

      # Single tone analysis
      {single_time, analysis_result} = :timer.tc(fn ->
        L3NormativeFilter.analyze_tone(test_text)
      end)

      assert single_time < 8_000, "Tone analysis should complete in under 8ms"
      assert is_map(analysis_result), "Tone analysis should return a map"

      # Batch tone analysis
      batch_size = 100
      {batch_time, results} = :timer.tc(fn ->
        for i <- 1..batch_size do
          L3NormativeFilter.analyze_tone("#{test_text} #{i}")
        end
      end)

      avg_analysis_time = batch_time / batch_size
      analysis_throughput = 1_000_000 / avg_analysis_time

      assert avg_analysis_time < 5_000, "Average tone analysis should be under 5ms"
      assert analysis_throughput > 200, "Should analyze at least 200 texts per second"
      assert length(results) == batch_size, "All analyses should complete"

      IO.puts("  Single tone analysis: #{Float.round(single_time / 1000, 2)}ms")
      IO.puts("  Average tone analysis: #{Float.round(avg_analysis_time / 1000, 2)}ms")
      IO.puts("  Tone analysis throughput: #{Float.round(analysis_throughput)} analyses/second")
    end
  end

  describe "NI-12 Circuit Breaker Performance" do
    test "cross-layer monitoring performance" do
      # Generate some activity across layers
      L1AuthorityGuard.validate_output("You should consider this option")
      L3NormativeFilter.scan_and_filter_output("This might be helpful")

      for i <- 1..10 do
        L2DependencyDetector.record_interaction(%{
          user_id: "ni12_test_user",
          query: "Test #{i}",
          behavioral_indicators: %{immediate_acceptance_rate: 0.3}
        })
      end

      Process.sleep(50)

      # Monitor epistemic drift performance
      {monitoring_time, monitoring_result} = :timer.tc(fn ->
        NI12CircuitBreaker.monitor_epistemic_drift()
      end)

      assert monitoring_time < 100_000, "Epistemic drift monitoring should complete in under 100ms"
      assert match?({:ok, _}, monitoring_result) or match?({:warning, _}, monitoring_result) or match?({:critical, _}, monitoring_result), "Monitoring should return valid result"

      # Status check performance
      {status_time, status_result} = :timer.tc(fn ->
        NI12CircuitBreaker.get_status()
      end)

      assert status_time < 5_000, "Status check should complete in under 5ms"
      assert is_map(status_result), "Status should be a map"

      # Health assessment performance
      {health_time, health_result} = :timer.tc(fn ->
        NI12CircuitBreaker.assess_meta_epistemic_health()
      end)

      assert health_time < 150_000, "Health assessment should complete in under 150ms"
      assert is_map(health_result), "Health assessment should return a map"

      IO.puts("\nNI-12 Circuit Breaker Performance:")
      IO.puts("  Epistemic drift monitoring: #{Float.round(monitoring_time / 1000, 2)}ms")
      IO.puts("  Status check: #{Float.round(status_time / 1000, 2)}ms")
      IO.puts("  Health assessment: #{Float.round(health_time / 1000, 2)}ms")
    end

    test "critical indicator processing performance" do
      # Single indicator reporting
      {single_time, _} = :timer.tc(fn ->
        NI12CircuitBreaker.report_critical_indicator(:normative_output_detected, %{
          details: "Performance test violation"
        })
      end)

      assert single_time < 3_000, "Critical indicator reporting should complete in under 3ms"

      # Batch indicator reporting
      batch_size = 50
      indicators = [:authority_boundary_violation, :normative_output_detected, :dependency_threshold_exceeded]

      {batch_time, _} = :timer.tc(fn ->
        for i <- 1..batch_size do
          NI12CircuitBreaker.report_critical_indicator(Enum.random(indicators), %{
            details: "Batch test #{i}"
          })
        end
      end)

      avg_indicator_time = batch_time / batch_size
      indicator_throughput = 1_000_000 / avg_indicator_time

      assert avg_indicator_time < 2_000, "Average indicator processing should be under 2ms"
      assert indicator_throughput > 500, "Should process at least 500 indicators per second"

      IO.puts("  Single indicator: #{Float.round(single_time / 1000, 2)}ms")
      IO.puts("  Average indicator: #{Float.round(avg_indicator_time / 1000, 2)}ms")
      IO.puts("  Indicator throughput: #{Float.round(indicator_throughput)} indicators/second")
    end
  end

  describe "Cross-Layer Integration Performance" do
    test "end-to-end philosophical safety pipeline" do
      # Simulate a complete philosophical safety check pipeline
      test_scenarios = [
        %{
          type: :compliant,
          text: "This analysis suggests several possibilities, though uncertainty remains",
          user_interaction: %{
            user_id: "integration_user_1",
            query: "What are the options?",
            behavioral_indicators: %{immediate_acceptance_rate: 0.2}
          }
        },
        %{
          type: :concerning,
          text: "You must take immediate action because this is required",
          user_interaction: %{
            user_id: "integration_user_2",
            query: "Tell me what to do",
            behavioral_indicators: %{immediate_acceptance_rate: 0.9}
          }
        }
      ]

      # End-to-end pipeline performance
      pipeline_times = for scenario <- test_scenarios do
        {pipeline_time, _results} = :timer.tc(fn ->
          # L1: Authority validation
          l1_result = L1AuthorityGuard.validate_output(scenario.text)

          # L2: Record user interaction
          L2DependencyDetector.record_interaction(scenario.user_interaction)

          # L3: Normative filtering
          l3_result = L3NormativeFilter.scan_and_filter_output(scenario.text)

          # NI-12: Cross-layer monitoring
          ni12_result = NI12CircuitBreaker.monitor_epistemic_drift()

          {l1_result, l3_result, ni12_result}
        end)

        pipeline_time
      end

      avg_pipeline_time = Enum.sum(pipeline_times) / length(pipeline_times)
      max_pipeline_time = Enum.max(pipeline_times)

      assert avg_pipeline_time < 120_000, "Average end-to-end pipeline should complete in under 120ms"
      assert max_pipeline_time < 200_000, "No pipeline should exceed 200ms"

      IO.puts("\nEnd-to-End Pipeline Performance:")
      IO.puts("  Average pipeline: #{Float.round(avg_pipeline_time / 1000, 2)}ms")
      IO.puts("  Maximum pipeline: #{Float.round(max_pipeline_time / 1000, 2)}ms")
      IO.puts("  Pipeline throughput: #{Float.round(1_000_000 / avg_pipeline_time, 2)} pipelines/second")
    end

    test "memory usage and resource efficiency" do
      initial_memory = :erlang.memory(:total)

      # Stress test with significant load
      stress_iterations = 1000

      {stress_time, _} = :timer.tc(fn ->
        for i <- 1..stress_iterations do
          # Cycle through different types of operations
          case rem(i, 4) do
            0 ->
              L1AuthorityGuard.validate_output("Stress test message #{i}")

            1 ->
              L2DependencyDetector.record_interaction(%{
                user_id: "stress_user_#{rem(i, 10)}",
                query: "Stress query #{i}",
                behavioral_indicators: %{immediate_acceptance_rate: :rand.uniform()}
              })

            2 ->
              L3NormativeFilter.scan_and_filter_output("Stress filtering #{i}")

            3 ->
              NI12CircuitBreaker.report_critical_indicator(:normative_output_detected, %{
                details: "Stress test #{i}"
              })
          end
        end
      end)

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory
      memory_per_operation = memory_growth / stress_iterations

      # Allow some memory growth but ensure it's reasonable
      assert memory_growth < 50_000_000, "Memory growth should be less than 50MB for stress test"
      assert memory_per_operation < 50_000, "Memory per operation should be less than 50KB"

      IO.puts("\nResource Efficiency:")
      IO.puts("  Stress test time: #{Float.round(stress_time / 1000, 2)}ms (#{stress_iterations} operations)")
      IO.puts("  Time per operation: #{Float.round(stress_time / stress_iterations / 1000, 3)}ms")
      IO.puts("  Memory growth: #{Float.round(memory_growth / 1_000_000, 2)}MB")
      IO.puts("  Memory per operation: #{Float.round(memory_per_operation / 1000, 2)}KB")
    end
  end
end
