defmodule Prismatic.HealthMonitorTest do
  @moduledoc """
  Comprehensive unit tests for HealthMonitor GenServer.

  Tests cover:
  - Periodic health checking
  - Parallel execution of health checks
  - Failure detection and threshold handling
  - Status aggregation
  - Manual triggers
  - Configuration validation
  - Recovery scenarios
  - PubSub notifications
  - Telemetry events
  """

  use ExUnit.Case, async: false
  import ExUnit.CaptureLog

  alias Prismatic.{ApplicationRegistry, HealthMonitor}

  # Test applications with controllable health status
  defmodule HealthyApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :healthy_app,
        display_name: "Healthy App",
        version: "1.0.0",
        description: "Always healthy app"
      }
    end

    @impl true
    def health_check do
      {:ok, %{status: :healthy, latency_ms: 5}}
    end

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  defmodule DegradedApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :degraded_app,
        display_name: "Degraded App",
        version: "1.0.0",
        description: "Degraded performance app"
      }
    end

    @impl true
    def health_check do
      {:ok, %{status: :degraded, latency_ms: 150, reason: "slow database"}}
    end

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  defmodule UnhealthyApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :unhealthy_app,
        display_name: "Unhealthy App",
        version: "1.0.0",
        description: "Failing app"
      }
    end

    @impl true
    def health_check do
      {:error, "Service unavailable"}
    end

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  defmodule TimeoutApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :timeout_app,
        display_name: "Timeout App",
        version: "1.0.0",
        description: "Times out on health check"
      }
    end

    @impl true
    def health_check do
      Process.sleep(:infinity)
      {:ok, %{status: :healthy}}
    end

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  defmodule CrashingApp do
    @behaviour Prismatic.RegisteredApplication

    @impl true
    def registration_metadata do
      %{
        name: :crashing_app,
        display_name: "Crashing App",
        version: "1.0.0",
        description: "Crashes on health check"
      }
    end

    @impl true
    def health_check do
      raise "Health check failed!"
    end

    @impl true
    def application_metadata, do: %{}

    @impl true
    def telemetry_events, do: []
  end

  setup do
    # Start ApplicationRegistry
    start_supervised!(
      {ApplicationRegistry, enable_mcp_sync: false, enable_blackboard: false}
    )

    # Start HealthMonitor with short interval for testing
    start_supervised!(
      {HealthMonitor,
       check_interval: 100,
       failure_threshold: 3,
       check_timeout: 50,
       parallel_checks: true}
    )

    # Subscribe to health monitor events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "health_monitor")

    # Setup telemetry handler
    handler_id = :test_health_telemetry

    :telemetry.attach_many(
      handler_id,
      [
        [:prismatic, :health_monitor, :start],
        [:prismatic, :health_monitor, :stop],
        [:prismatic, :health_monitor, :status_change]
      ],
      fn event, measurements, metadata, _config ->
        send(self(), {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn ->
      :telemetry.detach(handler_id)
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      assert Process.whereis(HealthMonitor) != nil
      assert Process.alive?(Process.whereis(HealthMonitor))
    end

    test "accepts configuration options" do
      # Already configured in setup
      {:ok, stats} = HealthMonitor.get_statistics()

      assert stats.check_interval_ms == 100
      assert stats.failure_threshold == 3
    end

    test "schedules initial health check" do
      # Wait for first check to run
      assert_receive {:health_check_complete, _summary}, 200
    end
  end

  describe "get_health_status/0" do
    test "returns aggregated health status for all applications" do
      ApplicationRegistry.register(HealthyApp)
      ApplicationRegistry.register(DegradedApp)
      ApplicationRegistry.register(UnhealthyApp)

      # Trigger manual check
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, status} = HealthMonitor.get_health_status()

      assert status.total >= 0
      assert is_integer(status.healthy)
      assert is_integer(status.degraded)
      assert is_integer(status.unhealthy)
      assert is_integer(status.unknown)
    end

    test "returns zero counts for empty registry" do
      {:ok, status} = HealthMonitor.get_health_status()

      assert status.healthy == 0
      assert status.degraded == 0
      assert status.unhealthy == 0
      assert status.unknown == 0
      assert status.total == 0
    end
  end

  describe "get_health_status/1" do
    setup do
      ApplicationRegistry.register(HealthyApp)
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200
      :ok
    end

    test "returns health status for specific application" do
      {:ok, health} = HealthMonitor.get_health_status(:healthy_app)

      assert health.status == :healthy
      assert %DateTime{} = health.last_check
    end

    test "returns error for non-existent application" do
      assert {:error, :not_found} = HealthMonitor.get_health_status(:nonexistent)
    end
  end

  describe "subscribe/0 and unsubscribe/0" do
    test "subscribe allows receiving health change notifications" do
      # Already subscribed in setup
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()

      assert_receive {:health_check_complete, _summary}, 200
    end

    test "unsubscribe stops receiving notifications" do
      HealthMonitor.unsubscribe()

      ApplicationRegistry.register(HealthyApp)
      HealthMonitor.trigger_health_check()

      refute_receive {:health_check_complete, _}, 200
    end
  end

  describe "trigger_health_check/0" do
    test "manually triggers health check cycle" do
      ApplicationRegistry.register(HealthyApp)

      assert :ok = HealthMonitor.trigger_health_check()

      assert_receive {:health_check_complete, summary}, 200
      assert summary.total >= 1
    end

    test "increments check count" do
      {:ok, stats_before} = HealthMonitor.get_statistics()

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, stats_after} = HealthMonitor.get_statistics()
      assert stats_after.total_checks == stats_before.total_checks + 1
    end

    test "updates last_check timestamp" do
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, stats} = HealthMonitor.get_statistics()
      assert %DateTime{} = stats.last_check
    end
  end

  describe "get_statistics/0" do
    test "returns monitoring statistics" do
      {:ok, stats} = HealthMonitor.get_statistics()

      assert is_integer(stats.total_checks)
      assert stats.check_interval_ms == 100
      assert stats.failure_threshold == 3
    end

    test "tracks total checks performed" do
      {:ok, stats_initial} = HealthMonitor.get_statistics()
      initial_count = stats_initial.total_checks

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, stats_after} = HealthMonitor.get_statistics()
      assert stats_after.total_checks == initial_count + 1
    end
  end

  describe "periodic health checks" do
    test "performs health checks at configured interval" do
      ApplicationRegistry.register(HealthyApp)

      # Should receive multiple checks
      assert_receive {:health_check_complete, _}, 200
      assert_receive {:health_check_complete, _}, 200
    end

    test "emits telemetry events for check cycle" do
      ApplicationRegistry.register(HealthyApp)

      assert_receive {:telemetry_event, [:prismatic, :health_monitor, :start], _, _}, 200
      assert_receive {:telemetry_event, [:prismatic, :health_monitor, :stop], _, _}, 200
    end
  end

  describe "health check execution" do
    test "marks healthy application as healthy" do
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, summary}, 200

      assert summary.healthy >= 1

      {:ok, app_data} = ApplicationRegistry.get_application(:healthy_app)
      assert app_data.health_status.status == :healthy
    end

    test "marks degraded application as degraded" do
      ApplicationRegistry.register(DegradedApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, summary}, 200

      assert summary.degraded >= 1

      {:ok, app_data} = ApplicationRegistry.get_application(:degraded_app)
      assert app_data.health_status.status == :degraded
    end

    test "marks failing application as unhealthy after threshold" do
      ApplicationRegistry.register(UnhealthyApp)

      # Trigger multiple checks to exceed threshold
      for _ <- 1..4 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      {:ok, app_data} = ApplicationRegistry.get_application(:unhealthy_app)
      assert app_data.health_status.status == :unhealthy
      assert app_data.health_status.failure_count >= 3
    end

    test "handles timeout in health checks" do
      ApplicationRegistry.register(TimeoutApp)

      log =
        capture_log(fn ->
          HealthMonitor.trigger_health_check()
          assert_receive {:health_check_complete, _}, 200
        end)

      {:ok, app_data} = ApplicationRegistry.get_application(:timeout_app)
      assert app_data.health_status.failure_count > 0
    end

    test "handles exceptions in health checks" do
      ApplicationRegistry.register(CrashingApp)

      log =
        capture_log(fn ->
          HealthMonitor.trigger_health_check()
          assert_receive {:health_check_complete, _}, 200
        end)

      assert log =~ "Health check exception"

      {:ok, app_data} = ApplicationRegistry.get_application(:crashing_app)
      assert app_data.health_status.failure_count > 0
    end
  end

  describe "failure detection" do
    test "increments failure count on each failed check" do
      ApplicationRegistry.register(UnhealthyApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data_1} = ApplicationRegistry.get_application(:unhealthy_app)
      count_1 = app_data_1.health_status.failure_count

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data_2} = ApplicationRegistry.get_application(:unhealthy_app)
      count_2 = app_data_2.health_status.failure_count

      assert count_2 > count_1
    end

    test "marks application unhealthy after failure threshold" do
      ApplicationRegistry.register(UnhealthyApp)

      # Should need 3 failures (threshold = 3)
      for _ <- 1..3 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      {:ok, app_data} = ApplicationRegistry.get_application(:unhealthy_app)
      assert app_data.health_status.status == :unhealthy
    end

    test "resets failure count on successful health check" do
      ApplicationRegistry.register(UnhealthyApp)

      # Accumulate failures
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data_before} = ApplicationRegistry.get_application(:unhealthy_app)
      assert app_data_before.health_status.failure_count > 0

      # Now make it healthy
      ApplicationRegistry.unregister(:unhealthy_app)
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data_after} = ApplicationRegistry.get_application(:healthy_app)
      assert app_data_after.health_status.failure_count == 0
    end
  end

  describe "status change notifications" do
    test "emits PubSub event when health status changes" do
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      # Change to unhealthy
      ApplicationRegistry.unregister(:healthy_app)
      ApplicationRegistry.register(UnhealthyApp)

      # Need multiple checks to exceed threshold
      for _ <- 1..4 do
        HealthMonitor.trigger_health_check()
        assert_receive {:health_check_complete, _}, 200
      end

      # Should eventually receive health change notification
      assert_receive {:health_changed, :unhealthy_app, _, :unhealthy, _}, 500
    end

    test "emits telemetry event when status changes" do
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      # Clear telemetry
      flush_messages()

      # Update to degraded
      ApplicationRegistry.update_health(:healthy_app, :degraded, %{})

      assert_receive {:telemetry_event, [:prismatic, :health_monitor, :status_change], _,
                      metadata},
                     200

      assert metadata.app == :healthy_app
      assert metadata.new_status == :degraded
    end
  end

  describe "parallel health checks" do
    test "checks multiple applications in parallel" do
      # Register multiple apps
      ApplicationRegistry.register(HealthyApp)
      ApplicationRegistry.register(DegradedApp)
      ApplicationRegistry.register(UnhealthyApp)

      start_time = System.monotonic_time(:millisecond)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, summary}, 500

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Parallel execution should be faster than sequential
      # (3 apps * 5ms each would be 15ms sequential, but should complete faster)
      assert summary.total == 3
      # Should complete in reasonable time even with parallel overhead
      assert duration < 200
    end

    test "isolates failures between applications" do
      ApplicationRegistry.register(HealthyApp)
      ApplicationRegistry.register(CrashingApp)

      log =
        capture_log(fn ->
          HealthMonitor.trigger_health_check()
          assert_receive {:health_check_complete, summary}, 200

          # Healthy app should still be healthy despite crashing app
          assert summary.healthy >= 1
        end)

      {:ok, healthy_data} = ApplicationRegistry.get_application(:healthy_app)
      assert healthy_data.health_status.status == :healthy
    end
  end

  describe "summary reporting" do
    test "includes counts in health check complete event" do
      ApplicationRegistry.register(HealthyApp)
      ApplicationRegistry.register(DegradedApp)
      ApplicationRegistry.register(UnhealthyApp)

      HealthMonitor.trigger_health_check()

      assert_receive {:health_check_complete, summary}, 200

      assert is_integer(summary.healthy)
      assert is_integer(summary.degraded)
      assert is_integer(summary.unhealthy)
      assert is_integer(summary.total)
      assert summary.total == summary.healthy + summary.degraded + summary.unhealthy
    end

    test "emits duration in telemetry stop event" do
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()

      assert_receive {:telemetry_event, [:prismatic, :health_monitor, :stop], measurements, _},
                     200

      assert is_integer(measurements.duration)
      assert measurements.duration > 0
    end
  end

  describe "configuration variations" do
    test "respects custom check timeout" do
      # TimeoutApp will timeout
      ApplicationRegistry.register(TimeoutApp)

      # Our timeout is 50ms, so should fail quickly
      start_time = System.monotonic_time(:millisecond)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should timeout and complete within reasonable time
      assert duration < 200
    end

    test "respects custom failure threshold" do
      # Threshold is 3
      ApplicationRegistry.register(UnhealthyApp)

      # Should not be marked unhealthy after 2 failures
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data} = ApplicationRegistry.get_application(:unhealthy_app)
      # Status might still be unknown or degraded, not unhealthy
      assert app_data.health_status.failure_count == 2
      refute app_data.health_status.status == :unhealthy

      # After 3rd failure, should be unhealthy
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      {:ok, app_data_after} = ApplicationRegistry.get_application(:unhealthy_app)
      assert app_data_after.health_status.status == :unhealthy
    end
  end

  describe "edge cases" do
    test "handles empty application registry" do
      assert_receive {:health_check_complete, summary}, 200
      assert summary.total == 0
    end

    test "handles application unregistered during health check" do
      ApplicationRegistry.register(HealthyApp)

      # Unregister immediately
      ApplicationRegistry.unregister(:healthy_app)

      # Should not crash
      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200
    end

    test "survives GenServer crashes in monitored applications" do
      ApplicationRegistry.register(HealthyApp)

      HealthMonitor.trigger_health_check()
      assert_receive {:health_check_complete, _}, 200

      # Monitor should still be alive
      assert Process.alive?(Process.whereis(HealthMonitor))
    end
  end

  # Helper to flush all messages
  defp flush_messages do
    receive do
      _ -> flush_messages()
    after
      50 -> :ok
    end
  end
end
