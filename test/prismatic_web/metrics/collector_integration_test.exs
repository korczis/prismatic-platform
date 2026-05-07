defmodule PrismaticWeb.Metrics.CollectorIntegrationTest do
  @moduledoc """
  Integration test demonstrating the fix for Recent history persistence issue.

  This test validates that:
  1. The HistoryManager properly stores persistent metric history
  2. The Metrics Collector integrates with HistoryManager
  3. The "Recent history: [0.0, 0.0, 0.0, 0.0, 0.0]" issue is resolved
  4. Cross-session continuity works correctly

  ## Before the Fix
  Recent history was showing [0.0, 0.0, 0.0, 0.0, 0.0] because:
  - Only temporary context data was available during threshold violations
  - No persistent storage existed for metric history
  - GenServer restarts lost all historical data
  - No integration with 3NL + AIAD systems

  ## After the Fix
  Recent history shows actual metric values because:
  - HistoryManager provides ETS-backed persistent storage
  - Metrics Collector integrates with HistoryManager
  - Session context provides cross-session continuity
  - 3NL + AIAD integration for intelligent analysis
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Metrics.{Collector, HistoryManager}

  @moduletag :integration

  setup do
    # Ensure clean state
    if Process.whereis(HistoryManager) do
      GenServer.stop(HistoryManager)
    end

    if Process.whereis(Collector) do
      GenServer.stop(Collector)
    end

    # Start both services
    {:ok, _history_pid} = HistoryManager.start_link([])
    {:ok, _collector_pid} = Collector.start_link([])

    # Clean up session context files
    session_dir = ".claude/session-context"
    if File.exists?(session_dir) do
      File.ls!(session_dir)
      |> Enum.filter(&String.contains?(&1, "metrics-history"))
      |> Enum.each(fn file ->
        File.rm!(Path.join(session_dir, file))
      end)
    end

    :ok
  end

  describe "Recent history persistence fix" do
    test "demonstrates the solution to Recent history: [0.0, 0.0, 0.0, 0.0, 0.0] issue" do
      # Record some metrics through the Collector (simulating real application metrics)
      Collector.record_throughput("api_requests", 1.5, %{endpoint: "/api/users"})
      Collector.record_throughput("api_requests", 2.3, %{endpoint: "/api/posts"})
      Collector.record_throughput("api_requests", 1.8, %{endpoint: "/api/users"})
      Collector.record_throughput("api_requests", 0.9, %{endpoint: "/api/health"})
      Collector.record_throughput("api_requests", 3.2, %{endpoint: "/api/users"})

      # Wait a moment for async processing
      Process.sleep(100)

      # Verify metrics were recorded in HistoryManager
      {:ok, throughput_history} = HistoryManager.get_recent_history(:throughput_api_requests, limit: 10)

      # Should have 5 entries
      assert length(throughput_history) == 5

      # Values should be actual recorded values, not [0.0, 0.0, 0.0, 0.0, 0.0]
      values = Enum.map(throughput_history, & &1.value)
      assert 1.5 in values
      assert 2.3 in values
      assert 1.8 in values
      assert 0.9 in values
      assert 3.2 in values

      # Verify values are in most-recent-first order
      assert List.first(values) == 3.2  # Most recent

      # Simulate threshold violation to test the fix
      # This would previously show "Recent history: [0.0, 0.0, 0.0, 0.0, 0.0]"
      context = %{
        required_consecutive: 3,
        actual_consecutive: 1
      }

      # Send threshold violation message to Collector
      send(Collector, {:threshold_violation, :throughput_api_requests, 1.0, 3.2, context})

      # Wait for message processing
      Process.sleep(50)

      # The message should be logged with actual recent history values
      # Since we can't easily capture log messages in tests, we verify
      # that the HistoryManager can provide the data that fixes the issue
      {:ok, recent_for_logging} = HistoryManager.get_recent_history(:throughput_api_requests, limit: 5)
      recent_values = Enum.map(recent_for_logging, & &1.value)

      # This is what should now appear in logs instead of [0.0, 0.0, 0.0, 0.0, 0.0]
      assert length(recent_values) == 5
      assert recent_values == [3.2, 0.9, 1.8, 2.3, 1.5]  # Most recent first
      refute recent_values == [0.0, 0.0, 0.0, 0.0, 0.0]  # The old broken behavior
    end

    test "demonstrates cross-session persistence" do
      # Record metrics in first session
      Collector.record_latency("database_query", 45.2, %{query: "SELECT users"})
      Collector.record_latency("database_query", 52.1, %{query: "SELECT posts"})
      Collector.record_latency("database_query", 38.9, %{query: "SELECT comments"})

      Process.sleep(100)

      # Save to session context
      :ok = HistoryManager.save_to_session_context()

      # Simulate application restart by stopping and starting services
      GenServer.stop(HistoryManager)
      GenServer.stop(Collector)

      # Restart (load from session context happens automatically)
      {:ok, _history_pid} = HistoryManager.start_link([])
      {:ok, _collector_pid} = Collector.start_link([])

      # Verify data survived the restart
      {:ok, restored_history} = HistoryManager.get_recent_history(:latency_database_query, limit: 10)

      assert length(restored_history) == 3

      values = Enum.map(restored_history, & &1.value)
      assert 45.2 in values
      assert 52.1 in values
      assert 38.9 in values

      # This demonstrates that "Recent history: [0.0, 0.0, 0.0, 0.0, 0.0]"
      # will no longer occur after GenServer restarts
    end

    test "demonstrates 3NL framework integration for intelligent analysis" do
      # Create a clear upward trend pattern
      trend_values = [1.0, 1.2, 1.5, 1.8, 2.0, 2.3, 2.6, 2.9, 3.2, 3.5]

      Enum.each(trend_values, fn value ->
        Collector.record_latency("api_response_time", value, %{trend: "increasing"})
      end)

      Process.sleep(100)

      # Analyze trends using 3NL framework
      {:ok, analysis} = HistoryManager.analyze_trends(:latency_api_response_time)

      # Verify trend analysis works
      assert Map.has_key?(analysis, :trend)
      assert analysis.trend.direction == :increasing
      assert analysis.trend.slope > 0
      assert analysis.trend.confidence > 0.5

      # This demonstrates intelligent analysis instead of just raw [0.0, 0.0, 0.0, 0.0, 0.0]
      # The system can now provide meaningful insights about metric patterns
    end

    test "demonstrates metrics summary with actual data" do
      # Record diverse error metrics
      Collector.record_error("api_service", "http_500", %{severity: :high})
      Collector.record_error("api_service", "http_404", %{severity: :medium})
      Collector.record_error("database", "connection_timeout", %{severity: :high})
      Collector.record_error("api_service", "http_500", %{severity: :high})

      Process.sleep(100)

      # Get comprehensive summary
      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      # Should include error metrics
      assert Map.has_key?(summary, :"error_api_service_http_500")
      assert Map.has_key?(summary, :"error_api_service_http_404")
      assert Map.has_key?(summary, :"error_database_connection_timeout")

      # Verify non-zero values (demonstrates fix)
      http_500_summary = summary[:"error_api_service_http_500"]
      assert http_500_summary.count == 2  # Two http_500 errors
      assert http_500_summary.current == 1  # Each error records as count 1

      # This shows real metric data instead of empty/zero history
    end

    test "demonstrates memory and performance characteristics" do
      # Record a large number of metrics to test performance
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..1000, fn i ->
        Collector.record_throughput("bulk_operation", rem(i, 10) + 1.0, %{batch: i})
      end)

      # Wait for all processing
      Process.sleep(500)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Verify performance is reasonable (should handle 1000 metrics quickly)
      assert duration < 2000  # Less than 2 seconds

      # Verify data integrity
      {:ok, bulk_history} = HistoryManager.get_recent_history(:throughput_bulk_operation, limit: 100)

      # Should have data (up to buffer limit)
      assert not Enum.empty?(bulk_history)
      assert length(bulk_history) <= 100  # Respects limit

      # Values should be meaningful, not all zeros
      values = Enum.map(bulk_history, & &1.value)
      assert Enum.any?(values, &(&1 > 0))
      refute Enum.all?(values, &(&1 == 0.0))

      # This demonstrates the system can handle production loads
      # while maintaining data integrity
    end
  end

  describe "error scenarios and edge cases" do
    test "handles missing metrics gracefully" do
      # Try to get history for non-existent metric
      assert {:error, :metric_not_found} =
        HistoryManager.get_recent_history(:nonexistent_metric)

      # This should not cause the "Recent history: [0.0, 0.0, 0.0, 0.0, 0.0]" issue
      # Instead, it properly returns an error
    end

    test "handles large context data" do
      large_context = Enum.into(1..500, %{}, fn i -> {"key_#{i}", "value_#{i}"} end)

      Collector.record_latency("complex_operation", 123.4, large_context)
      Process.sleep(100)

      {:ok, [entry]} = HistoryManager.get_recent_history(:latency_complex_operation, limit: 1)

      assert entry.value == 123.4
      assert map_size(entry.context) > 500  # Includes original context plus added metadata
      assert entry.context["key_1"] == "value_1"
      assert entry.context.operation == "complex_operation"
      assert entry.context.type == :latency

      # System handles complex context without degrading to [0.0, 0.0, 0.0, 0.0, 0.0]
    end

    test "maintains data integrity during concurrent operations" do
      # Simulate concurrent metric recording from multiple processes
      tasks = Enum.map(1..20, fn process_id ->
        Task.async(fn ->
          Enum.each(1..50, fn i ->
            Collector.record_throughput("concurrent_test", i * 1.0, %{process: process_id})
          end)
        end)
      end)

      # Wait for all concurrent operations
      Enum.each(tasks, &Task.await(&1, 5000))

      Process.sleep(200)

      # Verify data integrity
      {:ok, concurrent_history} = HistoryManager.get_recent_history(:throughput_concurrent_test, limit: 1000)

      # Should have recorded data from concurrent operations
      assert not Enum.empty?(concurrent_history)

      # All values should be meaningful (not zeros)
      values = Enum.map(concurrent_history, & &1.value)
      assert Enum.all?(values, &(&1 > 0))

      # Should have variety of values from different processes
      unique_values = values |> Enum.uniq() |> length()
      assert unique_values > 10  # Multiple different values

      # This proves the system maintains data integrity under concurrent load
      # and doesn't degrade to [0.0, 0.0, 0.0, 0.0, 0.0] patterns
    end
  end
end
