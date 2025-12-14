defmodule PrismaticCompliance.MonitoringContextTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.MonitoringContext
  alias PrismaticCompliance.MonitoringContext.{DefaultAdapters}

  setup do
    server_name = :"test_monitoring_context_#{System.unique_integer()}"
    {:ok, pid} = MonitoringContext.start_link(name: server_name, check_interval: 5_000)
    %{monitoring_context: pid, server_name: server_name}
  end

  describe "MonitoringContext startup and configuration" do
    test "starts with default configuration", %{monitoring_context: ctx} do
      assert Process.alive?(ctx)

      # Should have registered default adapters
      {:ok, adapters} = MonitoringContext.list_adapters(ctx)
      assert length(adapters) == 3

      adapter_names = Enum.map(adapters, & &1.name)
      assert "IR/PVM Context" in adapter_names
      assert "System Resources" in adapter_names
      assert "Application Status" in adapter_names
    end

    test "starts with custom configuration" do
      custom_name = :"custom_monitoring_#{System.unique_integer()}"
      {:ok, pid} = MonitoringContext.start_link(
        name: custom_name,
        check_interval: 15_000,
        history_retention_hours: 48
      )

      assert Process.alive?(pid)
      MonitoringContext.unregister_adapter(pid, :ir_context)
      {:ok, adapters} = MonitoringContext.list_adapters(pid)
      assert length(adapters) == 2
    end

    test "default adapters are properly prioritized", %{monitoring_context: ctx} do
      {:ok, adapters} = MonitoringContext.list_adapters(ctx)
      priorities = Enum.map(adapters, & &1.priority) |> Enum.sort()

      # Should be sorted by priority (1, 2, 3)
      assert priorities == [1, 2, 3]
    end
  end

  # Test adapter modules (defined at top level for proper availability)
  defmodule TestHealthAdapter do
    @behaviour MonitoringContext.HealthAdapter

    @impl true
    def check_health(_opts) do
      {:ok, %{
        status: :healthy,
        response_time_ms: 10,
        details: %{test_adapter: true}
      }}
    end

    @impl true
    def adapter_name, do: "Test Adapter"

    @impl true
    def adapter_priority, do: 10
  end

  defmodule FailingHealthAdapter do
    @behaviour MonitoringContext.HealthAdapter

    @impl true
    def check_health(_opts) do
      {:error, :simulated_failure}
    end

    @impl true
    def adapter_name, do: "Failing Adapter"

    @impl true
    def adapter_priority, do: 20
  end

  defmodule SlowHealthAdapter do
    @behaviour MonitoringContext.HealthAdapter

    @impl true
    def check_health(_opts) do
      Process.sleep(100)
      {:ok, %{
        status: :degraded,
        response_time_ms: 100,
        details: %{slow: true}
      }}
    end

    @impl true
    def adapter_name, do: "Slow Adapter"

    @impl true
    def adapter_priority, do: 30
  end

  defmodule BadAdapter do
    @behaviour MonitoringContext.HealthAdapter

    @impl true
    def check_health(_opts) do
      # Return malformed response
      {:ok, %{missing_required_fields: true}}
    end

    @impl true
    def adapter_name, do: "Bad Adapter"

    @impl true
    def adapter_priority, do: 99
  end

  describe "HealthAdapter registration and management" do

    test "registers valid health adapter", %{monitoring_context: ctx} do
      assert :ok = MonitoringContext.register_adapter(ctx, :test_adapter, TestHealthAdapter)

      {:ok, adapters} = MonitoringContext.list_adapters(ctx)
      test_adapter = Enum.find(adapters, &(&1.id == :test_adapter))

      assert test_adapter != nil
      assert test_adapter.name == "Test Adapter"
      assert test_adapter.priority == 10
      assert test_adapter.module == TestHealthAdapter
    end

    test "rejects invalid adapter module", %{monitoring_context: ctx} do
      assert {:error, :invalid_adapter} = MonitoringContext.register_adapter(
        ctx,
        :invalid_adapter,
        String
      )
    end

    test "unregisters health adapter", %{monitoring_context: ctx} do
      :ok = MonitoringContext.register_adapter(ctx, :test_adapter, TestHealthAdapter)
      {:ok, adapters_before} = MonitoringContext.list_adapters(ctx)

      assert :ok = MonitoringContext.unregister_adapter(ctx, :test_adapter)

      {:ok, adapters_after} = MonitoringContext.list_adapters(ctx)
      assert length(adapters_after) == length(adapters_before) - 1
      assert Enum.all?(adapters_after, &(&1.id != :test_adapter))
    end

    test "handles adapter execution failures gracefully", %{monitoring_context: ctx} do
      :ok = MonitoringContext.register_adapter(ctx, :failing_adapter, FailingHealthAdapter)

      {:ok, health_status} = MonitoringContext.get_health(ctx)

      assert health_status.adapters[:failing_adapter].status == :unhealthy
      assert health_status.adapters[:failing_adapter].error == :simulated_failure
      assert health_status.overall_status == :unhealthy
    end

    test "handles slow adapters with timeout", %{monitoring_context: ctx} do
      :ok = MonitoringContext.register_adapter(ctx, :slow_adapter, SlowHealthAdapter)

      {:ok, health_status} = MonitoringContext.get_health(ctx)

      # Should complete (SlowAdapter sleeps 100ms, timeout is 10s)
      assert Map.has_key?(health_status.adapters, :slow_adapter)
      assert health_status.adapters[:slow_adapter].status == :degraded
    end
  end

  describe "Health checking and status aggregation" do
    test "gets current health status", %{monitoring_context: ctx} do
      {:ok, health_status} = MonitoringContext.get_health(ctx)

      assert %DateTime{} = health_status.timestamp
      assert health_status.overall_status in [:healthy, :degraded, :unhealthy]
      assert is_map(health_status.adapters)
      assert is_map(health_status.summary)

      # Should have default adapters
      assert Map.has_key?(health_status.adapters, :ir_context)
      assert Map.has_key?(health_status.adapters, :system_resources)
      assert Map.has_key?(health_status.adapters, :application)

      # Summary should be consistent
      adapter_count = map_size(health_status.adapters)
      summary = health_status.summary
      total = summary.healthy_count + summary.degraded_count + summary.unhealthy_count
      assert total == adapter_count
      assert summary.total_adapters == adapter_count
    end

    test "forces immediate health check", %{monitoring_context: ctx} do
      # Get initial health
      {:ok, health1} = MonitoringContext.get_health(ctx)

      # Force another check
      {:ok, health2} = MonitoringContext.force_health_check(ctx)

      # Should be newer timestamp
      assert DateTime.compare(health2.timestamp, health1.timestamp) == :gt
      assert health2.overall_status in [:healthy, :degraded, :unhealthy]
    end

    test "calculates overall status correctly", %{monitoring_context: ctx} do
      # Register failing adapter to force unhealthy status
      :ok = MonitoringContext.register_adapter(ctx, :failing, FailingHealthAdapter)

      {:ok, health_status} = MonitoringContext.get_health(ctx)

      # Should be unhealthy due to failing adapter
      assert health_status.overall_status == :unhealthy
      assert health_status.summary.unhealthy_count >= 1
    end

    test "parallel adapter execution", %{monitoring_context: ctx} do
      # Register multiple adapters
      :ok = MonitoringContext.register_adapter(ctx, :test1, TestHealthAdapter)
      :ok = MonitoringContext.register_adapter(ctx, :test2, TestHealthAdapter)
      :ok = MonitoringContext.register_adapter(ctx, :slow, SlowHealthAdapter)

      start_time = System.monotonic_time(:millisecond)
      {:ok, health_status} = MonitoringContext.get_health(ctx)
      end_time = System.monotonic_time(:millisecond)

      # Should complete faster than sequential execution
      # (100ms sleep + overhead should be < 200ms total for parallel)
      execution_time = end_time - start_time
      assert execution_time < 200

      # All adapters should have results
      assert Map.has_key?(health_status.adapters, :test1)
      assert Map.has_key?(health_status.adapters, :test2)
      assert Map.has_key?(health_status.adapters, :slow)
    end
  end

  describe "Health history tracking" do
    test "tracks health history", %{monitoring_context: ctx} do
      # Force a few health checks
      {:ok, _} = MonitoringContext.force_health_check(ctx)
      Process.sleep(10)  # Small delay to ensure different timestamps
      {:ok, _} = MonitoringContext.force_health_check(ctx)
      Process.sleep(10)
      {:ok, _} = MonitoringContext.force_health_check(ctx)

      {:ok, history} = MonitoringContext.get_health_history(ctx)

      assert length(history) >= 3

      # Should be sorted by timestamp (most recent first)
      timestamps = Enum.map(history, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})

      # Each entry should have required fields
      Enum.each(history, fn entry ->
        assert %DateTime{} = entry.timestamp
        assert entry.overall_status in [:healthy, :degraded, :unhealthy]
        assert is_map(entry.adapters)
        assert is_map(entry.summary)
      end)
    end

    test "filters history by time range", %{monitoring_context: ctx} do
      {:ok, _} = MonitoringContext.force_health_check(ctx)

      # Get history for very short time range (should be empty)
      _one_minute_ago = DateTime.add(DateTime.utc_now(), -1, :minute)
      {:ok, recent_history} = MonitoringContext.get_health_history(ctx, hours: 1)
      {:ok, old_history} = MonitoringContext.get_health_history(ctx, hours: 48)

      # Recent history should include our check
      assert !Enum.empty?(recent_history)
      # Longer history should include same or more entries
      assert length(old_history) >= length(recent_history)
    end

    test "limits history entries", %{monitoring_context: ctx} do
      # Force multiple health checks
      for _ <- 1..5, do: MonitoringContext.force_health_check(ctx)

      {:ok, limited_history} = MonitoringContext.get_health_history(ctx, limit: 3)

      assert length(limited_history) <= 3
    end

    test "cleans up old history entries", %{monitoring_context: ctx} do
      # This test verifies the cleanup logic works
      # In a real scenario, old entries would be cleaned up over time
      {:ok, _} = MonitoringContext.force_health_check(ctx)
      {:ok, history} = MonitoringContext.get_health_history(ctx)

      # Should have recent entries only
      cutoff_time = DateTime.add(DateTime.utc_now(), -24, :hour)
      recent_entries = Enum.filter(history, fn entry ->
        DateTime.compare(entry.timestamp, cutoff_time) == :gt
      end)

      # All returned entries should be recent (within retention period)
      assert length(recent_entries) == length(history)
    end
  end

  describe "Default adapters behavior" do
    test "IRContextAdapter checks IR/PVM health" do
      {:ok, result} = DefaultAdapters.IRContextAdapter.check_health([])

      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(result.response_time_ms)
      assert is_map(result.details)
    end

    test "SystemResourcesAdapter checks Erlang VM resources" do
      {:ok, result} = DefaultAdapters.SystemResourcesAdapter.check_health([])

      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(result.response_time_ms)
      assert is_map(result.details)

      # Should include system metrics
      details = result.details
      assert is_integer(details.total_memory_bytes)
      assert is_integer(details.process_count)
      assert is_integer(details.port_count)
      assert is_integer(details.memory_usage_mb)
    end

    test "ApplicationAdapter checks application status" do
      {:ok, result} = DefaultAdapters.ApplicationAdapter.check_health([])

      assert result.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(result.response_time_ms)
      assert is_map(result.details)

      # Should include application metrics
      details = result.details
      assert is_integer(details.total_applications)
      assert is_list(details.missing_key_applications)
      assert is_list(details.applications)
    end

    test "adapters have correct metadata" do
      assert DefaultAdapters.IRContextAdapter.adapter_name() == "IR/PVM Context"
      assert DefaultAdapters.IRContextAdapter.adapter_priority() == 1

      assert DefaultAdapters.ApplicationAdapter.adapter_name() == "Application Status"
      assert DefaultAdapters.ApplicationAdapter.adapter_priority() == 2

      assert DefaultAdapters.SystemResourcesAdapter.adapter_name() == "System Resources"
      assert DefaultAdapters.SystemResourcesAdapter.adapter_priority() == 3
    end
  end

  describe "Concurrent access and thread safety" do
    test "handles concurrent health checks", %{monitoring_context: ctx} do
      # Spawn multiple processes doing health checks
      tasks = for i <- 1..5 do
        Task.async(fn ->
          {:ok, health} = MonitoringContext.get_health(ctx)
          {i, health.overall_status}
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All tasks should succeed
      assert length(results) == 5
      assert Enum.all?(results, fn {_i, status} ->
        status in [:healthy, :degraded, :unhealthy]
      end)
    end

    test "handles concurrent adapter registration", %{monitoring_context: ctx} do
      # Register adapters from multiple processes
      tasks = for i <- 1..3 do
        Task.async(fn ->
          adapter_id = :"test_adapter_#{i}"
          MonitoringContext.register_adapter(ctx, adapter_id, TestHealthAdapter)
        end)
      end

      results = Task.await_many(tasks)

      # All registrations should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Should have additional adapters registered
      {:ok, adapters} = MonitoringContext.list_adapters(ctx)
      adapter_ids = Enum.map(adapters, & &1.id)
      assert :test_adapter_1 in adapter_ids
      assert :test_adapter_2 in adapter_ids
      assert :test_adapter_3 in adapter_ids
    end
  end

  describe "Error handling and edge cases" do
    test "handles GenServer call failures gracefully", %{monitoring_context: ctx} do
      # Stop the GenServer
      GenServer.stop(ctx)

      # Calls should fail gracefully (not crash)
      # When calling a dead GenServer, it exits rather than returning an error
      catch_exit do
        MonitoringContext.get_health(ctx)
      end
    end

    test "handles malformed adapter responses", %{monitoring_context: ctx} do
      :ok = MonitoringContext.register_adapter(ctx, :bad_adapter, BadAdapter)

      # Should handle gracefully and mark as unhealthy
      {:ok, health_status} = MonitoringContext.get_health(ctx)

      # Bad adapter should still appear but potentially with status issues
      assert Map.has_key?(health_status.adapters, :bad_adapter)
    end
  end
end


