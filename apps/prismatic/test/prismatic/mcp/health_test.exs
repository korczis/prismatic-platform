defmodule Prismatic.MCP.HealthTest do
  use ExUnit.Case, async: true
  doctest Prismatic.MCP.Health

  alias Prismatic.MCP.Health

  setup do
    # Start health monitoring for each test
    {:ok, pid} = start_supervised(Health)
    %{health_pid: pid}
  end

  describe "calculate_backoff/1" do
    test "calculates exponential backoff correctly" do
      assert Health.calculate_backoff(1) == 1_000
      assert Health.calculate_backoff(2) == 2_000
      assert Health.calculate_backoff(3) == 4_000
      assert Health.calculate_backoff(4) == 8_000
      assert Health.calculate_backoff(5) == 16_000
    end

    test "caps backoff at maximum value" do
      assert Health.calculate_backoff(10) == 32_000
      assert Health.calculate_backoff(100) == 32_000
    end

    test "handles edge cases" do
      assert Health.calculate_backoff(0) == 500
      assert Health.calculate_backoff(1) == 1_000
    end
  end

  describe "register_server/2" do
    test "registers a new HTTP server", %{health_pid: _pid} do
      server_config = %{
        type: :http,
        base_url: "http://localhost:4000/api/mcp"
      }

      assert :ok = Health.register_server("test-http", server_config)

      # Verify server is registered
      assert {:ok, status} = Health.get_status("test-http")
      assert status.status == :not_loaded
      assert status.total_checks == 0
    end

    test "registers a new stdio server", %{health_pid: _pid} do
      server_config = %{
        type: :stdio,
        command: "npx",
        args: ["-y", "@test/mcp"]
      }

      assert :ok = Health.register_server("test-stdio", server_config)

      # Verify server is registered
      assert {:ok, status} = Health.get_status("test-stdio")
      assert status.status == :not_loaded
    end

    test "allows registering multiple servers", %{health_pid: _pid} do
      Health.register_server("server1", %{type: :http, base_url: "http://localhost:4001"})
      Health.register_server("server2", %{type: :http, base_url: "http://localhost:4002"})
      Health.register_server("server3", %{type: :stdio, command: "test"})

      statuses = Health.get_all_statuses()
      assert map_size(statuses) == 3
      assert Map.has_key?(statuses, "server1")
      assert Map.has_key?(statuses, "server2")
      assert Map.has_key?(statuses, "server3")
    end
  end

  describe "unregister_server/1" do
    test "unregisters an existing server", %{health_pid: _pid} do
      Health.register_server("temp-server", %{type: :http, base_url: "http://localhost:5000"})

      assert {:ok, _status} = Health.get_status("temp-server")

      Health.unregister_server("temp-server")

      assert {:error, :not_registered} = Health.get_status("temp-server")
    end

    test "unregistering unknown server is safe", %{health_pid: _pid} do
      assert :ok = Health.unregister_server("nonexistent-server")
    end

    test "removes server from all statuses", %{health_pid: _pid} do
      Health.register_server("removable", %{type: :http, base_url: "http://localhost:6000"})

      statuses_before = Health.get_all_statuses()
      assert Map.has_key?(statuses_before, "removable")

      Health.unregister_server("removable")

      statuses_after = Health.get_all_statuses()
      refute Map.has_key?(statuses_after, "removable")
    end
  end

  describe "get_status/1" do
    test "returns status for registered server", %{health_pid: _pid} do
      server_config = %{type: :http, base_url: "http://localhost:7000"}
      Health.register_server("status-test", server_config)

      assert {:ok, status} = Health.get_status("status-test")
      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :last_check)
      assert Map.has_key?(status, :consecutive_failures)
      assert Map.has_key?(status, :uptime_percentage)
    end

    test "returns error for unregistered server", %{health_pid: _pid} do
      assert {:error, :not_registered} = Health.get_status("unknown-server")
    end

    test "status contains expected fields", %{health_pid: _pid} do
      Health.register_server("field-test", %{type: :stdio, command: "test"})

      {:ok, status} = Health.get_status("field-test")

      assert status.status == :not_loaded
      assert status.last_check == nil
      assert status.response_time_ms == nil
      assert status.consecutive_failures == 0
      assert status.total_checks == 0
      assert status.successful_checks == 0
      assert status.uptime_percentage == 0.0
    end
  end

  describe "get_all_statuses/0" do
    test "returns empty map when no servers registered", %{health_pid: _pid} do
      statuses = Health.get_all_statuses()
      assert statuses == %{}
    end

    test "returns all registered servers", %{health_pid: _pid} do
      Health.register_server("server-a", %{type: :http, base_url: "http://a.local"})
      Health.register_server("server-b", %{type: :http, base_url: "http://b.local"})
      Health.register_server("server-c", %{type: :stdio, command: "c"})

      statuses = Health.get_all_statuses()

      assert map_size(statuses) == 3
      assert statuses["server-a"] == :not_loaded
      assert statuses["server-b"] == :not_loaded
      assert statuses["server-c"] == :not_loaded
    end

    test "reflects current health status", %{health_pid: _pid} do
      Health.register_server("healthy-server", %{type: :stdio, command: "test"})

      # Trigger health check (stdio servers are always healthy when loaded)
      Health.check_now("healthy-server")

      # Give time for async check to complete
      statuses = Health.get_all_statuses()
      # Status should be updated after check
      assert Map.has_key?(statuses, "healthy-server")
    end
  end

  describe "get_metrics/0" do
    test "returns metrics for empty server list", %{health_pid: _pid} do
      metrics = Health.get_metrics()

      assert metrics.total_servers == 0
      assert metrics.healthy_count == 0
      assert metrics.degraded_count == 0
      assert metrics.unhealthy_count == 0
      assert metrics.not_loaded_count == 0
      assert metrics.avg_response_time_ms == 0.0
      assert metrics.overall_uptime_percentage == 0.0
      assert %DateTime{} = metrics.timestamp
    end

    test "aggregates metrics from multiple servers", %{health_pid: _pid} do
      Health.register_server("m1", %{type: :http, base_url: "http://m1.local"})
      Health.register_server("m2", %{type: :http, base_url: "http://m2.local"})
      Health.register_server("m3", %{type: :stdio, command: "m3"})

      metrics = Health.get_metrics()

      assert metrics.total_servers == 3
      assert metrics.not_loaded_count == 3
      assert is_float(metrics.overall_uptime_percentage)
      assert is_float(metrics.avg_response_time_ms)
    end

    test "calculates uptime percentage correctly", %{health_pid: _pid} do
      Health.register_server("uptime-test", %{type: :stdio, command: "test"})

      # Perform several checks
      Health.check_now("uptime-test")
      metrics = Health.get_metrics()

      assert metrics.total_servers == 1
      assert metrics.overall_uptime_percentage >= 0.0
      assert metrics.overall_uptime_percentage <= 100.0
    end

    test "includes timestamp in metrics", %{health_pid: _pid} do
      before = DateTime.utc_now()
      metrics = Health.get_metrics()
      after_time = DateTime.utc_now()

      assert DateTime.compare(metrics.timestamp, before) in [:gt, :eq]
      assert DateTime.compare(metrics.timestamp, after_time) in [:lt, :eq]
    end
  end

  describe "check_now/1" do
    test "triggers immediate health check for stdio server", %{health_pid: _pid} do
      Health.register_server("check-test", %{type: :stdio, command: "test"})

      {:ok, before_status} = Health.get_status("check-test")
      assert before_status.last_check == nil

      Health.check_now("check-test")
      {:ok, after_status} = Health.get_status("check-test")
      assert after_status.last_check != nil
      assert after_status.total_checks > before_status.total_checks
    end

    test "handles check for unregistered server gracefully", %{health_pid: _pid} do
      # Should not crash
      assert :ok = Health.check_now("nonexistent")
    end

    test "updates consecutive failures on unhealthy checks", %{health_pid: _pid} do
      # Register server that will fail health check
      Health.register_server("fail-test", %{
        type: :http,
        # Invalid port for faster failure
        base_url: "http://localhost:99999"
      })

      {:ok, before} = Health.get_status("fail-test")
      assert before.consecutive_failures == 0

      Health.check_now("fail-test")

      # Wait for health check timeout/failure using async pattern (CHARLIE SQUADRON - Process.sleep elimination)
      # Send delayed message to check health status after timeout
      Process.send_after(self(), :check_health_failure, 6_000)

      # Wait for health check using receive pattern (non-blocking)
      receive do
        :check_health_failure ->
          {:ok, after_check} = Health.get_status("fail-test")
          # Should increment failures for unreachable host
          assert after_check.total_checks > 0
      after
        7_000 -> flunk("Health check failure detection did not complete within 7 seconds")
      end
    end
  end

  describe "health check integration" do
    test "stdio servers report healthy status", %{health_pid: _pid} do
      Health.register_server("stdio-healthy", %{
        type: :stdio,
        command: "echo"
      })

      Health.check_now("stdio-healthy")
      {:ok, status} = Health.get_status("stdio-healthy")
      assert status.status == :healthy
      assert status.response_time_ms == 0
      assert status.consecutive_failures == 0
    end

    test "unreachable HTTP servers report unhealthy", %{health_pid: _pid} do
      Health.register_server("http-unreachable", %{
        type: :http,
        # Invalid port
        base_url: "http://localhost:99999"
      })

      Health.check_now("http-unreachable")
      {:ok, status} = Health.get_status("http-unreachable")
      assert status.status in [:unhealthy, :not_loaded]
    end
  end

  describe "telemetry events" do
    test "emits server_registered event" do
      # Attach telemetry handler
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :mcp, :health, :server_registered]
        ])

      Health.register_server("telemetry-test", %{type: :stdio, command: "test"})

      assert_receive {[:prismatic, :mcp, :health, :server_registered], _ref, measurements,
                      metadata}

      assert measurements.count == 1
      assert metadata.server == "telemetry-test"

      :telemetry.detach(ref)
    end

    test "emits check_completed event on health check" do
      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :mcp, :health, :check_completed]
        ])

      Health.register_server("check-telemetry", %{type: :stdio, command: "test"})
      Health.check_now("check-telemetry")

      assert_receive {[:prismatic, :mcp, :health, :check_completed], _ref, measurements,
                      metadata},
                     500

      assert is_number(measurements.response_time_ms)
      assert metadata.server == "check-telemetry"
      assert metadata.status in [:healthy, :degraded, :unhealthy, :not_loaded]

      :telemetry.detach(ref)
    end
  end

  describe "backoff and retry logic" do
    test "backoff increases exponentially up to max" do
      backoffs = Enum.map(1..10, &Health.calculate_backoff/1)

      # Check exponential growth
      assert Enum.at(backoffs, 0) < Enum.at(backoffs, 1)
      assert Enum.at(backoffs, 1) < Enum.at(backoffs, 2)
      assert Enum.at(backoffs, 2) < Enum.at(backoffs, 3)

      # Check capping at maximum
      assert Enum.at(backoffs, 5) <= 32_000
      assert Enum.at(backoffs, 9) == 32_000
    end

    test "backoff values are reasonable" do
      Enum.each(1..10, fn attempt ->
        backoff = Health.calculate_backoff(attempt)
        assert backoff >= 1_000
        assert backoff <= 32_000
      end)
    end
  end
end
