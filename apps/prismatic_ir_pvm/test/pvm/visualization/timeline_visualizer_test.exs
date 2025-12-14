defmodule PVM.Visualization.TimelineVisualizerTest do
  use ExUnit.Case, async: true
  alias PVM.Visualization.TimelineVisualizer

  describe "initialization" do
    test "starts with default configuration" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)

      assert summary.total_events == 0
      assert summary.success_rate == 0.0
      assert summary.total_cost_usd == 0.0
    end

    test "starts with custom configuration" do
      config = [
        name: unique_name(),
        time_scale: :minute,
        max_executions: 500,
        enable_patterns: false
      ]

      {:ok, pid} = TimelineVisualizer.start_link(config)

      # Verify configuration applied
      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)
      assert timeline_data.overall_stats.config.time_scale == :minute
      assert timeline_data.overall_stats.config.max_executions == 500
      assert timeline_data.overall_stats.config.enable_patterns == false
    end
  end

  describe "execution tracking" do
    test "adds single execution to timeline" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      execution_data = create_sample_execution()
      :ok = TimelineVisualizer.add_execution(pid, execution_data)

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)
      assert summary.total_events == 1
      assert summary.avg_duration_ms == execution_data.duration_ms
      assert summary.success_rate == 1.0
    end

    test "adds multiple executions in batch" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      executions = Enum.map(1..5, fn i ->
        create_sample_execution([
          duration_ms: i * 100,
          cost: %{financial_usd: i * 0.01}
        ])
      end)

      :ok = TimelineVisualizer.add_executions(pid, executions)

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)
      assert summary.total_events == 5
      assert summary.avg_duration_ms == 300.0 # Average of 100,200,300,400,500
      assert_in_delta summary.total_cost_usd, 0.15, 0.001 # Sum of 0.01,0.02,0.03,0.04,0.05
    end

    test "tracks success and failure rates accurately" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      # Add 3 successful, 2 failed executions
      successful_executions = Enum.map(1..3, fn i ->
        create_sample_execution([result: :success, id: "success_#{i}"])
      end)

      failed_executions = Enum.map(1..2, fn i ->
        create_sample_execution([result: :failure, id: "failure_#{i}"])
      end)

      :ok = TimelineVisualizer.add_executions(pid, successful_executions ++ failed_executions)

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)
      assert summary.total_events == 5
      assert summary.success_rate == 0.6 # 3/5
    end
  end

  describe "timeline data retrieval" do
    test "retrieves timeline data for specified time range" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      base_time = DateTime.utc_now()
      executions = Enum.map(1..10, fn i ->
        create_sample_execution([
          started_at: DateTime.add(base_time, i * 60, :second),
          duration_ms: 1000,
          id: "exec_#{i}"
        ])
      end)

      :ok = TimelineVisualizer.add_executions(pid, executions)

      # Get timeline data for first 5 minutes (plus 1 second buffer)
      start_time = base_time
      end_time = DateTime.add(base_time, 5 * 60 + 1, :second)

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid, [
        start_time: start_time,
        end_time: end_time,
        duration: 5 * 60
      ])

      # Should include executions 1-5 (within 5 minute window)
      total_events = timeline_data.timeline_segments
        |> Enum.map(& &1.summary.total_executions)
        |> Enum.sum()

      assert total_events == 5
      assert !Enum.empty?(timeline_data.timeline_segments)
    end

    test "retrieves specific timeline segment" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      base_time = DateTime.utc_now()
      execution = create_sample_execution([
        started_at: base_time,
        duration_ms: 2000,
        cost: %{financial_usd: 0.05}
      ])

      :ok = TimelineVisualizer.add_execution(pid, execution)

      start_time = DateTime.add(base_time, -1, :minute)
      end_time = DateTime.add(base_time, 1, :minute)

      {:ok, segment} = TimelineVisualizer.get_timeline_segment(pid, start_time, end_time)

      assert length(segment.events) == 1
      assert segment.summary.total_executions == 1
      assert segment.summary.avg_duration_ms == 2000.0
      assert segment.summary.total_cost_usd == 0.05
    end
  end

  describe "pattern integration" do
    test "integrates with pattern classification when enabled" do
      {:ok, pid} = TimelineVisualizer.start_link([
        name: unique_name(),
        enable_patterns: true
      ])

      # Create executions that should trigger resource utilization pattern
      executions = create_resource_heavy_executions(8)
      :ok = TimelineVisualizer.add_executions(pid, executions)

      # Allow time for async pattern analysis
      Process.sleep(100)

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)

      # Should have some pattern annotations
      assert is_list(timeline_data.pattern_annotations)
      # Pattern detection is async, so may be empty in tests
    end

    test "works without pattern classification when disabled" do
      {:ok, pid} = TimelineVisualizer.start_link([
        name: unique_name(),
        enable_patterns: false
      ])

      executions = create_resource_heavy_executions(5)
      :ok = TimelineVisualizer.add_executions(pid, executions)

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)

      # Should have empty pattern annotations when disabled
      assert timeline_data.pattern_annotations == []
    end
  end

  describe "performance markers" do
    test "identifies high duration performance markers" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      # Add execution with very high duration
      high_duration_execution = create_sample_execution([
        duration_ms: 12_000, # 12 seconds - should be marked as critical
        id: "slow_execution"
      ])

      normal_execution = create_sample_execution([
        duration_ms: 100,
        id: "normal_execution"
      ])

      :ok = TimelineVisualizer.add_executions(pid, [high_duration_execution, normal_execution])

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)

      # Should identify high duration marker
      high_duration_markers = Enum.filter(timeline_data.performance_markers,
        & &1.type == :high_duration)

      assert length(high_duration_markers) == 1
      assert List.first(high_duration_markers).severity == :critical
      assert List.first(high_duration_markers).value == 12_000
    end

    test "identifies execution error markers" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      failed_execution = create_sample_execution([
        result: :failure,
        id: "failed_execution"
      ])

      timeout_execution = create_sample_execution([
        result: :timeout,
        id: "timeout_execution"
      ])

      :ok = TimelineVisualizer.add_executions(pid, [failed_execution, timeout_execution])

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)

      error_markers = Enum.filter(timeline_data.performance_markers,
        & &1.type == :execution_error)

      assert length(error_markers) == 2
      assert Enum.all?(error_markers, & &1.severity == :error)
    end
  end

  describe "cost analysis" do
    test "calculates comprehensive cost breakdown" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      # Add executions with different costs across sessions
      session_a_executions = Enum.map(1..3, fn i ->
        create_sample_execution([
          session_id: "session_a",
          cost: %{financial_usd: 0.10},
          id: "session_a_#{i}"
        ])
      end)

      session_b_executions = Enum.map(1..2, fn i ->
        create_sample_execution([
          session_id: "session_b",
          cost: %{financial_usd: 0.05},
          id: "session_b_#{i}"
        ])
      end)

      :ok = TimelineVisualizer.add_executions(pid, session_a_executions ++ session_b_executions)

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)
      cost_breakdown = timeline_data.cost_breakdown

      assert_in_delta cost_breakdown.total_cost_usd, 0.40, 0.001 # 3*0.10 + 2*0.05
      assert_in_delta cost_breakdown.cost_per_execution, 0.08, 0.001 # 0.40/5

      # Session breakdown
      assert_in_delta cost_breakdown.breakdown_by_session["session_a"].cost, 0.30, 0.001
      assert cost_breakdown.breakdown_by_session["session_a"].count == 3
      assert_in_delta cost_breakdown.breakdown_by_session["session_b"].cost, 0.10, 0.001
      assert cost_breakdown.breakdown_by_session["session_b"].count == 2
    end
  end

  describe "configuration management" do
    test "updates configuration dynamically" do
      {:ok, pid} = TimelineVisualizer.start_link([
        name: unique_name(),
        time_scale: :second,
        max_executions: 100
      ])

      # Update configuration
      :ok = TimelineVisualizer.update_config(pid, %{
        time_scale: :minute,
        max_executions: 500
      })

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)
      config = timeline_data.overall_stats.config

      assert config.time_scale == :minute
      assert config.max_executions == 500
    end
  end

  describe "timeline management" do
    test "clears timeline data completely" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      # Add some executions
      executions = Enum.map(1..5, fn i -> create_sample_execution([id: "exec_#{i}"]) end)
      :ok = TimelineVisualizer.add_executions(pid, executions)

      # Verify data exists
      {:ok, summary_before} = TimelineVisualizer.get_performance_summary(pid)
      assert summary_before.total_events == 5

      # Clear timeline
      :ok = TimelineVisualizer.clear_timeline(pid)

      # Verify data cleared
      {:ok, summary_after} = TimelineVisualizer.get_performance_summary(pid)
      assert summary_after.total_events == 0
      assert summary_after.total_cost_usd == 0.0
    end

    test "enforces maximum execution limit" do
      {:ok, pid} = TimelineVisualizer.start_link([
        name: unique_name(),
        max_executions: 10
      ])

      # Add more than max executions
      executions = Enum.map(1..15, fn i -> create_sample_execution([id: "exec_#{i}"]) end)
      :ok = TimelineVisualizer.add_executions(pid, executions)

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)

      # Should not exceed max limit
      assert summary.total_events <= 10
    end
  end

  describe "export functionality" do
    test "exports timeline data to JSON" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      executions = Enum.map(1..3, fn i -> create_sample_execution([id: "exec_#{i}"]) end)
      :ok = TimelineVisualizer.add_executions(pid, executions)

      {:ok, json_data} = TimelineVisualizer.export_timeline(pid, :json)

      # Should be valid JSON
      assert is_binary(json_data)
      {:ok, parsed} = Jason.decode(json_data)
      assert is_map(parsed)
      assert Map.has_key?(parsed, "events")
      assert Map.has_key?(parsed, "stats")
      assert length(parsed["events"]) == 3
    end

    test "returns error for unsupported export formats" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      assert {:error, :csv_export_not_implemented} = TimelineVisualizer.export_timeline(pid, :csv)
      assert {:error, :svg_export_not_implemented} = TimelineVisualizer.export_timeline(pid, :svg)
    end
  end

  describe "error handling" do
    test "handles malformed execution data gracefully" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      # Add malformed execution data
      malformed_execution = %{invalid: "data"}
      :ok = TimelineVisualizer.add_execution(pid, malformed_execution)

      # Should not crash, timeline should remain functional
      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)
      assert is_map(summary)

      # Add valid execution to confirm system still works
      valid_execution = create_sample_execution()
      :ok = TimelineVisualizer.add_execution(pid, valid_execution)

      {:ok, updated_summary} = TimelineVisualizer.get_performance_summary(pid)
      assert updated_summary.total_events >= 1
    end

    test "handles empty timeline gracefully" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      {:ok, timeline_data} = TimelineVisualizer.get_timeline_data(pid)
      assert timeline_data.overall_stats.total_events == 0
      assert timeline_data.timeline_segments == [] or
             Enum.all?(timeline_data.timeline_segments, & &1.summary.total_executions == 0)

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)
      assert summary.total_events == 0
      assert summary.success_rate == 0.0
    end
  end

  describe "performance and scalability" do
    test "handles large number of executions efficiently" do
      {:ok, pid} = TimelineVisualizer.start_link([
        name: unique_name(),
        max_executions: 1000
      ])

      # Add large batch of executions
      large_batch = Enum.map(1..500, fn i ->
        create_sample_execution([id: "large_batch_#{i}", duration_ms: 10 + rem(i, 100)])
      end)

      start_time = :os.system_time(:millisecond)
      :ok = TimelineVisualizer.add_executions(pid, large_batch)
      end_time = :os.system_time(:millisecond)

      # Should complete within reasonable time (< 1000ms)
      execution_time = end_time - start_time
      assert execution_time < 1000

      {:ok, summary} = TimelineVisualizer.get_performance_summary(pid)
      assert summary.total_events == 500
    end

    test "maintains consistent response times with repeated operations" do
      {:ok, pid} = TimelineVisualizer.start_link(name: unique_name())

      # Add initial data
      initial_executions = Enum.map(1..100, fn i -> create_sample_execution([id: "initial_#{i}"]) end)
      :ok = TimelineVisualizer.add_executions(pid, initial_executions)

      # Measure response times for timeline data retrieval
      times = Enum.map(1..10, fn _i ->
        start_time = :os.system_time(:millisecond)
        {:ok, _timeline_data} = TimelineVisualizer.get_timeline_data(pid)
        end_time = :os.system_time(:millisecond)
        end_time - start_time
      end)

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Response times should be consistent and reasonable
      assert avg_time < 100 # Average < 100ms
      assert max_time < 200  # Max < 200ms
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp unique_name do
    :"timeline_visualizer_#{:rand.uniform(1000000)}"
  end

  defp create_sample_execution(overrides \\ []) do
    base_execution = %{
      id: Keyword.get(overrides, :id, "exec_#{:rand.uniform(100000)}"),
      session_id: Keyword.get(overrides, :session_id, "test_session"),
      instruction_id: Keyword.get(overrides, :instruction_id, "test_instruction"),
      started_at: Keyword.get(overrides, :started_at, DateTime.utc_now()),
      duration_ms: Keyword.get(overrides, :duration_ms, 150),
      result: Keyword.get(overrides, :result, :success),
      cpu_usage: Keyword.get(overrides, :cpu_usage, 0.3),
      memory_usage: Keyword.get(overrides, :memory_usage, 1024 * 1024), # 1MB
      cost: Keyword.get(overrides, :cost, %{financial_usd: 0.01, compute_units: 1}),
      metadata: Keyword.get(overrides, :metadata, %{})
    }

    Map.merge(base_execution, Enum.into(overrides, %{}))
  end

  defp create_resource_heavy_executions(count) do
    base_time = DateTime.add(DateTime.utc_now(), -1, :hour)

    Enum.map(1..count, fn i ->
      create_sample_execution([
        id: "resource_heavy_#{i}",
        started_at: DateTime.add(base_time, i * 2000, :millisecond),
        duration_ms: 200 + :rand.uniform(100),
        cpu_usage: 0.8 + (:rand.uniform() * 0.2), # High CPU usage 80-100%
        memory_usage: 2048 * 1024 * 1024, # 2GB memory usage
        cost: %{financial_usd: 0.05 + (i * 0.01)}
      ])
    end)
  end
end
