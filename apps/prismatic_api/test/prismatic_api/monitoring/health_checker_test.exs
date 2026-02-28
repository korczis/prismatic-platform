defmodule PrismaticApi.Monitoring.HealthCheckerTest do
  use ExUnit.Case, async: false

  alias PrismaticApi.Monitoring.HealthChecker

  describe "liveness/0" do
    test "returns true when service is alive" do
      assert HealthChecker.liveness()
    end
  end

  describe "readiness/0" do
    test "returns boolean indicating readiness" do
      result = HealthChecker.readiness()
      assert is_boolean(result)
    end
  end

  describe "status/0" do
    test "returns status map" do
      status = HealthChecker.status()

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :checks)
    end
  end

  describe "overall_status/0" do
    test "returns health status atom" do
      status = HealthChecker.overall_status()
      assert status in [:healthy, :degraded, :unhealthy, :unknown]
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

      # Should have at least some checks
      assert map_size(checks) > 0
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

      assert :ok = HealthChecker.register_check(:custom_test, custom_check)
    end
  end
end
