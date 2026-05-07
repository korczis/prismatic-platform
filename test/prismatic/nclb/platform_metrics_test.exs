defmodule Prismatic.NCLB.PlatformMetricsTest do
  use ExUnit.Case, async: false
  alias Prismatic.NCLB.PlatformMetrics

  describe "PlatformMetrics" do
    setup do
      # Start the GenServer for testing
      {:ok, pid} = PlatformMetrics.start_link(collection_interval_ms: 1000)

      on_exit(fn ->
        if Process.alive?(pid) do
          GenServer.stop(pid)
        end
      end)

      %{pid: pid}
    end

    test "starts successfully and collects initial metrics" do
      # Wait for initial collection
      Process.sleep(1500)

      assert {:ok, metrics} = PlatformMetrics.get_metrics()
      assert is_map(metrics)

      # Check that all expected categories are present
      expected_categories = [:agents, :commands, :platform, :performance, :infrastructure, :quality, :evolution]
      Enum.each(expected_categories, fn category ->
        assert Map.has_key?(metrics, category), "Missing category: #{category}"
      end)

      # Check that collection metadata is present
      assert Map.has_key?(metrics, :collection_meta)
      assert is_number(metrics.collection_meta.collection_time_ms)
    end

    test "get_metric returns specific metric values" do
      # Wait for initial collection
      Process.sleep(1500)

      # Test getting a specific metric
      assert {:ok, agent_count} = PlatformMetrics.get_metric(:agents, :aiad_agents)
      assert is_number(agent_count)

      # Test getting a non-existent metric
      assert {:error, :metric_not_found} = PlatformMetrics.get_metric(:agents, :non_existent)

      # Test getting metric from non-existent category
      assert {:error, :metric_not_found} = PlatformMetrics.get_metric(:invalid_category, :some_metric)
    end

    test "get_metric with fallback returns fallback for missing metrics" do
      # Wait for initial collection
      Process.sleep(1500)

      # Test fallback for missing metric
      assert 999 = PlatformMetrics.get_metric(:agents, :non_existent, 999)

      # Test that existing metric is returned instead of fallback
      assert {:ok, actual_value} = PlatformMetrics.get_metric(:agents, :aiad_agents)
      returned_value = PlatformMetrics.get_metric(:agents, :aiad_agents, 999)
      assert returned_value == actual_value
      assert returned_value != 999
    end

    test "get_metric_string formats metrics for documentation" do
      # Wait for initial collection
      Process.sleep(1500)

      # Test default formatting
      metric_string = PlatformMetrics.get_metric_string(:agents, :aiad_agents)
      assert is_binary(metric_string)
      assert metric_string != ""

      # Test raw formatting
      raw_string = PlatformMetrics.get_metric_string(:agents, :aiad_agents, :raw)
      assert is_binary(raw_string)
      assert String.match?(raw_string, ~r/^\d+$/)

      # Test missing metric formatting
      missing_string = PlatformMetrics.get_metric_string(:agents, :non_existent)
      assert String.contains?(missing_string, "METRIC_NOT_AVAILABLE")
    end

    test "collect_now forces immediate collection" do
      # Get initial status
      initial_status = PlatformMetrics.get_status()
      initial_count = initial_status.collection_count

      # Force collection
      PlatformMetrics.collect_now()

      # Wait for collection to complete
      Process.sleep(2000)

      # Check that collection count increased
      new_status = PlatformMetrics.get_status()
      assert new_status.collection_count > initial_count
    end

    test "get_status returns collection status information" do
      status = PlatformMetrics.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :last_collection)
      assert Map.has_key?(status, :collection_count)
      assert Map.has_key?(status, :errors)
      assert Map.has_key?(status, :collecting)

      assert is_number(status.collection_count)
      assert is_list(status.errors)
      assert is_boolean(status.collecting)
    end

    test "subscription receives metric update notifications" do
      PlatformMetrics.subscribe()

      # Force a collection to trigger notification
      PlatformMetrics.collect_now()

      # Wait for notification
      assert_receive {:metrics_updated, metrics}, 3000

      assert is_map(metrics)
      assert Map.has_key?(metrics, :agents)
      assert Map.has_key?(metrics, :commands)
    end

    test "periodic collection works correctly" do
      # Start with short interval for testing
      {:ok, _pid} = PlatformMetrics.start_link(collection_interval_ms: 500)

      initial_status = PlatformMetrics.get_status()
      initial_count = initial_status.collection_count

      # Wait for multiple collection cycles
      Process.sleep(1500)

      final_status = PlatformMetrics.get_status()
      assert final_status.collection_count >= initial_count + 2
    end

    test "metric formatting handles different value types correctly" do
      # Test large number formatting (millions)
      formatted = PlatformMetrics.get_metric_string(:platform, :loc, :default)
      # Should format large numbers appropriately

      # Test raw formatting
      raw = PlatformMetrics.get_metric_string(:platform, :loc, :raw)
      assert is_binary(raw)

      # Test percentage formatting (if applicable to quality metrics)
      quality_metric = PlatformMetrics.get_metric_string(:quality, :overall_score, :percentage)
      assert is_binary(quality_metric)
    end
  end

  describe "metric collection error handling" do
    test "handles collection failures gracefully" do
      # This would test error handling in metric collection
      # For now, we just ensure the system doesn't crash
      {:ok, pid} = PlatformMetrics.start_link(collection_interval_ms: 100)

      # Let it run for a bit to ensure stability
      Process.sleep(1000)

      assert Process.alive?(pid)

      status = PlatformMetrics.get_status()
      # Should have attempted multiple collections
      assert status.collection_count > 0
    end

    test "returns appropriate errors when metrics not ready" do
      # Start without waiting for collection
      {:ok, _pid} = PlatformMetrics.start_link(collection_interval_ms: 10_000)

      # Immediately try to get metrics
      case PlatformMetrics.get_metrics() do
        {:ok, _metrics} ->
          # Metrics were available immediately (fine)
          :ok

        {:error, :metrics_not_ready} ->
          # Expected error when metrics not collected yet
          :ok

        other ->
          flunk("Unexpected response: #{inspect(other)}")
      end
    end
  end
end
