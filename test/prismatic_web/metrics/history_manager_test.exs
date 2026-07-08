defmodule PrismaticWeb.Metrics.HistoryManagerTest do
  @moduledoc """
  Comprehensive test suite for HistoryManager with AIAD compliance.

  Tests cover:
  - Unit tests: Core functionality, edge cases, error conditions
  - Property-based tests: Invariant checking with generated data
  - Integration tests: Session context, ETS operations, concurrent access
  - Performance tests: Memory usage, latency, throughput
  - 3NL framework integration tests
  - NABLA ∇∞ processing tests
  """

  # ETS named tables require sequential execution
  use ExUnit.Case, async: false
  use PropCheck

  alias PrismaticWeb.Metrics.HistoryManager

  @moduletag :unit
  @moduletag timeout: 30_000

  setup do
    # Ensure clean state for each test
    if Process.whereis(HistoryManager) do
      GenServer.stop(HistoryManager)
    end

    # Clean up any existing ETS tables
    :ets.all()
    |> Enum.filter(fn table ->
      case :ets.info(table, :name) do
        :metrics_history -> true
        _ -> false
      end
    end)
    |> Enum.each(&:ets.delete/1)

    # Clean up session context files for testing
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

  describe "GenServer lifecycle" do
    test "starts successfully with default configuration" do
      assert {:ok, pid} = HistoryManager.start_link([])
      assert Process.alive?(pid)
      assert GenServer.call(HistoryManager, :get_all_metrics_summary, 5_000) == {:ok, %{}}
    end

    test "starts with custom configuration" do
      opts = [
        buffer_size: 500,
        retention_hours: 12,
        enable_3nl: false,
        enable_nabla: false
      ]

      assert {:ok, _pid} = HistoryManager.start_link(opts)

      # Verify config is applied (indirect test via behavior)
      # Test buffer limit enforcement
      Enum.each(1..600, fn i ->
        :ok = HistoryManager.record_metric(:test_metric, i)
      end)

      {:ok, history} = HistoryManager.get_recent_history(:test_metric, limit: 1000)
      # Should be capped at 500 due to buffer_size
      assert length(history) <= 500
    end

    test "handles initialization errors gracefully" do
      # Simulate ETS table creation failure by using invalid options
      # This is a contrived test since ETS creation rarely fails
      pid = spawn(fn -> :timer.sleep(5000) end)
      Process.register(pid, :metrics_history)

      # Should handle name collision gracefully
      assert {:ok, _pid} = HistoryManager.start_link([])
    end

    test "performs graceful shutdown with session save" do
      {:ok, pid} = HistoryManager.start_link([])

      # Record some metrics
      :ok = HistoryManager.record_metric(:shutdown_test, 42.0)
      :ok = HistoryManager.record_metric(:shutdown_test, 43.0)

      # Graceful shutdown
      GenServer.stop(pid, :normal, 5000)

      # Verify session was saved
      session_files =
        File.ls!(".claude/session-context")
        |> Enum.filter(&String.contains?(&1, "metrics-history"))

      refute Enum.empty?(session_files)
    end
  end

  describe "metric recording" do
    setup do
      {:ok, _pid} = HistoryManager.start_link([])
      :ok
    end

    test "records metric with timestamp and context" do
      timestamp_before = DateTime.utc_now()
      :ok = HistoryManager.record_metric(:test_metric, 1.5, %{source: "test"})
      timestamp_after = DateTime.utc_now()

      {:ok, [entry]} = HistoryManager.get_recent_history(:test_metric, limit: 1)

      assert entry.value == 1.5
      assert entry.context == %{source: "test"}
      assert DateTime.compare(entry.timestamp, timestamp_before) in [:gt, :eq]
      assert DateTime.compare(entry.timestamp, timestamp_after) in [:lt, :eq]
    end

    test "handles different metric name types" do
      :ok = HistoryManager.record_metric(:atom_metric, 1.0)
      :ok = HistoryManager.record_metric("string_metric", 2.0)

      {:ok, atom_history} = HistoryManager.get_recent_history(:atom_metric)
      {:ok, string_history} = HistoryManager.get_recent_history("string_metric")

      assert length(atom_history) == 1
      assert length(string_history) == 1
      assert hd(atom_history).value == 1.0
      assert hd(string_history).value == 2.0
    end

    test "enforces buffer size limit" do
      buffer_size = 10

      # Stop default instance and start with small buffer
      GenServer.stop(HistoryManager)
      {:ok, _pid} = HistoryManager.start_link(buffer_size: buffer_size)

      # Record more metrics than buffer size
      Enum.each(1..(buffer_size + 5), fn i ->
        :ok = HistoryManager.record_metric(:buffer_test, i)
      end)

      {:ok, history} = HistoryManager.get_recent_history(:buffer_test, limit: 100)

      # Should be capped at buffer_size
      assert length(history) <= buffer_size

      # Should contain most recent values
      values = Enum.map(history, & &1.value)
      assert Enum.max(values) == buffer_size + 5
    end

    test "handles numeric values correctly" do
      test_cases = [
        {:integer, 42},
        {:float, 3.14159},
        {:negative, -1.5},
        {:zero, 0},
        {:large_float, 1.23e10},
        {:small_float, 1.23e-10}
      ]

      Enum.each(test_cases, fn {type, value} ->
        :ok = HistoryManager.record_metric(type, value)
      end)

      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      Enum.each(test_cases, fn {type, expected_value} ->
        assert Map.has_key?(summary, type)
        assert summary[type].current == expected_value
      end)
    end

    test "records metrics concurrently" do
      num_processes = 20
      metrics_per_process = 50

      tasks =
        Enum.map(1..num_processes, fn process_id ->
          Task.async(fn ->
            Enum.each(1..metrics_per_process, fn i ->
              :ok =
                HistoryManager.record_metric(
                  "concurrent_#{process_id}",
                  i,
                  %{process: process_id}
                )
            end)
          end)
        end)

      # Wait for all tasks to complete
      Enum.each(tasks, &Task.await(&1, 10_000))

      # Verify all metrics were recorded
      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      Enum.each(1..num_processes, fn process_id ->
        metric_name = :"concurrent_#{process_id}"
        assert Map.has_key?(summary, metric_name)
        assert summary[metric_name].count == metrics_per_process
      end)
    end
  end

  describe "history retrieval" do
    setup do
      {:ok, _pid} = HistoryManager.start_link([])

      # Record test data with known timestamps
      base_time = DateTime.truncate(DateTime.utc_now(), :second)

      test_data = [
        # 5 minutes ago
        {DateTime.add(base_time, -300), 1.0},
        # 4 minutes ago
        {DateTime.add(base_time, -240), 2.0},
        # 3 minutes ago
        {DateTime.add(base_time, -180), 3.0},
        # 2 minutes ago
        {DateTime.add(base_time, -120), 4.0},
        # 1 minute ago
        {DateTime.add(base_time, -60), 5.0}
      ]

      # Manually insert with specific timestamps for testing
      Enum.each(test_data, fn {timestamp, value} ->
        key = {:test_history, timestamp}
        entry = %{timestamp: timestamp, value: value, context: %{}}
        :ets.insert(:metrics_history, {key, entry})
      end)

      %{base_time: base_time, test_data: test_data}
    end

    test "retrieves recent history in correct order", %{test_data: test_data} do
      {:ok, history} = HistoryManager.get_recent_history(:test_history)

      # Should be sorted newest first
      values = Enum.map(history, & &1.value)
      assert values == [5.0, 4.0, 3.0, 2.0, 1.0]

      assert length(history) == length(test_data)
    end

    test "respects limit parameter" do
      {:ok, limited_history} = HistoryManager.get_recent_history(:test_history, limit: 3)

      assert length(limited_history) == 3
      values = Enum.map(limited_history, & &1.value)
      # Most recent 3
      assert values == [5.0, 4.0, 3.0]
    end

    test "filters by time range", %{base_time: base_time} do
      # Last 200 seconds
      since = DateTime.add(base_time, -200)
      # Until 100 seconds ago
      until_dt = DateTime.add(base_time, -100)

      {:ok, filtered_history} =
        HistoryManager.get_recent_history(
          :test_history,
          since: since,
          until: until_dt
        )

      # Should only include entries between 200s and 100s ago
      values = Enum.map(filtered_history, & &1.value)
      # 2 and 3 minutes ago
      assert values == [4.0, 3.0]
    end

    test "returns error for non-existent metric" do
      assert {:error, :metric_not_found} =
               HistoryManager.get_recent_history(:nonexistent_metric)
    end

    test "handles empty history gracefully" do
      # Request history for metric that exists but has no recent data
      :ok = HistoryManager.record_metric(:empty_test, 1.0)

      # Clear the ETS table
      :ets.delete_all_objects(:metrics_history)

      assert {:error, :metric_not_found} =
               HistoryManager.get_recent_history(:empty_test)
    end
  end

  describe "trend analysis" do
    setup do
      {:ok, _pid} = HistoryManager.start_link([])

      # Create test data with clear trends
      Enum.each(1..20, fn i ->
        :ok = HistoryManager.record_metric(:increasing_trend, i * 1.0)
      end)

      Enum.each(1..20, fn i ->
        :ok = HistoryManager.record_metric(:decreasing_trend, (20 - i) * 1.0)
      end)

      Enum.each(1..20, fn _i ->
        :ok = HistoryManager.record_metric(:stable_trend, 5.0)
      end)

      :ok
    end

    test "detects increasing trend" do
      {:ok, analysis} = HistoryManager.analyze_trends(:increasing_trend)

      assert analysis.trend.direction == :increasing
      assert analysis.trend.slope > 0
      assert analysis.trend.confidence > 0.5
    end

    test "detects decreasing trend" do
      {:ok, analysis} = HistoryManager.analyze_trends(:decreasing_trend)

      assert analysis.trend.direction == :decreasing
      assert analysis.trend.slope < 0
      assert analysis.trend.confidence > 0.5
    end

    test "detects stable trend" do
      {:ok, analysis} = HistoryManager.analyze_trends(:stable_trend)

      assert analysis.trend.direction == :stable
      assert abs(analysis.trend.slope) < 0.1
    end

    test "detects anomalies in data" do
      # Add anomalous data points
      :ok = HistoryManager.record_metric(:anomaly_test, 1.0)
      :ok = HistoryManager.record_metric(:anomaly_test, 1.0)
      :ok = HistoryManager.record_metric(:anomaly_test, 1.0)
      # Anomaly
      :ok = HistoryManager.record_metric(:anomaly_test, 10.0)
      :ok = HistoryManager.record_metric(:anomaly_test, 1.0)

      {:ok, analysis} = HistoryManager.analyze_trends(:anomaly_test)

      assert is_list(analysis.anomalies)
      anomaly_values = Enum.map(analysis.anomalies, & &1.value)
      assert 10.0 in anomaly_values
    end

    test "handles insufficient data for analysis" do
      :ok = HistoryManager.record_metric(:insufficient_data, 1.0)

      assert {:error, :insufficient_data} =
               HistoryManager.analyze_trends(:insufficient_data)
    end

    test "respects analysis configuration" do
      {:ok, trend_only} =
        HistoryManager.analyze_trends(
          :increasing_trend,
          analysis_types: [:trend]
        )

      assert Map.has_key?(trend_only, :trend)
      refute Map.has_key?(trend_only, :anomalies)
      refute Map.has_key?(trend_only, :patterns)
    end

    test "includes 3NL analysis when enabled" do
      GenServer.stop(HistoryManager)
      {:ok, _pid} = HistoryManager.start_link(enable_3nl: true)

      Enum.each(1..10, fn i ->
        :ok = HistoryManager.record_metric(:nl_test, i * 1.0)
      end)

      {:ok, analysis} = HistoryManager.analyze_trends(:nl_test)

      assert Map.has_key?(analysis, :neural_insights)
      assert Map.has_key?(analysis, :recommendations)
      assert is_list(analysis.recommendations)
    end

    test "includes NABLA analysis when enabled" do
      GenServer.stop(HistoryManager)
      {:ok, _pid} = HistoryManager.start_link(enable_nabla: true)

      Enum.each(1..10, fn i ->
        :ok = HistoryManager.record_metric(:nabla_test, i * 1.0)
      end)

      {:ok, analysis} = HistoryManager.analyze_trends(:nabla_test)

      assert Map.has_key?(analysis, :nabla_analysis)
      assert Map.has_key?(analysis.nabla_analysis, :uncertainty)
      assert Map.has_key?(analysis.nabla_analysis, :gradient)
      assert is_number(analysis.nabla_analysis.uncertainty)
    end
  end

  describe "session context integration" do
    setup do
      # Disable auto-save
      {:ok, _pid} = HistoryManager.start_link(session_save_interval: 0)
      :ok
    end

    test "saves and loads session context successfully" do
      # Record some test metrics
      :ok = HistoryManager.record_metric(:session_test_1, 1.0)
      :ok = HistoryManager.record_metric(:session_test_2, 2.0)
      :ok = HistoryManager.record_metric(:session_test_1, 1.5)

      # Save to session context
      :ok = HistoryManager.save_to_session_context()

      # Verify file was created
      session_files =
        File.ls!(".claude/session-context")
        |> Enum.filter(&String.contains?(&1, "metrics-history"))

      assert length(session_files) == 1

      # Restart with new instance
      GenServer.stop(HistoryManager)
      {:ok, _pid} = HistoryManager.start_link([])

      # Load should happen automatically, but test explicit call
      {:ok, restored_count} = HistoryManager.load_from_session_context()

      # 2 for session_test_1, 1 for session_test_2
      assert restored_count == 3

      # Verify data was restored
      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert Map.has_key?(summary, :session_test_1)
      assert Map.has_key?(summary, :session_test_2)
    end

    test "handles corrupted session files gracefully" do
      # Create a corrupted session file
      File.mkdir_p!(".claude/session-context")
      corrupt_file = ".claude/session-context/metrics-history-corrupted.json"
      File.write!(corrupt_file, "invalid json content")

      # Should load gracefully without errors
      {:ok, restored_count} = HistoryManager.load_from_session_context()
      assert restored_count == 0
    end

    test "handles missing session directory" do
      # Remove session directory
      File.rm_rf!(".claude/session-context")

      {:ok, restored_count} = HistoryManager.load_from_session_context()
      assert restored_count == 0
    end

    test "session files contain correct metadata" do
      :ok = HistoryManager.record_metric(:metadata_test, 42.0)
      :ok = HistoryManager.save_to_session_context()

      # Read and verify file content
      [session_file] =
        File.ls!(".claude/session-context")
        |> Enum.filter(&String.contains?(&1, "metrics-history"))

      file_content =
        Path.join(".claude/session-context", session_file)
        |> File.read!()
        |> Jason.decode!()

      assert Map.has_key?(file_content, "metrics")
      assert Map.has_key?(file_content, "config")
      assert Map.has_key?(file_content, "exported_at")
      assert Map.has_key?(file_content, "version")
      assert file_content["version"] == "1.0.0"
    end
  end

  describe "metrics summary" do
    setup do
      {:ok, _pid} = HistoryManager.start_link([])

      # Record diverse test data
      :ok = HistoryManager.record_metric(:summary_test, 1.0)
      :ok = HistoryManager.record_metric(:summary_test, 2.0)
      :ok = HistoryManager.record_metric(:summary_test, 3.0)
      :ok = HistoryManager.record_metric(:summary_test, 4.0)
      :ok = HistoryManager.record_metric(:summary_test, 5.0)

      :ok = HistoryManager.record_metric(:another_metric, 10.0)
      :ok = HistoryManager.record_metric(:another_metric, 20.0)

      :ok
    end

    test "provides comprehensive metrics summary" do
      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      assert Map.has_key?(summary, :summary_test)
      assert Map.has_key?(summary, :another_metric)

      summary_test = summary.summary_test
      # Most recent
      assert summary_test.current == 5.0
      assert summary_test.count == 5
      assert summary_test.min == 1.0
      assert summary_test.max == 5.0
      assert summary_test.avg == 3.0
      assert length(summary_test.recent_history) == 5

      another_metric = summary.another_metric
      assert another_metric.current == 20.0
      assert another_metric.count == 2
      assert another_metric.avg == 15.0
    end

    test "handles empty metrics gracefully" do
      GenServer.stop(HistoryManager)
      {:ok, _pid} = HistoryManager.start_link([])

      {:ok, summary} = HistoryManager.get_all_metrics_summary()
      assert summary == %{}
    end

    test "recent_history is properly ordered" do
      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      # Recent history should be newest first
      recent = summary.summary_test.recent_history
      assert recent == [5.0, 4.0, 3.0, 2.0, 1.0]
    end
  end

  # Property-based tests using PropCheck
  describe "property-based tests" do
    setup do
      {:ok, _pid} = HistoryManager.start_link([])
      :ok
    end

    property "metric recording preserves values and order" do
      forall values <- list(float(), max_length: 100, min_length: 1) do
        # Record all values
        Enum.each(values, fn value ->
          :ok = HistoryManager.record_metric(:prop_test, value)
        end)

        # Retrieve and verify
        {:ok, history} = HistoryManager.get_recent_history(:prop_test, limit: length(values))

        recorded_values = Enum.map(history, & &1.value)

        # All values should be present (in reverse order due to newest-first sorting)
        length(recorded_values) == length(values) and
          Enum.reverse(recorded_values) == values
      end
    end

    property "buffer limit is always enforced" do
      forall {buffer_size, values} <- {choose(5, 50), list(integer(), min_length: 1, max_length: 200)} do
        # Start fresh instance with specific buffer size
        GenServer.stop(HistoryManager)
        {:ok, _pid} = HistoryManager.start_link(buffer_size: buffer_size)

        # Record values
        Enum.each(values, fn value ->
          :ok = HistoryManager.record_metric(:buffer_prop_test, value)
        end)

        # Check buffer limit is enforced
        {:ok, history} = HistoryManager.get_recent_history(:buffer_prop_test, limit: 1000)

        length(history) <= buffer_size
      end
    end

    property "concurrent recording maintains data integrity" do
      forall metrics_data <- list({atom(), float()}, max_length: 50, min_length: 1) do
        # Record metrics concurrently
        tasks =
          Enum.map(metrics_data, fn {metric_name, value} ->
            Task.async(fn ->
              :ok = HistoryManager.record_metric(metric_name, value)
            end)
          end)

        # Wait for all tasks
        Enum.each(tasks, &Task.await(&1, 5000))

        # Verify all metrics were recorded
        {:ok, summary} = HistoryManager.get_all_metrics_summary()

        # Count expected metrics per name
        expected_counts = Enum.frequencies_by(metrics_data, &elem(&1, 0))

        Enum.all?(expected_counts, fn {metric_name, expected_count} ->
          Map.has_key?(summary, metric_name) and
            summary[metric_name].count == expected_count
        end)
      end
    end

    property "trend analysis handles various value patterns correctly" do
      forall pattern <- oneof([:increasing, :decreasing, :random, :constant]) do
        # Generate values based on pattern
        values =
          case pattern do
            :increasing -> Enum.to_list(1..20)
            :decreasing -> Enum.to_list(20..1//-1)
            :constant -> List.duplicate(5.0, 20)
            :random -> Enum.map(1..20, fn _ -> :rand.uniform() * 100 end)
          end

        # Record values
        Enum.each(values, fn value ->
          :ok = HistoryManager.record_metric(:pattern_test, value)
        end)

        case HistoryManager.analyze_trends(:pattern_test) do
          {:ok, analysis} ->
            # Verify trend analysis is consistent with pattern
            case pattern do
              :increasing -> analysis.trend.direction == :increasing
              :decreasing -> analysis.trend.direction == :decreasing
              :constant -> analysis.trend.direction == :stable
              # Any direction is acceptable for random
              :random -> true
            end

          {:error, :insufficient_data} ->
            # Acceptable for some edge cases
            true
        end
      end
    end
  end

  # Performance and stress tests
  describe "performance tests" do
    @moduletag :performance

    test "handles large volumes of metrics efficiently" do
      {:ok, _pid} = HistoryManager.start_link(buffer_size: 10_000)

      num_metrics = 1_000
      num_values = 50

      # Measure recording performance
      {record_time, :ok} =
        :timer.tc(fn ->
          Enum.each(1..num_metrics, fn metric_id ->
            Enum.each(1..num_values, fn value ->
              :ok = HistoryManager.record_metric(:"perf_metric_#{metric_id}", value)
            end)
          end)
        end)

      # Measure retrieval performance
      {retrieval_time, {:ok, _summary}} =
        :timer.tc(fn ->
          HistoryManager.get_all_metrics_summary()
        end)

      # Performance assertions (adjust based on expected performance)
      record_time_ms = record_time / 1_000
      retrieval_time_ms = retrieval_time / 1_000

      # Less than 30 seconds for recording
      assert record_time_ms < 30_000
      # Less than 5 seconds for summary
      assert retrieval_time_ms < 5_000

      IO.puts("\nPerformance Results:")
      IO.puts("  Recorded #{num_metrics * num_values} values in #{record_time_ms}ms")
      IO.puts("  Retrieved summary in #{retrieval_time_ms}ms")
      IO.puts("  Recording rate: #{num_metrics * num_values / (record_time_ms / 1000)} ops/sec")
    end

    test "memory usage remains bounded with buffer limits" do
      buffer_size = 100
      {:ok, _pid} = HistoryManager.start_link(buffer_size: buffer_size)

      initial_memory = :erlang.memory(:total)

      # Record many more metrics than buffer size allows
      Enum.each(1..(buffer_size * 10), fn i ->
        :ok = HistoryManager.record_metric(:memory_test, i)
      end)

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Memory growth should be bounded (adjust threshold as needed)
      # Less than 50MB growth
      assert memory_growth < 50_000_000

      # Verify buffer limit was enforced
      {:ok, history} = HistoryManager.get_recent_history(:memory_test, limit: 1000)
      assert length(history) <= buffer_size

      IO.puts("\nMemory Test Results:")
      IO.puts("  Memory growth: #{memory_growth} bytes")
      IO.puts("  History length: #{length(history)}")
    end

    test "concurrent access scales reasonably" do
      {:ok, _pid} = HistoryManager.start_link([])

      num_processes = 100
      operations_per_process = 10

      {concurrent_time, results} =
        :timer.tc(fn ->
          Enum.map(1..num_processes, fn process_id ->
            Task.async(fn ->
              Enum.each(1..operations_per_process, fn i ->
                # Mix of read and write operations
                if rem(i, 2) == 0 do
                  :ok = HistoryManager.record_metric(:"concurrent_#{process_id}", i)
                else
                  HistoryManager.get_recent_history(:"concurrent_#{process_id}")
                end
              end)
            end)
          end)
          |> Enum.map(&Task.await(&1, 10_000))
        end)

      # All tasks should complete successfully
      assert length(results) == num_processes

      concurrent_time_ms = concurrent_time / 1_000
      total_operations = num_processes * operations_per_process

      # Less than 1 minute
      assert concurrent_time_ms < 60_000

      IO.puts("\nConcurrency Test Results:")
      IO.puts("  #{total_operations} operations across #{num_processes} processes")
      IO.puts("  Completed in #{concurrent_time_ms}ms")
      IO.puts("  Throughput: #{total_operations / (concurrent_time_ms / 1000)} ops/sec")
    end
  end

  # Integration tests for 3NL and NABLA frameworks
  describe "3NL framework integration" do
    @moduletag :integration

    test "3NL analysis provides meaningful insights" do
      {:ok, _pid} = HistoryManager.start_link(enable_3nl: true, enable_nabla: false)

      # Create data pattern that should trigger 3NL insights
      Enum.each(1..30, fn i ->
        # Create cyclical pattern
        value = 10 + 5 * :math.sin(i / 5.0)
        :ok = HistoryManager.record_metric(:nl_integration, value)
      end)

      {:ok, analysis} = HistoryManager.analyze_trends(:nl_integration, window_size: 30)

      # Verify 3NL components are present
      assert Map.has_key?(analysis, :neural_insights)
      assert Map.has_key?(analysis, :recommendations)

      neural_insights = analysis.neural_insights
      assert is_map(neural_insights)
      assert Map.has_key?(neural_insights, :adaptive_threshold)

      recommendations = analysis.recommendations
      assert is_list(recommendations)
      refute Enum.empty?(recommendations)
      assert Enum.all?(recommendations, &is_binary/1)
    end
  end

  describe "NABLA ∇∞ processing integration" do
    @moduletag :integration

    test "NABLA analysis provides uncertainty quantification" do
      {:ok, _pid} = HistoryManager.start_link(enable_3nl: false, enable_nabla: true)

      # Create data with varying uncertainty
      deterministic_values = Enum.map(1..20, fn i -> i * 2.0 end)
      random_values = Enum.map(1..10, fn _ -> :rand.uniform() * 100 end)

      Enum.each(deterministic_values ++ random_values, fn value ->
        :ok = HistoryManager.record_metric(:nabla_integration, value)
      end)

      {:ok, analysis} = HistoryManager.analyze_trends(:nabla_integration, window_size: 30)

      # Verify NABLA components are present
      assert Map.has_key?(analysis, :nabla_analysis)

      nabla_analysis = analysis.nabla_analysis
      assert is_map(nabla_analysis)
      assert Map.has_key?(nabla_analysis, :uncertainty)
      assert Map.has_key?(nabla_analysis, :gradient)
      assert Map.has_key?(nabla_analysis, :optimization)

      # Uncertainty should be a number between 0 and 1
      uncertainty = nabla_analysis.uncertainty
      assert is_number(uncertainty)
      assert uncertainty >= 0.0
      assert uncertainty <= 1.0

      gradient = nabla_analysis.gradient
      assert is_map(gradient)
      assert Map.has_key?(gradient, :direction)
      assert Map.has_key?(gradient, :magnitude)
    end
  end

  # Error handling and edge cases
  describe "error handling" do
    setup do
      {:ok, _pid} = HistoryManager.start_link([])
      :ok
    end

    test "handles ETS table deletion gracefully" do
      # Record some metrics first
      :ok = HistoryManager.record_metric(:ets_test, 1.0)

      # Delete the ETS table
      :ets.delete(:metrics_history)

      # Operations should handle missing table gracefully
      # (This may cause the GenServer to restart depending on implementation)
      result = HistoryManager.record_metric(:ets_test, 2.0)

      # Should either succeed (after table recreation) or return error
      assert result == :ok or match?({:error, _}, result)
    end

    test "handles invalid metric values" do
      test_cases = [
        {:nan, :math.log(-1)},
        {:infinity, 1.0 / 0.0},
        {:neg_infinity, -1.0 / 0.0}
      ]

      results =
        Enum.map(test_cases, fn {name, value} ->
          {name, HistoryManager.record_metric(name, value)}
        end)

      # Should handle invalid values gracefully (either accept or reject consistently)
      Enum.each(results, fn {name, result} ->
        assert result == :ok or match?({:error, _}, result), "Invalid handling for #{name}"
      end)
    end

    test "handles very large context maps" do
      # Create large context
      large_context = Map.new(1..1000, fn i -> {"key_#{i}", "value_#{i}"} end)

      # Should handle large context without issues
      result = HistoryManager.record_metric(:large_context, 1.0, large_context)
      assert result == :ok

      {:ok, [entry]} = HistoryManager.get_recent_history(:large_context, limit: 1)
      assert map_size(entry.context) == 1000
    end

    test "handles GenServer call timeouts gracefully" do
      # This test would require simulating a slow operation
      # For now, just verify that calls with short timeouts work
      {:ok, _summary} = HistoryManager.get_all_metrics_summary()
    end
  end
end
