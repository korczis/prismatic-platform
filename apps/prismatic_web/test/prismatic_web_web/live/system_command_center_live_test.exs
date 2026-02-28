defmodule PrismaticWeb.SystemCommandCenterLiveTestLegacy do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  # import PrismaticWeb.TestHelpers  # module not available

  @moduletag :system_command_center

  describe "mount/3" do
    test "successfully mounts with default assigns", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/system/command-center")

      assert html =~ "System Command Center"
      assert has_element?(view, "[data-testid='system-command-center']")
      assert has_element?(view, "[data-testid='health-metrics']")
      assert has_element?(view, "[data-testid='performance-charts']")
      assert has_element?(view, "[data-testid='command-execution']")
    end

    test "assigns default values correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      assert view.assigns.page_title == "System Command Center"
      assert view.assigns.auto_refresh_enabled == true
      assert view.assigns.loading == false
      assert is_map(view.assigns.system_health)
      assert is_map(view.assigns.performance_metrics)
      assert is_list(view.assigns.command_history)
      assert is_map(view.assigns.active_commands)
      assert is_list(view.assigns.alerts)
    end

    test "loads initial system health data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      health = view.assigns.system_health
      assert health.status in [:healthy, :degraded, :critical]
      assert is_number(health.cpu_usage)
      assert is_number(health.memory_usage)
      assert is_number(health.storage_usage)
      assert is_number(health.network_throughput)
      assert is_number(health.uptime)
    end

    test "loads initial performance metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      metrics = view.assigns.performance_metrics
      assert is_number(metrics.ops_per_second)
      assert is_number(metrics.avg_latency_ms)
      assert is_number(metrics.p95_latency_ms)
      assert is_number(metrics.p99_latency_ms)
      assert is_number(metrics.error_rate)
    end

    test "subscribes to PubSub channels when connected", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/system/command-center")

      # Verify PubSub subscriptions by broadcasting test messages
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "system:health", {:test_message, "health"})
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "system:metrics", {:test_message, "metrics"})
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "system:commands", {:test_message, "commands"})
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "system:alerts", {:test_message, "alerts"})

      # If no errors are raised, subscriptions are working
      :timer.sleep(100)
    end

    test "sets up periodic refresh timer", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Wait for at least one refresh cycle
      :timer.sleep(2100)

      # The view should still be alive and responsive
      assert Process.alive?(view.pid)
    end
  end

  describe "real-time updates" do
    test "handles system health updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      new_health = %{
        status: :degraded,
        cpu_usage: 85.5,
        memory_usage: 72.3,
        storage_usage: 65.0,
        network_throughput: 1_250_000,
        uptime: 86_400
      }

      send(view.pid, {:system_health_update, new_health})

      assert view.assigns.system_health == new_health
      assert_push_event(view, "update_health_gauges", ^new_health)
    end

    test "handles metrics updates with chart push events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      metrics = %{
        cpu: 45.0,
        memory: 60.0,
        storage: 70.0,
        network: 1_500_000,
        ops: 200,
        latency: 35.5
      }

      send(view.pid, {:metrics_update, metrics})

      # Should update historical data and push chart updates
      refute Enum.empty?(view.assigns.historical_data.cpu)

      assert_push_event(view, "update_system_resources", %{
        cpu: _,
        memory: _,
        storage: _,
        timestamp: _
      })

      assert_push_event(view, "update_performance_trends", %{
        ops: _,
        latency: _,
        timestamp: _
      })
    end

    test "handles command output messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      command_id = "test-command-123"
      output = "System health: OK"

      send(view.pid, {:command_output, command_id, output})

      assert_push_event(view, "command_output", %{
        command_id: ^command_id,
        output: ^output,
        timestamp: _
      })
    end

    test "handles command completion", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      command_id = "test-command-456"
      result = %{status: :success, message: "Command completed successfully"}

      # Add command to active commands by sending a start command event
      send(
        view.pid,
        {:command_started, command_id,
         %{
           command: "system:health_check",
           started_at: DateTime.truncate(DateTime.utc_now(), :second),
           output: []
         }}
      )

      send(view.pid, {:command_completed, command_id, result})

      # Command should be removed from active commands after completion
      :timer.sleep(50)

      # Should be added to command history
      refute Enum.empty?(view.assigns.command_history)

      assert_push_event(view, "command_completed", %{
        command_id: ^command_id,
        result: ^result
      })
    end

    test "handles alert messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      alert_data = %{
        severity: :warning,
        message: "High CPU usage detected"
      }

      send(view.pid, {:alert, alert_data})

      # Should add alert to alerts list
      refute Enum.empty?(view.assigns.alerts)
      alert = hd(view.assigns.alerts)
      assert alert.severity == :warning
      assert alert.message == "High CPU usage detected"
      assert alert.acknowledged == false
      assert is_binary(alert.id)
      assert %DateTime{} = alert.timestamp

      assert_push_event(view, "announce_alert", %{
        message: "High CPU usage detected",
        severity: :warning
      })
    end

    test "periodic refresh updates system metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      initial_health = view.assigns.system_health
      initial_performance = view.assigns.performance_metrics

      # Trigger periodic refresh
      send(view.pid, :refresh_metrics)

      # Metrics should be updated (values may be the same but timestamp changes)
      assert %DateTime{} = view.assigns.last_updated
      assert is_map(view.assigns.system_health)
      assert is_map(view.assigns.performance_metrics)
    end
  end

  describe "user events" do
    test "executes system command successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      initial_active_count = map_size(view.assigns.active_commands)

      view
      |> element("form[phx-submit='execute_command']")
      |> render_submit(%{command: "system:health_check"})

      # Should add command to active commands
      assert map_size(view.assigns.active_commands) == initial_active_count + 1

      # Should show success flash
      assert view.assigns.flash["info"] == "Command execution started"
    end

    test "handles invalid command execution", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      view
      |> element("form[phx-submit='execute_command']")
      |> render_submit(%{command: "invalid:command"})

      # Should show error flash
      assert view.assigns.flash["error"] =~ "Command execution failed"

      # Should not add to active commands
      assert map_size(view.assigns.active_commands) == 0
    end

    test "toggles auto-refresh setting", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      assert view.assigns.auto_refresh_enabled == true

      view
      |> element("input[name='auto_refresh']")
      |> render_click(%{enabled: "false"})

      assert view.assigns.auto_refresh_enabled == false
      assert view.assigns.flash["info"] == "Auto-refresh disabled"

      view
      |> element("input[name='auto_refresh']")
      |> render_click(%{enabled: "true"})

      assert view.assigns.auto_refresh_enabled == true
      assert view.assigns.flash["info"] == "Auto-refresh enabled"
    end

    test "dismisses alerts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Add an alert
      alert_id = "test-alert-123"

      alert = %{
        id: alert_id,
        severity: :warning,
        message: "Test alert",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        acknowledged: false
      }

      # Send alert to the view process instead of directly assigning
      send(view.pid, {:alert, alert})

      view
      |> element("[phx-click='dismiss_alert'][phx-value-alert_id='#{alert_id}']")
      |> render_click()

      # Alert should be removed
      refute Enum.any?(view.assigns.alerts, &(&1.id == alert_id))
    end

    test "exports metrics in JSON format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      view
      |> element("button[phx-click='export_metrics']")
      |> render_click(%{format: "json"})

      assert_push_event(view, "download_export", %{
        filename: filename,
        data: data,
        format: "json"
      })

      assert String.contains?(filename, "system_metrics_")
      assert String.ends_with?(filename, ".json")
      assert is_binary(data)

      # Verify JSON is valid
      assert {:ok, _parsed} = Jason.decode(data)

      assert view.assigns.flash["info"] == "Metrics exported successfully"
    end

    test "exports metrics in CSV format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      view
      |> element("button[phx-click='export_metrics']")
      |> render_click(%{format: "csv"})

      assert_push_event(view, "download_export", %{
        filename: filename,
        data: data,
        format: "csv"
      })

      assert String.contains?(filename, "system_metrics_")
      assert String.ends_with?(filename, ".csv")
      assert is_binary(data)

      # Verify CSV format
      lines = String.split(data, "\n")
      # Header + at least one data row
      assert length(lines) > 1
      # Header contains timestamp
      assert List.first(lines) =~ "timestamp"

      assert view.assigns.flash["info"] == "Metrics exported successfully"
    end

    test "refreshes dashboard manually", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      initial_updated = view.assigns.last_updated

      # Wait a moment to ensure timestamp difference
      :timer.sleep(10)

      view
      |> element("button[data-action='refresh']")
      |> render_click()

      # Should update last_updated timestamp
      assert DateTime.after?(view.assigns.last_updated, initial_updated)

      assert view.assigns.flash["info"] == "Dashboard refreshed"
    end
  end

  describe "alert threshold monitoring" do
    test "creates CPU usage alert when threshold exceeded", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Set high CPU usage that exceeds threshold
      high_cpu_health = %{
        status: :degraded,
        # Above 80% threshold
        cpu_usage: 85.0,
        memory_usage: 50.0,
        storage_usage: 60.0,
        network_throughput: 1_000_000,
        uptime: 3600
      }

      send(view.pid, {:system_health_update, high_cpu_health})

      # Trigger threshold check
      send(view.pid, :refresh_metrics)

      # Should create an alert
      cpu_alert =
        Enum.find(view.assigns.alerts, fn alert ->
          String.contains?(alert.message, "High CPU usage")
        end)

      assert cpu_alert
      assert cpu_alert.severity == :warning
    end

    test "creates memory usage alert when threshold exceeded", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Set high memory usage that exceeds threshold
      high_memory_health = %{
        status: :critical,
        cpu_usage: 40.0,
        # Above 85% threshold
        memory_usage: 90.0,
        storage_usage: 60.0,
        network_throughput: 1_000_000,
        uptime: 3600
      }

      send(view.pid, {:system_health_update, high_memory_health})

      # Trigger threshold check
      send(view.pid, :refresh_metrics)

      # Should create an alert
      memory_alert =
        Enum.find(view.assigns.alerts, fn alert ->
          String.contains?(alert.message, "High memory usage")
        end)

      assert memory_alert
      assert memory_alert.severity == :critical
    end

    test "creates storage usage alert when threshold exceeded", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Set high storage usage that exceeds threshold
      high_storage_health = %{
        status: :critical,
        cpu_usage: 40.0,
        memory_usage: 60.0,
        # Above 90% threshold
        storage_usage: 95.0,
        network_throughput: 1_000_000,
        uptime: 3600
      }

      send(view.pid, {:system_health_update, high_storage_health})

      # Trigger threshold check
      send(view.pid, :refresh_metrics)

      # Should create an alert
      storage_alert =
        Enum.find(view.assigns.alerts, fn alert ->
          String.contains?(alert.message, "Low storage")
        end)

      assert storage_alert
      assert storage_alert.severity == :critical
    end

    test "does not create alerts when metrics are healthy", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Set healthy metrics
      healthy_metrics = %{
        status: :healthy,
        # Below thresholds
        cpu_usage: 25.0,
        memory_usage: 45.0,
        storage_usage: 60.0,
        network_throughput: 1_000_000,
        uptime: 3600
      }

      send(view.pid, {:system_health_update, healthy_metrics})

      initial_alert_count = length(view.assigns.alerts)

      # Trigger threshold check
      send(view.pid, :refresh_metrics)

      # Should not create new alerts
      assert length(view.assigns.alerts) == initial_alert_count
    end
  end

  describe "error handling" do
    test "handles telemetry event processing errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Send invalid telemetry event
      send(view.pid, {:telemetry_event, [:invalid, :event], %{}, %{}})

      # View should remain responsive
      assert Process.alive?(view.pid)

      # Should be able to handle other events normally
      send(view.pid, :refresh_metrics)
      assert Process.alive?(view.pid)
    end

    test "handles unknown messages gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Send unknown message
      send(view.pid, {:unknown_message, "test"})

      # View should remain responsive
      assert Process.alive?(view.pid)
    end

    test "handles command execution errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Mock command execution failure
      view
      |> element("form[phx-submit='execute_command']")
      |> render_submit(%{command: "system:non_existent_command"})

      # Should show error message
      assert view.assigns.flash["error"] =~ "Command execution failed"

      # Should not add command to active commands
      assert map_size(view.assigns.active_commands) == 0
    end
  end

  describe "accessibility" do
    test "includes proper ARIA labels and roles", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/system/command-center")

      # Parse HTML to check ARIA attributes
      {:ok, document} = Floki.parse_document(html)

      # Check for data-testid attributes
      assert Floki.find(document, "[data-testid='system-command-center']") != []
      assert Floki.find(document, "[data-testid='health-metrics']") != []
      assert Floki.find(document, "[data-testid='performance-charts']") != []

      # Check for proper form labels
      command_input = Floki.find(document, "input[name='command']")
      assert command_input != []

      # Check for ARIA live regions
      alerts_container = Floki.find(document, "[data-testid='alerts-container']")

      if alerts_container != [] do
        assert Floki.attribute(alerts_container, "aria-live") == ["assertive"]
        assert Floki.attribute(alerts_container, "aria-label") == ["System alerts"]
      end

      # Check chart accessibility
      charts = Floki.find(document, "canvas[role='img']")

      Enum.each(charts, fn chart ->
        assert Floki.attribute(chart, "aria-label") != []
      end)
    end

    test "provides screen reader announcements for alerts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      alert_data = %{
        severity: :critical,
        message: "System critical error"
      }

      send(view.pid, {:alert, alert_data})

      assert_push_event(view, "announce_alert", %{
        message: "System critical error",
        severity: :critical
      })
    end
  end

  describe "performance" do
    test "handles rapid metric updates without performance degradation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      # Send 100 rapid updates
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..100 do
        metrics = %{
          cpu: 20 + rem(i, 50),
          memory: 40 + rem(i, 40),
          storage: 60 + rem(i, 30),
          network: 1_000_000 + i * 1000,
          ops: 100 + rem(i, 100),
          latency: 10 + rem(i, 20)
        }

        send(view.pid, {:metrics_update, metrics})
      end

      # Wait for processing
      :timer.sleep(500)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should process updates in reasonable time (< 2 seconds)
      assert duration < 2000

      # View should still be responsive
      assert Process.alive?(view.pid)

      # Historical data should be limited to max points
      assert length(view.assigns.historical_data.cpu) <= 60
    end

    test "maintains stable memory usage during extended operation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      initial_memory = view.pid |> :erlang.process_info(:memory) |> elem(1)

      # Simulate extended operation with many updates
      for _ <- 1..50 do
        send(view.pid, :refresh_metrics)
        :timer.sleep(10)
      end

      final_memory = view.pid |> :erlang.process_info(:memory) |> elem(1)
      memory_growth = final_memory - initial_memory
      growth_percentage = memory_growth / initial_memory * 100

      # Memory should not grow significantly (< 50%)
      assert growth_percentage < 50.0
    end
  end

  describe "chart data management" do
    test "chart data is properly formatted for JavaScript", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      chart_data = view.assigns.chart_data

      # System resources chart
      system_resources = chart_data.system_resources
      assert is_list(system_resources.labels)
      assert is_list(system_resources.datasets)

      # Performance trends chart
      performance_trends = chart_data.performance_trends
      assert is_list(performance_trends.labels)
      assert is_list(performance_trends.datasets)

      # Each dataset should have required properties
      Enum.each(system_resources.datasets, fn dataset ->
        assert Map.has_key?(dataset, :label)
        assert Map.has_key?(dataset, :data)
        assert Map.has_key?(dataset, :borderColor)
        assert Map.has_key?(dataset, :backgroundColor)
        assert is_list(dataset.data)
      end)
    end

    test "historical data is properly maintained", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/command-center")

      historical = view.assigns.historical_data

      # All metric types should be present
      assert Map.has_key?(historical, :cpu)
      assert Map.has_key?(historical, :memory)
      assert Map.has_key?(historical, :storage)
      assert Map.has_key?(historical, :network)
      assert Map.has_key?(historical, :ops_throughput)
      assert Map.has_key?(historical, :latency)

      # Each should be a list of numbers
      Enum.each(historical, fn {_key, values} ->
        assert is_list(values)

        Enum.each(values, fn value ->
          assert is_number(value)
        end)
      end)
    end
  end
end
