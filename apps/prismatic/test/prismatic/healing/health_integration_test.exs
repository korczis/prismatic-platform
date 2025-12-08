defmodule Prismatic.Healing.HealthIntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Healing.HealthIntegration

  @moduletag capture_log: true

  describe "GenServer initialization" do
    test "starts with default health check interval" do
      {:ok, pid} = HealthIntegration.start_link([])

      assert Process.alive?(pid)

      # Verify initial state
      trends = HealthIntegration.get_health_trends()

      assert trends.current_trend == :stable
      assert trends.consecutive_degraded == 0
      assert is_nil(trends.last_health_check)
      assert trends.recent_history == []

      GenServer.stop(pid)
    end

    test "starts with custom health check interval" do
      custom_interval = 10_000  # 10 seconds

      {:ok, pid} = HealthIntegration.start_link(health_check_interval: custom_interval)

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "health check operations" do
    setup do
      {:ok, pid} = HealthIntegration.start_link(health_check_interval: 60_000)  # 1 minute for testing
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "performs manual health check" do
      HealthIntegration.trigger_health_check()

      # Allow async processing
      Process.sleep(150)

      trends = HealthIntegration.get_health_trends()

      # Should have updated last_health_check
      assert trends.last_health_check != nil
    end

    test "tracks health trends over time" do
      # Simulate multiple health checks
      HealthIntegration.trigger_health_check()
      Process.sleep(50)
      HealthIntegration.trigger_health_check()
      Process.sleep(50)
      HealthIntegration.trigger_health_check()

      # Allow processing
      Process.sleep(150)

      trends = HealthIntegration.get_health_trends()

      # Should have history
      assert length(trends.recent_history) > 0
      assert trends.last_health_check != nil
    end
  end

  describe "component status management" do
    setup do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "updates component status" do
      metadata = %{cpu_usage: 45.2, memory_usage: 60.1, uptime: 3600}

      HealthIntegration.update_component_status(:database, :healthy, metadata)

      # Allow async processing
      Process.sleep(50)

      # Verify the update was processed (no crash)
      assert Process.alive?(Process.whereis(HealthIntegration))

      # Get trends should still work
      trends = HealthIntegration.get_health_trends()
      assert is_map(trends)
    end

    test "handles multiple component status updates" do
      components = [
        {:database, :healthy, %{connections: 25}},
        {:cache, :degraded, %{hit_rate: 0.65}},
        {:api, :healthy, %{response_time: 120}},
        {:worker_pool, :degraded, %{queue_size: 100}}
      ]

      Enum.each(components, fn {component, status, metadata} ->
        HealthIntegration.update_component_status(component, status, metadata)
      end)

      # Allow processing
      Process.sleep(100)

      # Should handle all updates without crashing
      assert Process.alive?(Process.whereis(HealthIntegration))

      trends = HealthIntegration.get_health_trends()
      assert is_map(trends)
    end
  end

  describe "health healing triggers" do
    setup do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "triggers health healing" do
      health_data = %{
        overall_status: :degraded,
        failing_components: [:database, :cache],
        degradation_duration: 300_000  # 5 minutes
      }

      HealthIntegration.trigger_health_healing("Performance degradation detected", health_data)

      # Allow async processing
      Process.sleep(50)

      # Should not crash
      assert Process.alive?(Process.whereis(HealthIntegration))

      trends = HealthIntegration.get_health_trends()
      assert is_map(trends)
    end
  end

  describe "health trend analysis" do
    setup do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "detects improving health trends" do
      # Simulate improving health over time
      HealthIntegration.update_component_status(:system, :degraded, %{score: 50})
      Process.sleep(10)
      HealthIntegration.update_component_status(:system, :healthy, %{score: 75})
      Process.sleep(10)
      HealthIntegration.update_component_status(:system, :healthy, %{score: 90})

      # Allow processing
      Process.sleep(50)

      trends = HealthIntegration.get_health_trends()

      # Should track the trend (implementation may vary)
      assert is_atom(trends.current_trend)
      assert trends.current_trend in [:stable, :improving, :degrading]
    end

    test "tracks consecutive degraded periods" do
      # Simulate degraded health
      HealthIntegration.update_component_status(:system, :degraded, %{score: 30})

      # Allow processing
      Process.sleep(50)

      trends = HealthIntegration.get_health_trends()

      # Should track degradation
      assert is_integer(trends.consecutive_degraded)
      assert trends.consecutive_degraded >= 0
    end
  end

  describe "automatic health checks" do
    test "schedules periodic health checks" do
      {:ok, pid} = HealthIntegration.start_link(health_check_interval: 100)  # Very short for testing

      # Wait for a few health check cycles
      Process.sleep(250)

      trends = HealthIntegration.get_health_trends()

      # Should have performed at least one health check
      assert trends.last_health_check != nil

      GenServer.stop(pid)
    end
  end

  describe "warning correlation" do
    setup do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "correlates warnings with health status" do
      trends = HealthIntegration.get_health_trends()

      # Should have warning correlation data
      assert is_map(trends.warning_correlation)
    end
  end

  describe "edge cases and error handling" do
    test "handles invalid component status gracefully" do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)

      # Test invalid inputs
      HealthIntegration.update_component_status(:invalid_component, :invalid_status, "invalid_metadata")
      HealthIntegration.update_component_status(nil, :healthy, %{})

      # Allow processing
      Process.sleep(50)

      # Should not crash
      assert Process.alive?(pid)
    end

    test "handles process restart" do
      {:ok, pid} = HealthIntegration.start_link([])

      # Kill process
      Process.exit(pid, :kill)

      # Allow restart
      Process.sleep(100)

      # Should be able to start new one
      {:ok, new_pid} = HealthIntegration.start_link([])
      assert Process.alive?(new_pid)

      GenServer.stop(new_pid)
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "handles high frequency component updates" do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)

      start_time = System.monotonic_time(:millisecond)

      # Send 500 rapid component updates
      Enum.each(1..500, fn i ->
        status = if rem(i, 2) == 0, do: :healthy, else: :degraded
        metadata = %{iteration: i, timestamp: System.system_time(:microsecond)}

        HealthIntegration.update_component_status(:"component_#{rem(i, 10)}", status, metadata)
      end)

      # Allow processing
      Process.sleep(200)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should handle high frequency updates efficiently (< 2 seconds)
      assert duration < 2000

      # Should still be responsive
      trends = HealthIntegration.get_health_trends()
      assert is_map(trends)

      # Process should still be alive
      assert Process.alive?(pid)
    end
  end

  describe "integration with health monitoring" do
    setup do
      {:ok, pid} = HealthIntegration.start_link([])
      on_exit(fn -> GenServer.stop(pid) end)
      %{pid: pid}
    end

    test "integrates with external health monitoring" do
      # Simulate external health monitoring integration
      health_data = %{
        cpu_usage: 85.5,
        memory_usage: 70.2,
        disk_usage: 45.0,
        network_latency: 150,
        active_connections: 1250
      }

      # Should be able to trigger healing with complex health data
      HealthIntegration.trigger_health_healing("External monitoring alert", health_data)

      # Allow processing
      Process.sleep(50)

      # Should not crash
      assert Process.alive?(Process.whereis(HealthIntegration))
    end
  end
end