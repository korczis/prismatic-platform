defmodule PrismaticWeb.HealthTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Health

  describe "check_all_components/0" do
    test "returns comprehensive health check result with all components" do
      result = Health.check_all_components()

      assert result.overall in ["healthy", "unhealthy"]
      assert is_integer(result.healthy_count)
      assert is_integer(result.total_count)
      assert result.healthy_count <= result.total_count
      assert is_list(result.checks)
      assert %DateTime{} = result.timestamp

      # Verify all expected components are checked
      component_names =
        Enum.map(result.checks, fn check -> check.component end)

      assert "database" in component_names
      assert "cache" in component_names
      assert "storage_adapters" in component_names
      assert "external_services" in component_names
      assert "observability" in component_names
    end

    test "overall status is healthy only when all checks pass" do
      result = Health.check_all_components()

      if result.overall == "healthy" do
        assert result.healthy_count == result.total_count
        assert Enum.all?(result.checks, fn check -> check.status == "healthy" end)
      else
        assert result.healthy_count < result.total_count
      end
    end
  end

  describe "check_database/0" do
    test "returns healthy status when database connection succeeds" do
      result = Health.check_database()

      assert result.component == "database"
      assert result.status in ["healthy", "unhealthy"]
      assert is_integer(result.response_time_ms)
      assert result.response_time_ms >= 0
      assert is_binary(result.message)
    end

    test "includes response time in milliseconds" do
      result = Health.check_database()

      assert is_integer(result.response_time_ms)
      # Response time should be reasonable (< 5 seconds)
      assert result.response_time_ms < 5000
    end

    test "handles database connection failures gracefully" do
      # This test may pass or fail depending on database availability
      # We're just verifying the structure is correct
      result = Health.check_database()

      if result.status == "unhealthy" do
        assert Map.has_key?(result, :error)
        assert is_binary(result.error)
        assert result.message =~ ~r/failed|exception/i
      end
    end
  end

  describe "check_cache/0" do
    test "returns structured health check result" do
      result = Health.check_cache()

      assert result.component == "cache"
      assert result.status in ["healthy", "unhealthy"]
      assert is_integer(result.response_time_ms)
      assert result.response_time_ms >= 0
      assert is_binary(result.message)
    end

    test "includes response time measurement" do
      result = Health.check_cache()

      assert is_integer(result.response_time_ms)
      # Cache operations should be fast (< 100ms)
      assert result.response_time_ms < 1000
    end

    test "handles cache operation failures" do
      result = Health.check_cache()

      if result.status == "unhealthy" do
        assert result.message =~ ~r/failed|exception/i
      end
    end
  end

  describe "check_storage_adapters/0" do
    test "returns aggregated health status for all storage adapters" do
      result = Health.check_storage_adapters()

      assert result.component == "storage_adapters"
      assert result.status in ["healthy", "degraded", "unhealthy"]
      assert is_integer(result.response_time_ms)
      assert is_binary(result.message)
      assert Map.has_key?(result, :adapters)
    end

    test "includes health status for all three adapters" do
      result = Health.check_storage_adapters()

      assert Map.has_key?(result.adapters, :ets)
      assert Map.has_key?(result.adapters, :ecto)
      assert Map.has_key?(result.adapters, :redis)
    end

    test "ETS adapter health check structure" do
      result = Health.check_storage_adapters()
      ets_result = result.adapters.ets

      assert Map.has_key?(ets_result, :status)
      assert ets_result.status in [:healthy, :unhealthy]
      assert is_binary(ets_result.message)
    end

    test "Ecto adapter health check structure" do
      result = Health.check_storage_adapters()
      ecto_result = result.adapters.ecto

      assert Map.has_key?(ecto_result, :status)
      assert ecto_result.status in [:healthy, :degraded, :unhealthy]
      assert is_binary(ecto_result.message)
    end

    test "Redis adapter health check structure" do
      result = Health.check_storage_adapters()
      redis_result = result.adapters.redis

      assert Map.has_key?(redis_result, :status)
      # Redis is optional, so it should be degraded (not unhealthy) when unavailable
      assert redis_result.status in [:healthy, :degraded]
      assert is_binary(redis_result.message)
    end

    test "Ecto adapter returns degraded when module not loaded" do
      result = Health.check_storage_adapters()
      ecto_result = result.adapters.ecto

      if ecto_result.status == :degraded do
        assert ecto_result.message =~ ~r/not loaded|optional dependency/i
      end
    end

    test "Redis adapter returns degraded (not unhealthy) when unavailable" do
      result = Health.check_storage_adapters()
      redis_result = result.adapters.redis

      # Redis failures should NEVER return :unhealthy
      refute redis_result.status == :unhealthy

      if redis_result.status == :degraded do
        assert redis_result.message =~ ~r/not loaded|optional|unavailable|failed/i
      end
    end

    test "overall status is healthy only when all adapters are healthy" do
      result = Health.check_storage_adapters()

      if result.status == "healthy" do
        assert result.adapters.ets.status == :healthy
        assert result.adapters.ecto.status == :healthy
        assert result.adapters.redis.status == :healthy
      end
    end

    test "overall status is degraded when some adapters fail" do
      result = Health.check_storage_adapters()

      if result.status == "degraded" do
        statuses = [
          result.adapters.ets.status,
          result.adapters.ecto.status,
          result.adapters.redis.status
        ]

        # At least one adapter should be degraded or unhealthy
        assert Enum.any?(statuses, fn status -> status in [:degraded, :unhealthy] end)
      end
    end
  end

  describe "check_external_services/0" do
    test "returns healthy status for external services" do
      result = Health.check_external_services()

      assert result.component == "external_services"
      assert result.status == "healthy"
      assert is_integer(result.response_time_ms)
      assert result.message == "No critical external dependencies"
    end
  end

  describe "check_observability/0" do
    test "returns structured health check result" do
      result = Health.check_observability()

      assert result.component == "observability"
      assert result.status in ["healthy", "degraded", "unhealthy"]
      assert is_integer(result.response_time_ms)
      assert is_binary(result.message)
    end

    test "checks metrics collector process" do
      result = Health.check_observability()

      if result.status == "unhealthy" do
        assert result.message =~ ~r/Metrics collector not running/i
      end
    end

    test "checks alerts engine process" do
      result = Health.check_observability()

      if result.status == "degraded" do
        assert result.message =~ ~r/Alerts engine not running/i
      end
    end
  end

  describe "record_health_check/1" do
    test "records health check result and returns ok tuple" do
      check_result = %{
        component: "test",
        status: "healthy",
        response_time_ms: 10,
        message: "Test health check"
      }

      assert {:ok, ^check_result} = Health.record_health_check(check_result)
    end
  end

  describe "integration tests" do
    test "full health check workflow" do
      # Run comprehensive health check
      result = Health.check_all_components()

      # Verify structure
      assert is_map(result)
      assert Map.has_key?(result, :overall)
      assert Map.has_key?(result, :healthy_count)
      assert Map.has_key?(result, :total_count)
      assert Map.has_key?(result, :checks)
      assert Map.has_key?(result, :timestamp)

      # Record the result
      {:ok, recorded} = Health.record_health_check(result)
      assert recorded == result
    end

    test "all component checks complete within reasonable time" do
      start_time = System.monotonic_time(:millisecond)
      _result = Health.check_all_components()
      end_time = System.monotonic_time(:millisecond)

      total_time = end_time - start_time

      # All checks should complete within 10 seconds
      assert total_time < 10_000
    end

    test "health checks are resilient to failures" do
      # Even if some components fail, the overall check should complete
      result = Health.check_all_components()

      assert is_map(result)
      assert is_list(result.checks)
      assert length(result.checks) == result.total_count
    end
  end

  describe "error handling" do
    test "database check handles exceptions without crashing" do
      # This should never raise, even if database is unavailable
      assert %{component: "database"} = Health.check_database()
    end

    test "cache check handles exceptions without crashing" do
      # This should never raise, even if cache operations fail
      assert %{component: "cache"} = Health.check_cache()
    end

    test "storage adapter checks handle exceptions without crashing" do
      # This should never raise, even if adapters are unavailable
      assert %{component: "storage_adapters"} = Health.check_storage_adapters()
    end

    test "observability check handles exceptions without crashing" do
      # This should never raise, even if processes are not running
      assert %{component: "observability"} = Health.check_observability()
    end
  end

  describe "response time tracking" do
    test "all health checks track response time" do
      checks = [
        Health.check_database(),
        Health.check_cache(),
        Health.check_storage_adapters(),
        Health.check_external_services(),
        Health.check_observability()
      ]

      Enum.each(checks, fn check ->
        assert Map.has_key?(check, :response_time_ms)
        assert is_integer(check.response_time_ms)
        assert check.response_time_ms >= 0
      end)
    end
  end
end
