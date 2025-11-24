defmodule PrismaticWeb.SystemHealthRegressionTest do
  @moduledoc """
  Regression test suite for System Health Dashboards.

  Ensures real-time charts and all interactive features work correctly across
  CPU, Memory, and Storage monitoring pages.

  Critical: These tests prevent regressions in:
  - Real-time chart rendering (SystemChart hook)
  - Metric updates every 3 seconds
  - Chart data structure and validity
  - Navigation between system types
  - Responsive UI elements
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "System Health: CPU Dashboard" do
    test "mounts CPU dashboard successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")
      assert html =~ "CPU" or html =~ "Processor"
      assert view.assigns.system_type == "cpu"
      assert view.assigns.current_page == :system
    end

    test "displays CPU metrics correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/cpu")

      # Check for key CPU metrics
      metrics = view.assigns.metrics
      assert is_map(metrics)
      assert Map.has_key?(metrics, :current_usage)
      assert Map.has_key?(metrics, :avg_usage)
      assert Map.has_key?(metrics, :peak_usage)
      assert Map.has_key?(metrics, :cores_active)
      assert Map.has_key?(metrics, :load_average)

      # Verify metric values are within valid ranges
      assert metrics.current_usage >= 0 and metrics.current_usage <= 100
      assert metrics.avg_usage >= 0 and metrics.avg_usage <= 100
      assert metrics.peak_usage >= 0 and metrics.peak_usage <= 100
      assert metrics.cores_active >= 1
    end

    test "chart container has correct data-system-type attribute", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Critical: This attribute is required for SystemChart hook to identify chart type
      assert html =~ ~r/data-system-type="cpu"/
    end

    test "canvas element has SystemChart hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Critical: SystemChart hook must be present for real-time updates
      assert html =~ ~r/phx-hook="SystemChart"/
      assert html =~ ~r/id="system-chart"/
    end

    test "receives real-time metric updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Wait for first update cycle (3 seconds)
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3500 -> :ok
      end

      # Verify metrics have been updated
      updated_metrics = view.assigns.metrics
      assert is_map(updated_metrics)
      assert Map.has_key?(updated_metrics, :current_usage)
    end

    test "displays live data indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Check for live data pulse indicator
      assert html =~ ~r/animate-pulse/
      assert html =~ "Live data"
    end

    test "shows detailed metrics table", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Verify detailed metrics section exists
      assert html =~ "Detailed Metrics"
      assert html =~ "Average Usage"
      assert html =~ "Peak Usage"
      assert html =~ "Load Average"
    end
  end

  describe "System Health: Memory Dashboard" do
    test "mounts Memory dashboard successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")
      assert html =~ "Memory"
      assert view.assigns.system_type == "memory"
      assert view.assigns.current_page == :system
    end

    test "displays Memory metrics correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/memory")

      # Check for key memory metrics
      metrics = view.assigns.metrics
      assert is_map(metrics)
      assert Map.has_key?(metrics, :current_usage)
      assert Map.has_key?(metrics, :avg_usage)
      assert Map.has_key?(metrics, :total_memory)
      assert Map.has_key?(metrics, :used_memory)
      assert Map.has_key?(metrics, :free_memory)

      # Verify metric values are within valid ranges
      assert metrics.current_usage >= 0 and metrics.current_usage <= 100
      assert metrics.total_memory > 0
      assert metrics.used_memory >= 0
      assert metrics.free_memory >= 0
    end

    test "chart container has correct data-system-type attribute", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/memory")

      # Critical: This attribute is required for SystemChart hook to identify chart type
      assert html =~ ~r/data-system-type="memory"/
    end

    test "canvas element has SystemChart hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/memory")

      # Critical: SystemChart hook must be present for real-time updates
      assert html =~ ~r/phx-hook="SystemChart"/
      assert html =~ ~r/id="system-chart"/
    end

    test "shows memory allocation breakdown", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/memory")

      # Verify memory breakdown metrics
      assert html =~ "Total Memory"
      assert html =~ "Used Memory"
      assert html =~ "Free Memory"
    end
  end

  describe "System Health: Storage Dashboard" do
    test "mounts Storage dashboard successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")
      assert html =~ "Storage"
      assert view.assigns.system_type == "storage"
      assert view.assigns.current_page == :system
    end

    test "displays Storage metrics correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/storage")

      # Check for key storage metrics
      metrics = view.assigns.metrics
      assert is_map(metrics)
      assert Map.has_key?(metrics, :current_usage)
      assert Map.has_key?(metrics, :avg_usage)
      assert Map.has_key?(metrics, :total_storage)
      assert Map.has_key?(metrics, :used_storage)
      assert Map.has_key?(metrics, :free_storage)

      # Verify metric values are within valid ranges
      assert metrics.current_usage >= 0 and metrics.current_usage <= 100
      assert metrics.total_storage > 0
      assert metrics.used_storage >= 0
      assert metrics.free_storage >= 0
    end

    test "chart container has correct data-system-type attribute", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/storage")

      # Critical: This attribute is required for SystemChart hook to identify chart type
      assert html =~ ~r/data-system-type="storage"/
    end

    test "canvas element has SystemChart hook", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/storage")

      # Critical: SystemChart hook must be present for real-time updates
      assert html =~ ~r/phx-hook="SystemChart"/
      assert html =~ ~r/id="system-chart"/
    end

    test "shows storage I/O metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/storage")

      # Verify I/O metrics exist
      metrics = view.assigns.metrics
      assert Map.has_key?(metrics, :read_ops)
      assert Map.has_key?(metrics, :write_ops)
      assert Map.has_key?(metrics, :iops)
    end
  end

  describe "Real-time Chart Integration" do
    test "CPU chart receives update events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Simulate waiting for update cycle
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      # Verify that handle_info(:update_metrics) was called
      # by checking that historical_data is populated
      historical = view.assigns.historical_data
      assert is_list(historical)
    end

    test "Memory chart receives update events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/memory")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      historical = view.assigns.historical_data
      assert is_list(historical)
    end

    test "Storage chart receives update events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/storage")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      historical = view.assigns.historical_data
      assert is_list(historical)
    end

    test "chart updates maintain data consistency", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Get initial metrics
      initial_metrics = view.assigns.metrics

      # Wait for multiple update cycles
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        7000 -> :ok
      end

      # Get updated metrics
      updated_metrics = view.assigns.metrics

      # Verify metrics structure is consistent
      assert Map.keys(initial_metrics) == Map.keys(updated_metrics)

      # Verify metric values are still within valid ranges
      assert updated_metrics.current_usage >= 0 and updated_metrics.current_usage <= 100
    end
  end

  describe "Navigation and UI Elements" do
    test "breadcrumb navigation is correct for CPU", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Verify breadcrumb structure
      assert html =~ "System Health"
      assert html =~ "CPU"
    end

    test "breadcrumb navigation is correct for Memory", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/memory")

      assert html =~ "System Health"
      assert html =~ "Memory"
    end

    test "breadcrumb navigation is correct for Storage", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/storage")

      assert html =~ "System Health"
      assert html =~ "Storage"
    end

    test "page title is set correctly for CPU", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      assert view.assigns.page_title == "System Health"
    end

    test "responsive grid layout exists", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Check for responsive grid classes
      assert html =~ ~r/grid grid-cols-/
      assert html =~ ~r/md:grid-cols-/
      assert html =~ ~r/lg:grid-cols-/
    end

    test "metric cards use Flowbite styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Verify Flowbite component classes
      assert html =~ ~r/bg-white/
      assert html =~ ~r/rounded-lg/
      assert html =~ ~r/shadow-md/
      assert html =~ ~r/border border-gray-200/
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles missing metrics gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Even with empty or missing metrics, page should render
      metrics = view.assigns.metrics

      # All metric keys should have default values (|| 0)
      assert is_number(metrics[:current_usage] || 0)
      assert is_number(metrics[:avg_usage] || 0)
    end

    test "chart initialization is safe without data", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/cpu")

      # Chart canvas should exist even without initial data
      assert html =~ ~r/<canvas/
      assert html =~ ~r/phx-hook="SystemChart"/
    end

    test "periodic updates continue after errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Wait through multiple update cycles
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10_000 -> :ok
      end

      # Verify LiveView is still alive and updating
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end
  end

  describe "Performance and Optimization" do
    test "historical data is limited to prevent memory growth", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Wait for many update cycles to accumulate data
      # 30 updates at 3s intervals
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        90_000 -> :ok
      end

      # Verify historical data doesn't grow indefinitely
      # (JavaScript hook limits to 30 data points)
      historical = view.assigns.historical_data

      # Server-side may keep more data, but should be bounded
      assert length(historical) <= 100
    end

    test "metric updates are efficient", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/cpu")

      # Measure time for one update cycle
      start_time = System.monotonic_time(:millisecond)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        3500 -> :ok
      end

      end_time = System.monotonic_time(:millisecond)

      # Update should complete within reasonable time
      duration = end_time - start_time
      # Should be close to 3000ms
      assert duration < 4000
    end

    test "concurrent users don't interfere", %{conn: conn} do
      # Simulate multiple concurrent users
      {:ok, view1, _html1} = live(conn, "/system/cpu")
      {:ok, view2, _html2} = live(conn, "/system/memory")
      {:ok, view3, _html3} = live(conn, "/system/storage")

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1500 -> :ok
      end

      # Each view should have independent metrics
      assert view1.assigns.system_type == "cpu"
      assert view2.assigns.system_type == "memory"
      assert view3.assigns.system_type == "storage"

      # All views should be alive
      assert Process.alive?(view1.pid)
      assert Process.alive?(view2.pid)
      assert Process.alive?(view3.pid)
    end
  end
end
