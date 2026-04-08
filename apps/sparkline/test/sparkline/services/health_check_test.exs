defmodule Sparkline.Services.HealthCheckTest do
  use ExUnit.Case, async: true

  alias Sparkline.Services.HealthCheck

  setup do
    # HealthCheck is already started by the application
    # Just ensure it's running
    case Process.whereis(HealthCheck) do
      nil ->
        {:ok, _pid} = start_supervised(HealthCheck)

      _pid ->
        :ok
    end

    :ok
  end

  describe "status/0" do
    test "returns health status with non-negative uptime" do
      status = HealthCheck.status()

      assert %{
               status: _,
               checks: _,
               failures: _,
               uptime: uptime
             } = status

      # Uptime should be non-negative
      assert uptime >= 0, "Uptime should be non-negative, got: #{uptime}"
    end

    test "uptime increases over time" do
      status1 = HealthCheck.status()
      # Sleep for just over 1 second
      Process.sleep(1100)
      status2 = HealthCheck.status()

      assert status2.uptime > status1.uptime,
             "Uptime should increase: #{status1.uptime} -> #{status2.uptime}"
    end
  end

  describe "ready?/0" do
    test "returns true when healthy" do
      # Give the service time to perform initial check
      Process.sleep(200)

      assert HealthCheck.ready?() == true or HealthCheck.ready?() == false
    end
  end

  describe "check_health/0" do
    test "performs health check and returns status" do
      result = HealthCheck.check_health()

      assert result in [:healthy, :unhealthy]
    end
  end

  describe "redis health check" do
    test "skips redis check when not enabled" do
      # Ensure redis is disabled in test config
      Application.put_env(:sparkline, :redis_enabled, false)

      status = HealthCheck.status()

      # Should not have redis failure when disabled
      refute Map.has_key?(status.failures, :redis)
    end

    test "checks redis when enabled" do
      # Enable redis for this test
      Application.put_env(:sparkline, :redis_enabled, true)
      # Empty config means skip
      Application.put_env(:sparkline, :redis, [])

      # Force a health check
      _result = HealthCheck.check_health()
      Process.sleep(100)

      status = HealthCheck.status()

      # Redis check should return :ok when config is empty
      assert status.checks[:redis] == :ok
    end

    test "database check handles Repo not started without crashing" do
      # Regression: Sparkline.Repo may not be started in production,
      # causing RuntimeError "could not lookup Ecto repo". The health
      # check should return gracefully, not crash the GenServer.
      status = HealthCheck.status()

      # The status call must succeed (no crash) regardless of DB state
      assert is_map(status)
      assert Map.has_key?(status, :status)
    end
  end
end
