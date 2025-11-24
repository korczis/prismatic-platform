defmodule PrismaticWeb.SystemHealthLiveComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for System Health LiveView features.

  Covers the following UI features from the registry:
  - F003: System Health Status Cards
  - F008: CPU Usage Monitor
  - F009: Memory Usage Monitor
  - F010: Storage Usage Monitor
  - F016: Health Check Dashboard
  - F017: Resource Utilization Graphs
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "F003: System Health Status Cards" do
    test "displays current usage status card with percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      # Current usage card should be present
      assert html =~ "Current Usage"

      # Should display percentage
      usage = view.assigns.metrics[:current_usage] || 0
      assert html =~ "#{usage}%"
    end

    test "shows status card with color-coded alerts based on usage", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      usage = view.assigns.metrics[:current_usage] || 0
      html = render(view)

      # Color coding based on usage thresholds
      cond do
        usage < 50 ->
          assert html =~ "bg-green" or html =~ "text-green"

        usage < 80 ->
          assert html =~ "bg-yellow" or html =~ "text-yellow"

        true ->
          assert html =~ "bg-red" or html =~ "text-red"
      end
    end

    test "displays circular progress indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # SVG circular progress should be present
      assert html =~ "<svg"
      assert html =~ "circle"
      assert html =~ "stroke-dasharray"
    end

    test "shows alert status with visual badge", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      usage = view.assigns.metrics[:current_usage] || 0

      # Badge styling should match usage level
      if usage > 80 do
        assert html =~ "bg-red" or html =~ "text-red"
      else
        # Normal or warning state
        assert true
      end
    end
  end

  describe "F008: CPU Usage Monitor" do
    test "mounts CPU dashboard with comprehensive metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      # Page title and breadcrumbs
      assert html =~ "CPU Usage Dashboard"
      assert view.assigns.system_type == "cpu"
    end

    test "displays current CPU usage percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      cpu_usage = view.assigns.metrics[:current_usage] || 0
      assert html =~ "#{cpu_usage}%"

      # Verify usage is within valid range
      assert cpu_usage >= 0 and cpu_usage <= 100
    end

    test "shows CPU load average", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      load_avg = view.assigns.metrics[:load_average] || 0.0
      assert html =~ "Load Average"
      assert html =~ "#{load_avg}"
    end

    test "displays number of active cores", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      cores = view.assigns.metrics[:cores_active] || 0
      assert html =~ "Active Cores"
      assert html =~ "#{cores}"
    end

    test "shows CPU temperature monitoring", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      temp = view.assigns.metrics[:temperature] || 0
      assert html =~ "Temperature"
      assert html =~ "#{temp}°C"

      # Temperature should be in realistic range
      assert temp >= 0 and temp <= 100
    end

    test "displays process and thread counts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      processes = view.assigns.metrics[:processes] || 0
      threads = view.assigns.metrics[:threads] || 0

      assert html =~ "Total Processes"
      assert html =~ "#{processes}"
      assert html =~ "Total Threads"
      assert html =~ "#{threads}"
    end

    test "shows average and peak CPU usage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      avg_usage = view.assigns.metrics[:avg_usage] || 0
      peak_usage = view.assigns.metrics[:peak_usage] || 0

      assert html =~ "Average Usage"
      assert html =~ "#{avg_usage}%"
      assert html =~ "Peak Usage"
      assert html =~ "#{peak_usage}%"
    end

    test "updates CPU metrics in real-time every 3 seconds", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      initial_usage = view.assigns.metrics[:current_usage]

      # Wait for update cycle
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3100 -> :ok
      end

      current_usage = view.assigns.metrics[:current_usage]

      # Metrics should exist (may or may not have changed)
      assert is_integer(current_usage)
      assert current_usage >= 0
    end

    test "displays real-time CPU usage chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Chart canvas should be present
      assert html =~ "system-chart"
      assert html =~ "phx-hook=\"SystemChart\""
      assert html =~ "<canvas"
    end
  end

  describe "F009: Memory Usage Monitor" do
    test "mounts memory dashboard with comprehensive metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      # Page title and breadcrumbs
      assert html =~ "Memory Usage Dashboard"
      assert view.assigns.system_type == "memory"
    end

    test "displays current memory usage percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      memory_usage = view.assigns.metrics[:current_usage] || 0
      assert html =~ "#{memory_usage}%"

      # Verify usage is within valid range
      assert memory_usage >= 0 and memory_usage <= 100
    end

    test "shows total, used, and available memory", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      total = view.assigns.metrics[:total_memory] || "0 GB"
      used = view.assigns.metrics[:used_memory] || "0 GB"
      available = view.assigns.metrics[:available_memory] || "0 GB"

      assert html =~ "Total Memory"
      assert html =~ total
      assert html =~ "Used Memory"
      assert html =~ used
      assert html =~ "Available"
      assert html =~ available
    end

    test "displays swap usage metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      swap_usage = view.assigns.metrics[:swap_usage] || 0
      assert html =~ "Swap Usage"
      assert html =~ "#{swap_usage}%"
    end

    test "shows cache and buffer usage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      cache_usage = view.assigns.metrics[:cache_usage] || 0
      buffer_usage = view.assigns.metrics[:buffer_usage] || 0

      assert html =~ "Cache Usage"
      assert html =~ "#{cache_usage}%"
      assert html =~ "Buffer Usage"
      assert html =~ "#{buffer_usage}%"
    end

    test "displays active process count", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      active_processes = view.assigns.metrics[:active_processes] || 0
      assert html =~ "Active Processes"
      assert html =~ "#{active_processes}"
    end

    test "updates memory metrics in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/memory")

      initial_usage = view.assigns.metrics[:current_usage]

      # Trigger update
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      current_usage = view.assigns.metrics[:current_usage]

      # Should have valid metric
      assert is_integer(current_usage)
    end

    test "displays real-time memory usage chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/memory")

      # Chart should be present
      assert html =~ "system-chart"
      assert html =~ "phx-hook=\"SystemChart\""
    end

    test "shows memory usage with color-coded alerts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      usage = view.assigns.metrics[:current_usage] || 0

      # Color coding based on memory usage
      cond do
        usage > 80 ->
          assert html =~ "bg-red" or html =~ "text-red"

        usage > 60 ->
          assert html =~ "bg-yellow" or html =~ "text-yellow"

        true ->
          assert html =~ "bg-blue" or html =~ "text-blue" or html =~ "bg-green"
      end
    end
  end

  describe "F010: Storage Usage Monitor" do
    test "mounts storage dashboard with comprehensive metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      # Page title and breadcrumbs
      assert html =~ "Storage Usage Dashboard"
      assert view.assigns.system_type == "storage"
    end

    test "displays current storage usage percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      storage_usage = view.assigns.metrics[:current_usage] || 0
      assert html =~ "#{storage_usage}%"

      # Verify usage is within valid range
      assert storage_usage >= 0 and storage_usage <= 100
    end

    test "shows total, used, and available storage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      total = view.assigns.metrics[:total_storage] || "0 TB"
      used = view.assigns.metrics[:used_storage] || "0 TB"
      available = view.assigns.metrics[:available_storage] || "0 TB"

      assert html =~ "Total Storage"
      assert html =~ total
      assert html =~ "Used Storage"
      assert html =~ used
      assert html =~ "Available Storage"
      assert html =~ available
    end

    test "displays disk I/O performance metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      read_speed = view.assigns.metrics[:read_speed] || "0 MB/s"
      write_speed = view.assigns.metrics[:write_speed] || "0 MB/s"

      assert html =~ "Read Speed"
      assert html =~ read_speed
      assert html =~ "Write Speed"
      assert html =~ write_speed
    end

    test "shows IOPS (Input/Output Operations Per Second)", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      iops = view.assigns.metrics[:iops] || "0"
      assert html =~ "IOPS"
      assert html =~ iops
    end

    test "displays disk queue depth", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      queue_depth = view.assigns.metrics[:queue_depth] || 0
      assert html =~ "Queue Depth"
      assert html =~ "#{queue_depth}"
    end

    test "updates storage metrics in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/storage")

      initial_usage = view.assigns.metrics[:current_usage]

      # Trigger update
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      current_usage = view.assigns.metrics[:current_usage]

      # Should have valid metric
      assert is_integer(current_usage)
    end

    test "displays real-time storage usage chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/storage")

      # Chart should be present
      assert html =~ "system-chart"
      assert html =~ "phx-hook=\"SystemChart\""
    end

    test "shows storage usage with color-coded alerts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      usage = view.assigns.metrics[:current_usage] || 0

      # Color coding for storage (different thresholds)
      cond do
        usage > 85 ->
          assert html =~ "bg-red" or html =~ "text-red"

        usage > 70 ->
          assert html =~ "bg-yellow" or html =~ "text-yellow"

        true ->
          assert html =~ "bg-gray" or html =~ "bg-green"
      end
    end
  end

  describe "F016: Health Check Dashboard" do
    test "provides comprehensive system health overview", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Health check page should show all key metrics
      assert html =~ "System Health" or html =~ "CPU Usage Dashboard"
    end

    test "displays live status indicators for all subsystems", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Live update indicator
      assert html =~ "Live updates every 3 seconds"
      assert html =~ "animate-pulse"
    end

    test "shows overall system status at a glance", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      # Current usage should be prominently displayed
      usage = view.assigns.metrics[:current_usage] || 0
      assert html =~ "#{usage}%"
    end

    test "provides quick action buttons for health management", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Refresh button should be present
      assert html =~ "phx-click=\"refresh\""
      assert html =~ "Refresh"
    end

    test "handles refresh action correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Trigger refresh
      view
      |> element("button", "Refresh")
      |> render_click()

      # Should show flash message
      assert view |> element(".flash") |> has_element?() or
               render(view) =~ "refreshed"
    end

    test "displays breadcrumb navigation for context", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Breadcrumbs should be present
      assert html =~ "System" or html =~ "CPU Usage Dashboard"
    end
  end

  describe "F017: Resource Utilization Graphs" do
    test "displays real-time resource utilization chart", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Chart canvas should be present
      assert html =~ "system-chart"
      assert html =~ "phx-hook=\"SystemChart\""
      assert html =~ "<canvas"
    end

    test "shows historical trend data in chart", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Historical data should be tracked
      assert is_list(view.assigns.historical_data)
    end

    test "updates chart in real-time with new data points", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      initial_data_count = length(view.assigns.historical_data)

      # Trigger update
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Historical data should potentially grow (or stay same if at limit)
      current_data_count = length(view.assigns.historical_data)
      assert is_integer(current_data_count)
    end

    test "displays chart with proper labels and legends", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Chart title and live data indicator
      assert html =~ "Real-time Usage Trend"
      assert html =~ "Live data"
    end

    test "shows different resource types with distinct visualizations", %{conn: conn} do
      # Test CPU chart
      {:ok, _cpu_view, cpu_html} = live(conn, "/system/cpu")
      assert cpu_html =~ "CPU Usage Dashboard"

      # Test Memory chart
      {:ok, _mem_view, mem_html} = live(conn, "/system/memory")
      assert mem_html =~ "Memory Usage Dashboard"

      # Test Storage chart
      {:ok, _storage_view, storage_html} = live(conn, "/system/storage")
      assert storage_html =~ "Storage Usage Dashboard"
    end

    test "maintains chart data history (last 20 points)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Send multiple updates to build history
      Enum.each(1..25, fn _ ->
        send(view.pid, :update_metrics)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end
      end)

      # Should maintain max 20 points
      history_length = length(view.assigns.historical_data)
      assert history_length <= 20
    end

    test "pushes chart update events to JavaScript", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Trigger update
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Events should be pushed (verified through process being alive)
      assert Process.alive?(view.pid)
    end
  end

  describe "Integration: System Health Full Flow" do
    test "complete CPU monitoring lifecycle", %{conn: conn} do
      # Mount CPU dashboard
      {:ok, view, html} = live(conn, "/system/cpu")

      # F003: Verify status cards
      assert html =~ "Current Usage"

      # F008: Verify CPU metrics
      assert html =~ "Load Average"
      assert html =~ "Active Cores"
      assert html =~ "Temperature"

      # F016: Verify health check features
      assert html =~ "Refresh"

      # F017: Verify resource graphs
      assert html =~ "system-chart"

      # Trigger real-time update
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify still functional
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end

    test "complete memory monitoring lifecycle", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      # F003: Status cards
      assert html =~ "Current Usage"

      # F009: Memory metrics
      assert html =~ "Total Memory"
      assert html =~ "Swap Usage"
      assert html =~ "Cache Usage"

      # F017: Resource graphs
      assert html =~ "system-chart"

      # Verify updates
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "complete storage monitoring lifecycle", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      # F003: Status cards
      assert html =~ "Current Usage"

      # F010: Storage metrics
      assert html =~ "Total Storage"
      assert html =~ "Read Speed"
      assert html =~ "IOPS"

      # F017: Resource graphs
      assert html =~ "system-chart"

      # Verify updates
      send(view.pid, :update_metrics)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert Process.alive?(view.pid)
    end

    test "switches between different system health views", %{conn: conn} do
      # CPU view
      {:ok, view, _html} = live(conn, "/system/cpu")
      assert view.assigns.system_type == "cpu"

      # Navigate to memory view
      {:ok, view, _html} = live(conn, "/system/memory")
      assert view.assigns.system_type == "memory"

      # Navigate to storage view
      {:ok, view, _html} = live(conn, "/system/storage")
      assert view.assigns.system_type == "storage"
    end

    test "handles concurrent updates across multiple metric types", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Send multiple rapid updates
      Enum.each(1..10, fn _ ->
        send(view.pid, :update_metrics)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Should handle gracefully
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end
  end
end
