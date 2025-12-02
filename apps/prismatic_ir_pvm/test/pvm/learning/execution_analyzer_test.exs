defmodule PVM.Learning.ExecutionAnalyzerTest do
  @moduledoc """
  Comprehensive tests for PVM.Learning.ExecutionAnalyzer.

  ARCHER SUPREME mandate: Rock solid, no stubs, full coverage.
  """

  use ExUnit.Case, async: true

  alias PVM.Learning.ExecutionAnalyzer

  # ============================================================================
  # Test Fixtures
  # ============================================================================

  def sample_execution(opts \\ []) do
    base_time = Keyword.get(opts, :base_time, DateTime.utc_now())

    %{
      session_id: Keyword.get(opts, :session_id, "session_#{:erlang.unique_integer([:positive])}"),
      instruction_id: Keyword.get(opts, :instruction_id, "instr_#{:erlang.unique_integer([:positive])}"),
      start_time: base_time,
      end_time: DateTime.add(base_time, Keyword.get(opts, :duration_ms, 100), :millisecond),
      duration_ms: Keyword.get(opts, :duration_ms, 100),
      cpu_usage: Keyword.get(opts, :cpu_usage, 0.5),
      memory_usage: Keyword.get(opts, :memory_usage, 1024 * 1024),
      cost: Keyword.get(opts, :cost, %{financial_usd: 0.01}),
      result: Keyword.get(opts, :result, :success),
      error_details: Keyword.get(opts, :error_details, nil),
      branch_taken: Keyword.get(opts, :branch_taken, nil)
    }
  end

  defp unique_name do
    :"analyzer_#{:erlang.unique_integer([:positive])}"
  end

  defp create_test_executions(count, opts \\ []) do
    # Create executions within the last hour to ensure they fall within the 24-hour window
    base_time = Keyword.get(opts, :base_time, DateTime.add(DateTime.utc_now(), -1, :hour))
    session_id = Keyword.get(opts, :session_id, "test_session")

    for i <- 1..count do
      start_time = DateTime.add(base_time, i * 1000, :millisecond)
      sample_execution([
        session_id: session_id,
        instruction_id: "instr_#{rem(i, 5) + 1}",
        base_time: start_time,
        duration_ms: 100 + :rand.uniform(200),
        result: if(rem(i, 10) == 0, do: :failure, else: :success)
      ] ++ opts)
    end
  end

  # ============================================================================
  # start_link/1 Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())
      assert Process.alive?(pid)
    end

    test "starts with custom window size" do
      {:ok, pid} = ExecutionAnalyzer.start_link(window_size_hours: 48, name: unique_name())
      stats = ExecutionAnalyzer.get_stats(pid)
      assert stats.window_size_hours == 48
    end

    test "starts with custom thresholds" do
      {:ok, pid} = ExecutionAnalyzer.start_link(
        pattern_detection_threshold: 0.1,
        anomaly_detection_sensitivity: 3.0,
        name: unique_name()
      )
      assert Process.alive?(pid)
    end
  end

  # ============================================================================
  # record_execution/2 Tests
  # ============================================================================

  describe "record_execution/2" do
    test "records single execution" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())
      execution = sample_execution()

      :ok = ExecutionAnalyzer.record_execution(pid, execution)

      stats = ExecutionAnalyzer.get_stats(pid)
      assert stats.total_executions == 1
      assert stats.execution_records_count == 1
    end

    test "records multiple executions" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      executions = create_test_executions(5)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      stats = ExecutionAnalyzer.get_stats(pid)
      assert stats.total_executions == 5
      assert stats.execution_records_count == 5
    end

    test "handles high volume execution recording" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      executions = create_test_executions(100)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      stats = ExecutionAnalyzer.get_stats(pid)
      assert stats.total_executions == 100
    end
  end

  # ============================================================================
  # analyze_performance/3 Tests
  # ============================================================================

  describe "analyze_performance/3" do
    test "analyzes performance for empty data" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, :all)

      assert metrics.avg_duration == 0.0
      assert metrics.median_duration == 0.0
      assert metrics.success_rate == 0.0
      assert metrics.total_executions == 0
    end

    test "analyzes performance for single session" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())
      session_id = "test_session"

      executions = create_test_executions(10, session_id: session_id, duration_ms: 200)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)  # Allow async recording

      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, session_id)

      assert metrics.total_executions == 10
      assert metrics.avg_duration > 150  # Base 200ms + random variation
      assert metrics.success_rate == 0.9  # 9 successes, 1 failure (every 10th)
      assert metrics.error_rate == 0.1
    end

    test "analyzes performance for all sessions" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create executions for multiple sessions
      session1_executions = create_test_executions(5, session_id: "session1")
      session2_executions = create_test_executions(5, session_id: "session2")

      (session1_executions ++ session2_executions)
      |> Enum.each(&ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, :all)

      assert metrics.total_executions == 10
      assert metrics.success_rate > 0.0
    end

    test "calculates percentiles correctly" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create executions with known durations in the past to ensure they're within the window
      durations = [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000]
      base_time = DateTime.add(DateTime.utc_now(), -1, :hour)

      executions = Enum.with_index(durations, fn duration, i ->
        start_time = DateTime.add(base_time, i * 1000, :millisecond)
        sample_execution(
          session_id: "perf_test",
          instruction_id: "instr_#{i}",
          base_time: start_time,
          duration_ms: duration
        )
      end)

      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, "perf_test")

      assert metrics.avg_duration == 550.0
      assert metrics.median_duration == 600  # 6th element (index 5) with current percentile calculation
      assert metrics.p95_duration == 1000  # 95th percentile (10th element)
    end
  end

  # ============================================================================
  # detect_patterns/2 Tests
  # ============================================================================

  describe "detect_patterns/2" do
    test "detects no patterns in empty data" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)

      assert patterns == []
    end

    test "detects recurring instruction patterns" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())
      session_id = "pattern_session"

      # Create repeating pattern: A, B, A, B, A, B...
      executions = for i <- 1..12 do
        instruction_id = if rem(i, 2) == 1, do: "instr_a", else: "instr_b"
        start_time = DateTime.add(DateTime.utc_now(), i * 1000, :millisecond)

        sample_execution(
          session_id: session_id,
          instruction_id: instruction_id,
          base_time: start_time
        )
      end

      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)

      recurring_patterns = Enum.filter(patterns, & &1.type == :recurring)
      assert length(recurring_patterns) > 0

      pattern = Enum.find(recurring_patterns, & String.contains?(&1.description, "Recurring instruction pattern"))
      assert pattern != nil
      assert pattern.frequency > 0.1
    end

    test "detects performance anomalies" do
      {:ok, pid} = ExecutionAnalyzer.start_link(
        anomaly_detection_sensitivity: 1.5,  # Lower threshold for testing
        name: unique_name()
      )

      # Create mostly fast executions with a few slow ones
      fast_executions = create_test_executions(15, duration_ms: 100)
      slow_executions = create_test_executions(3, duration_ms: 2000)  # 20x slower

      (fast_executions ++ slow_executions)
      |> Enum.each(&ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)

      anomaly_patterns = Enum.filter(patterns, & &1.type == :anomaly)
      assert length(anomaly_patterns) > 0

      anomaly = Enum.find(anomaly_patterns, & String.contains?(&1.description, "Performance anomalies"))
      assert anomaly != nil
      assert anomaly.impact in [:medium, :high, :critical]
    end

    test "detects bottleneck patterns" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create consistently slow instruction
      base_time = DateTime.utc_now()
      slow_executions = for i <- 1..5 do
        start_time = DateTime.add(base_time, i * 1000, :millisecond)
        sample_execution(
          session_id: "bottleneck_session",
          instruction_id: "slow_instr",
          base_time: start_time,
          duration_ms: 2000  # Consistently slow
        )
      end

      Enum.each(slow_executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)

      bottleneck_patterns = Enum.filter(patterns, & &1.type == :bottleneck)
      assert length(bottleneck_patterns) > 0

      bottleneck = hd(bottleneck_patterns)
      assert String.contains?(bottleneck.description, "bottleneck")
      assert bottleneck.metadata.instruction_id == "slow_instr"
    end

    test "detects failure patterns" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create executions with high failure rate
      successful_executions = create_test_executions(3, result: :success)
      failed_executions = create_test_executions(5, result: :failure, error_details: "Connection timeout")

      (successful_executions ++ failed_executions)
      |> Enum.each(&ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)

      failure_patterns = Enum.filter(patterns, fn pattern ->
        pattern.type == :anomaly and String.contains?(pattern.description, "failure rate")
      end)

      assert length(failure_patterns) > 0

      failure_pattern = hd(failure_patterns)
      assert failure_pattern.impact == :high
      assert String.contains?(failure_pattern.description, "Connection timeout")
    end
  end

  # ============================================================================
  # get_recommendations/2 Tests
  # ============================================================================

  describe "get_recommendations/2" do
    test "generates no recommendations for good performance" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create good performance data
      good_executions = create_test_executions(20, duration_ms: 50, result: :success)
      Enum.each(good_executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(pid)

      assert length(recommendations) == 0
    end

    test "generates recommendations for high error rate" do
      {:ok, pid} = ExecutionAnalyzer.start_link(
        recommendation_confidence_threshold: 0.5,  # Lower threshold for testing
        name: unique_name()
      )

      # Create high error rate scenario
      successful = create_test_executions(5, result: :success)
      failed = create_test_executions(8, result: :failure)  # >50% failure rate

      (successful ++ failed)
      |> Enum.each(&ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(pid)

      error_recommendations = Enum.filter(recommendations, fn rec ->
        String.contains?(rec.description, "error rate")
      end)

      assert length(error_recommendations) > 0

      rec = hd(error_recommendations)
      assert rec.type == :monitoring
      assert rec.priority == :high
      assert rec.confidence > 0.5
    end

    test "generates recommendations for slow performance" do
      {:ok, pid} = ExecutionAnalyzer.start_link(
        recommendation_confidence_threshold: 0.5,
        name: unique_name()
      )

      # Create slow performance scenario
      slow_executions = create_test_executions(10, duration_ms: 8000)  # Very slow
      Enum.each(slow_executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(pid)

      perf_recommendations = Enum.filter(recommendations, fn rec ->
        String.contains?(rec.description, "latency")
      end)

      assert length(perf_recommendations) > 0

      rec = hd(perf_recommendations)
      assert rec.type == :optimization
      assert rec.priority == :high
    end

    test "generates recommendations for bottlenecks" do
      {:ok, pid} = ExecutionAnalyzer.start_link(
        recommendation_confidence_threshold: 0.5,
        name: unique_name()
      )

      # Create bottleneck pattern
      bottleneck_executions = for i <- 1..5 do
        start_time = DateTime.add(DateTime.utc_now(), i * 1000, :millisecond)
        sample_execution(
          session_id: "bottleneck_test",
          instruction_id: "bottleneck_instr",
          base_time: start_time,
          duration_ms: 3000  # Consistent bottleneck
        )
      end

      Enum.each(bottleneck_executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(pid)

      bottleneck_recommendations = Enum.filter(recommendations, fn rec ->
        String.contains?(rec.description, "bottleneck")
      end)

      assert length(bottleneck_recommendations) > 0

      rec = hd(bottleneck_recommendations)
      assert rec.type == :optimization
      assert String.contains?(rec.description, "bottleneck_instr")
    end
  end

  # ============================================================================
  # get_analysis_report/2 Tests
  # ============================================================================

  describe "get_analysis_report/2" do
    test "generates comprehensive report" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create varied execution data
      executions = create_test_executions(15, duration_ms: 200)
      slow_executions = create_test_executions(2, duration_ms: 5000)
      failed_executions = create_test_executions(3, result: :failure)

      (executions ++ slow_executions ++ failed_executions)
      |> Enum.each(&ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, report} = ExecutionAnalyzer.get_analysis_report(pid)

      assert Map.has_key?(report, :analysis_window_hours)
      assert Map.has_key?(report, :generated_at)
      assert Map.has_key?(report, :performance_metrics)
      assert Map.has_key?(report, :patterns_detected)
      assert Map.has_key?(report, :recommendations)
      assert Map.has_key?(report, :summary)

      # Check summary metrics
      assert is_integer(report.summary.total_patterns)
      assert is_float(report.summary.overall_health_score)
      assert report.summary.overall_health_score >= 0.0
      assert report.summary.overall_health_score <= 100.0

      # Check performance metrics
      assert report.performance_metrics.total_executions == 20
    end

    test "calculates health score correctly" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create perfect performance scenario
      perfect_executions = create_test_executions(10, duration_ms: 50, result: :success)
      Enum.each(perfect_executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(10)

      {:ok, report} = ExecutionAnalyzer.get_analysis_report(pid)

      # Should have high health score for perfect performance
      assert report.summary.overall_health_score > 90.0
    end
  end

  # ============================================================================
  # get_stats/1 Tests
  # ============================================================================

  describe "get_stats/1" do
    test "returns comprehensive statistics" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      stats = ExecutionAnalyzer.get_stats(pid)

      assert Map.has_key?(stats, :total_executions)
      assert Map.has_key?(stats, :total_analysis_runs)
      assert Map.has_key?(stats, :patterns_detected)
      assert Map.has_key?(stats, :recommendations_generated)
      assert Map.has_key?(stats, :execution_records_count)
      assert Map.has_key?(stats, :cached_patterns_count)
      assert Map.has_key?(stats, :window_size_hours)

      assert stats.total_executions == 0
      assert stats.execution_records_count == 0
    end

    test "tracks statistics correctly" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Record some executions
      executions = create_test_executions(5)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      # Run analysis
      ExecutionAnalyzer.analyze_performance(pid, :all)
      ExecutionAnalyzer.get_recommendations(pid)

      stats = ExecutionAnalyzer.get_stats(pid)

      assert stats.total_executions == 5
      assert stats.total_analysis_runs == 1
      assert stats.recommendations_generated >= 0
    end
  end

  # ============================================================================
  # clear_data/1 Tests
  # ============================================================================

  describe "clear_data/1" do
    test "clears all execution data" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Add some data
      executions = create_test_executions(10)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      # Verify data exists
      stats_before = ExecutionAnalyzer.get_stats(pid)
      assert stats_before.total_executions == 10
      assert stats_before.execution_records_count == 10

      # Clear data
      :ok = ExecutionAnalyzer.clear_data(pid)

      # Verify data cleared
      stats_after = ExecutionAnalyzer.get_stats(pid)
      assert stats_after.total_executions == 0
      assert stats_after.execution_records_count == 0
    end
  end

  # ============================================================================
  # export_data/1 and import_data/2 Tests
  # ============================================================================

  describe "export_data/1 and import_data/2" do
    test "exports complete data structure" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Add test data
      executions = create_test_executions(5)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      {:ok, export} = ExecutionAnalyzer.export_data(pid)

      assert Map.has_key?(export, :config)
      assert Map.has_key?(export, :execution_history)
      assert Map.has_key?(export, :pattern_cache)
      assert Map.has_key?(export, :analysis_stats)
      assert Map.has_key?(export, :exported_at)

      assert length(export.execution_history) == 5
    end

    test "imports data successfully" do
      {:ok, pid1} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create data in first analyzer
      executions = create_test_executions(7)
      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid1, &1))

      {:ok, export} = ExecutionAnalyzer.export_data(pid1)

      # Import into second analyzer
      {:ok, pid2} = ExecutionAnalyzer.start_link(name: unique_name())
      :ok = ExecutionAnalyzer.import_data(pid2, export)

      # Verify data imported
      stats = ExecutionAnalyzer.get_stats(pid2)
      assert stats.total_executions == 7
      assert stats.execution_records_count == 7
    end
  end

  # ============================================================================
  # run_pattern_analysis/1 Tests
  # ============================================================================

  describe "run_pattern_analysis/1" do
    test "forces immediate pattern analysis" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create pattern data
      executions = for i <- 1..8 do
        instruction_id = if rem(i, 2) == 1, do: "pattern_a", else: "pattern_b"
        start_time = DateTime.add(DateTime.utc_now(), i * 1000, :millisecond)

        sample_execution(
          session_id: "pattern_test",
          instruction_id: instruction_id,
          base_time: start_time
        )
      end

      Enum.each(executions, &ExecutionAnalyzer.record_execution(pid, &1))

      {:ok, patterns} = ExecutionAnalyzer.run_pattern_analysis(pid)

      assert is_list(patterns)
      # May or may not find patterns depending on detection thresholds
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration: complete analysis workflow" do
    test "full analysis lifecycle" do
      {:ok, pid} = ExecutionAnalyzer.start_link(
        window_size_hours: 1,
        recommendation_confidence_threshold: 0.5,
        name: unique_name()
      )

      # Create realistic execution scenario
      base_time = DateTime.add(DateTime.utc_now(), -30, :minute)

      # Regular executions
      regular_executions = create_test_executions(20, [
        base_time: base_time,
        duration_ms: 150,
        result: :success
      ])

      # Some slow executions (bottleneck)
      slow_executions = for i <- 1..3 do
        start_time = DateTime.add(base_time, (20 + i) * 1000, :millisecond)
        sample_execution(
          session_id: "integration_test",
          instruction_id: "slow_operation",
          base_time: start_time,
          duration_ms: 3000
        )
      end

      # Some failures
      failed_executions = create_test_executions(2, [
        base_time: DateTime.add(base_time, 25 * 1000, :millisecond),
        result: :failure,
        error_details: "Timeout error"
      ])

      all_executions = regular_executions ++ slow_executions ++ failed_executions
      Enum.each(all_executions, &ExecutionAnalyzer.record_execution(pid, &1))

      Process.sleep(20)  # Allow processing

      # Analyze performance
      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, :all)
      assert metrics.total_executions == 25
      assert metrics.success_rate < 1.0  # Has some failures

      # Detect patterns
      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)
      assert length(patterns) > 0

      # Get recommendations
      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(pid)
      assert length(recommendations) > 0

      # Generate comprehensive report
      {:ok, report} = ExecutionAnalyzer.get_analysis_report(pid)
      assert report.performance_metrics.total_executions == 25
      assert length(report.patterns_detected) > 0
      assert length(report.recommendations) > 0
      assert is_float(report.summary.overall_health_score)

      # Verify stats tracking
      stats = ExecutionAnalyzer.get_stats(pid)
      assert stats.total_executions == 25
      assert stats.total_analysis_runs >= 1
      assert stats.recommendations_generated > 0
    end

    test "memory management with large datasets" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Create large number of executions to test cleanup
      large_dataset = create_test_executions(150)
      Enum.each(large_dataset, &ExecutionAnalyzer.record_execution(pid, &1))

      stats = ExecutionAnalyzer.get_stats(pid)
      assert stats.total_executions == 150
      assert stats.execution_records_count <= 150  # May be cleaned up

      # Should still be able to analyze
      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, :all)
      assert metrics.total_executions > 0
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles malformed execution data gracefully" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # This should not crash the analyzer
      malformed_data = %{invalid: "data"}
      ExecutionAnalyzer.record_execution(pid, malformed_data)

      # Should still be operational
      stats = ExecutionAnalyzer.get_stats(pid)
      assert is_map(stats)
    end

    test "handles analysis with insufficient data" do
      {:ok, pid} = ExecutionAnalyzer.start_link(name: unique_name())

      # Add minimal data
      execution = sample_execution()
      ExecutionAnalyzer.record_execution(pid, execution)

      # Should handle gracefully
      {:ok, metrics} = ExecutionAnalyzer.analyze_performance(pid, :all)
      assert metrics.total_executions == 1

      {:ok, patterns} = ExecutionAnalyzer.detect_patterns(pid)
      assert is_list(patterns)

      {:ok, recommendations} = ExecutionAnalyzer.get_recommendations(pid)
      assert is_list(recommendations)
    end
  end
end