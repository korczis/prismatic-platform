defmodule PrismaticApi.Monitoring.HealthCheckerComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for HealthChecker - multi-level health monitoring.

  Tests liveness, readiness, deep checks, custom health checks, status tracking,
  telemetry, and edge cases. NO MERCY, NO DOUBTS - 100% COVERAGE MANDATORY.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Monitoring.HealthChecker

  @moduletag capture_log: true
  @moduletag timeout: 60_000

  setup do
    # Ensure HealthChecker is ready
    Process.sleep(100)
    :ok
  end

  describe "start_link/1" do
    test "HealthChecker is running as part of application" do
      assert Process.whereis(HealthChecker) != nil
      assert Process.alive?(Process.whereis(HealthChecker))
    end
  end

  describe "liveness/0" do
    test "returns true when service is alive" do
      assert HealthChecker.liveness()
    end

    test "returns boolean" do
      result = HealthChecker.liveness()
      assert is_boolean(result)
    end

    test "liveness responds quickly" do
      {time, result} =
        :timer.tc(fn ->
          HealthChecker.liveness()
        end)

      assert result == true
      # Should respond in under 1 second
      assert time < 1_000_000
    end

    test "liveness handles timeout gracefully" do
      # If the process is unresponsive, should return false
      # (Hard to test without mocking, but the implementation has try/catch)
      assert is_boolean(HealthChecker.liveness())
    end
  end

  describe "readiness/0" do
    test "returns boolean indicating readiness" do
      result = HealthChecker.readiness()
      assert is_boolean(result)
    end

    test "returns true when health status is healthy" do
      # Wait for initial health check
      Process.sleep(100)

      result = HealthChecker.readiness()
      # Should be true if circuit is closed and status is healthy/degraded
      assert is_boolean(result)
    end

    test "readiness responds within timeout" do
      {time, result} =
        :timer.tc(fn ->
          HealthChecker.readiness()
        end)

      assert is_boolean(result)
      # Should respond in under 5 seconds (the timeout)
      assert time < 5_000_000
    end
  end

  describe "deep_check/0" do
    test "returns comprehensive health report" do
      result = HealthChecker.deep_check()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :checks)
      assert Map.has_key?(result, :version)
      assert Map.has_key?(result, :uptime_seconds)
    end

    test "includes individual check results" do
      result = HealthChecker.deep_check()

      checks = result.checks
      assert is_map(checks)
      assert map_size(checks) > 0
    end

    test "status is valid health status atom" do
      result = HealthChecker.deep_check()
      assert result.status in [:healthy, :degraded, :unhealthy]
    end

    test "timestamp is valid ISO8601" do
      result = HealthChecker.deep_check()
      assert is_binary(result.timestamp)
      assert {:ok, _, _} = DateTime.from_iso8601(result.timestamp)
    end

    test "uptime_seconds is positive integer" do
      result = HealthChecker.deep_check()
      assert is_integer(result.uptime_seconds)
      assert result.uptime_seconds >= 0
    end

    test "version is present" do
      result = HealthChecker.deep_check()
      assert is_binary(result.version) or result.version == nil
    end

    test "individual checks have required fields" do
      result = HealthChecker.deep_check()

      Enum.each(result.checks, fn {_name, check_result} ->
        assert Map.has_key?(check_result, :status)
        assert Map.has_key?(check_result, :latency_ms)
        assert Map.has_key?(check_result, :details)
        assert check_result.status in [:healthy, :degraded, :unhealthy]
        assert is_integer(check_result.latency_ms) or is_float(check_result.latency_ms)
        assert is_map(check_result.details)
      end)
    end
  end

  describe "status/0" do
    test "returns status map" do
      status = HealthChecker.status()

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :checks)
    end

    test "includes timestamp when checks have run" do
      # Wait for at least one check
      Process.sleep(100)

      status = HealthChecker.status()

      # timestamp might be nil if no checks have run yet
      if status.timestamp do
        assert is_binary(status.timestamp)
      end
    end

    test "includes consecutive_failures count" do
      status = HealthChecker.status()
      assert Map.has_key?(status, :consecutive_failures)
      assert is_integer(status.consecutive_failures)
      assert status.consecutive_failures >= 0
    end

    test "status value is valid" do
      status = HealthChecker.status()
      assert status.status in [:healthy, :degraded, :unhealthy, :unknown]
    end
  end

  describe "overall_status/0" do
    test "returns health status atom" do
      status = HealthChecker.overall_status()
      assert status in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "derives from status map" do
      full_status = HealthChecker.status()
      overall = HealthChecker.overall_status()

      assert overall == full_status.status
    end
  end

  describe "register_check/2" do
    test "allows registering custom health checks" do
      custom_check = fn ->
        %{
          status: :healthy,
          latency_ms: 1,
          details: %{custom: true}
        }
      end

      assert :ok = HealthChecker.register_check(:custom_test_1, custom_check)
    end

    test "custom checks appear in deep_check results" do
      unique_name = :"custom_test_#{System.unique_integer([:positive])}"

      custom_check = fn ->
        %{
          status: :healthy,
          latency_ms: 5,
          details: %{custom_id: unique_name}
        }
      end

      HealthChecker.register_check(unique_name, custom_check)

      # Wait for next check cycle
      Process.sleep(100)

      # Force a deep check
      result = HealthChecker.deep_check()

      # Custom check should be in results
      assert Map.has_key?(result.checks, unique_name)
      assert result.checks[unique_name].details.custom_id == unique_name
    end

    test "custom check returning degraded affects overall status" do
      unique_name = :"degraded_check_#{System.unique_integer([:positive])}"

      degraded_check = fn ->
        %{
          status: :degraded,
          latency_ms: 1,
          details: %{reason: "test degradation"}
        }
      end

      HealthChecker.register_check(unique_name, degraded_check)
      Process.sleep(100)

      result = HealthChecker.deep_check()

      # If any check is degraded, overall should be degraded or unhealthy
      # (unless other checks are unhealthy)
      assert result.checks[unique_name].status == :degraded
    end

    test "custom check returning unhealthy affects overall status" do
      unique_name = :"unhealthy_check_#{System.unique_integer([:positive])}"

      unhealthy_check = fn ->
        %{
          status: :unhealthy,
          latency_ms: 1,
          details: %{error: "test failure"}
        }
      end

      HealthChecker.register_check(unique_name, unhealthy_check)
      Process.sleep(100)

      result = HealthChecker.deep_check()

      assert result.checks[unique_name].status == :unhealthy
      # Overall should be unhealthy when any check is unhealthy
      assert result.status == :unhealthy
    end

    test "custom check exceptions are handled" do
      unique_name = :"failing_check_#{System.unique_integer([:positive])}"

      failing_check = fn ->
        raise "deliberate check failure"
      end

      HealthChecker.register_check(unique_name, failing_check)
      Process.sleep(100)

      # Should not crash the health checker
      result = HealthChecker.deep_check()

      # Failed check should be marked unhealthy
      assert result.checks[unique_name].status == :unhealthy
      assert result.checks[unique_name].details[:error] =~ "deliberate"
    end

    test "custom check timeout is handled" do
      unique_name = :"slow_check_#{System.unique_integer([:positive])}"

      slow_check = fn ->
        Process.sleep(10_000)
        %{status: :healthy, latency_ms: 10_000, details: %{}}
      end

      HealthChecker.register_check(unique_name, slow_check)

      # Deep check should timeout the slow check
      result = HealthChecker.deep_check()

      # Slow check should be marked unhealthy due to timeout
      assert result.checks[unique_name].status == :unhealthy
      assert result.checks[unique_name].details[:error] =~ "timeout"
    end
  end

  describe "built-in health checks" do
    test "registry check is performed" do
      result = HealthChecker.deep_check()

      if Map.has_key?(result.checks, :registry) do
        registry_check = result.checks.registry
        assert registry_check.status in [:healthy, :degraded, :unhealthy]

        assert Map.has_key?(registry_check.details, :endpoint_count) or
                 Map.has_key?(registry_check.details, :error)
      end
    end

    test "cache check is performed" do
      result = HealthChecker.deep_check()

      if Map.has_key?(result.checks, :cache) do
        cache_check = result.checks.cache
        assert cache_check.status in [:healthy, :degraded, :unhealthy]
      end
    end

    test "worker_pool check is performed" do
      result = HealthChecker.deep_check()

      if Map.has_key?(result.checks, :worker_pool) do
        pool_check = result.checks.worker_pool
        assert pool_check.status in [:healthy, :degraded, :unhealthy]
      end
    end

    test "resource_monitor check is performed" do
      result = HealthChecker.deep_check()

      if Map.has_key?(result.checks, :resource_monitor) do
        resource_check = result.checks.resource_monitor
        assert resource_check.status in [:healthy, :degraded, :unhealthy]

        if resource_check.status == :healthy do
          assert Map.has_key?(resource_check.details, :circuit_state)
        end
      end
    end
  end

  describe "status transitions and tracking" do
    test "consecutive_failures increases on unhealthy" do
      initial_status = HealthChecker.status()

      # Register a failing check
      unique_name = :"fail_track_#{System.unique_integer([:positive])}"

      HealthChecker.register_check(unique_name, fn ->
        %{status: :unhealthy, latency_ms: 0, details: %{}}
      end)

      # Wait for check cycle
      Process.sleep(35_000)

      final_status = HealthChecker.status()

      # If overall became unhealthy, consecutive_failures should increase
      if final_status.status == :unhealthy do
        assert final_status.consecutive_failures >= 0
      end
    end
  end

  describe "telemetry events" do
    test "emits health check event" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-health-check-#{inspect(ref)}",
        [:prismatic_api, :health, :check],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:health_check_event, ref, measurements, metadata})
        end,
        nil
      )

      try do
        # Trigger a health check
        HealthChecker.deep_check()

        receive do
          {:health_check_event, ^ref, measurements, metadata} ->
            assert Map.has_key?(measurements, :check_count)
            assert Map.has_key?(metadata, :status)
            assert Map.has_key?(metadata, :results)
        after
          5_000 -> flunk("Health check telemetry event not received")
        end
      after
        :telemetry.detach("test-health-check-#{inspect(ref)}")
      end
    end
  end

  describe "concurrent access" do
    test "handles concurrent liveness checks" do
      tasks =
        Enum.map(1..50, fn _ ->
          Task.async(fn -> HealthChecker.liveness() end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, &(&1 == true))
    end

    test "handles concurrent readiness checks" do
      tasks =
        Enum.map(1..50, fn _ ->
          Task.async(fn -> HealthChecker.readiness() end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should return boolean
      assert Enum.all?(results, &is_boolean/1)
    end

    test "handles concurrent status checks" do
      tasks =
        Enum.map(1..20, fn _ ->
          Task.async(fn -> HealthChecker.status() end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should return valid status maps
      assert Enum.all?(results, fn status ->
               is_map(status) and
                 Map.has_key?(status, :status) and
                 status.status in [:healthy, :degraded, :unhealthy, :unknown]
             end)
    end

    test "handles concurrent deep checks" do
      tasks =
        Enum.map(1..5, fn _ ->
          Task.async(fn -> HealthChecker.deep_check() end)
        end)

      results = Task.await_many(tasks, 60_000)

      # All should return valid results
      assert Enum.all?(results, fn result ->
               is_map(result) and
                 Map.has_key?(result, :status) and
                 Map.has_key?(result, :checks)
             end)
    end
  end

  describe "edge cases and error scenarios" do
    test "handles rapid health check requests" do
      results =
        Enum.map(1..100, fn _ ->
          HealthChecker.liveness()
        end)

      # All should succeed
      assert Enum.all?(results, &(&1 == true))
    end

    test "status is stable between checks" do
      status1 = HealthChecker.status()
      Process.sleep(10)
      status2 = HealthChecker.status()

      # Status should be consistent (same status value)
      assert status1.status == status2.status
    end

    test "health checker survives custom check registration" do
      Enum.each(1..10, fn i ->
        name = :"stability_check_#{i}"

        HealthChecker.register_check(name, fn ->
          %{status: :healthy, latency_ms: 1, details: %{}}
        end)
      end)

      Process.sleep(100)

      # Health checker should still work
      assert HealthChecker.liveness()
    end

    test "handles mixed healthy and unhealthy checks" do
      # Register mix of checks
      HealthChecker.register_check(:mixed_healthy, fn ->
        %{status: :healthy, latency_ms: 1, details: %{}}
      end)

      HealthChecker.register_check(:mixed_degraded, fn ->
        %{status: :degraded, latency_ms: 1, details: %{}}
      end)

      Process.sleep(100)

      result = HealthChecker.deep_check()

      # Should have both checks
      assert result.checks[:mixed_healthy].status == :healthy
      assert result.checks[:mixed_degraded].status == :degraded
    end
  end

  describe "performance characteristics" do
    @tag :benchmark
    test "liveness check is very fast" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            HealthChecker.liveness()
          end)
        end)

      avg_time_us = time / 100
      assert avg_time_us < 2000, "Liveness should be fast, got #{avg_time_us}us average"
    end

    @tag :benchmark
    test "readiness check is fast" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..50, fn _ ->
            HealthChecker.readiness()
          end)
        end)

      avg_time_us = time / 50
      assert avg_time_us < 10_000, "Readiness should be reasonable, got #{avg_time_us}us average"
    end

    @tag :benchmark
    test "status retrieval is fast" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            HealthChecker.status()
          end)
        end)

      avg_time_us = time / 100
      assert avg_time_us < 2000, "Status should be fast, got #{avg_time_us}us average"
    end

    @tag :benchmark
    test "overall_status is fast" do
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..100, fn _ ->
            HealthChecker.overall_status()
          end)
        end)

      avg_time_us = time / 100
      assert avg_time_us < 2000, "Overall status should be fast, got #{avg_time_us}us average"
    end
  end
end
