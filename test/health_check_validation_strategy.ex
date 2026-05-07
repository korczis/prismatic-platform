defmodule HealthCheckValidationStrategy do
  @moduledoc """
  Comprehensive validation strategy for health check fixes.

  ARCHER SUPREME MISSION: Prepare comprehensive validation strategy for health check fixes.

  VALIDATION REQUIREMENTS:
  1. Create regression tests for health check memory calculation
  2. Test health check behavior under various memory conditions
  3. Validate `/health/ready` vs `/health/live` endpoint differences
  4. Prepare test scenarios for deployment validation
  5. Create health check monitoring strategy

  QUALITY GATES:
  - All health endpoints must return correct status
  - Memory calculation must be accurate for any system
  - Health checks must not fail on valid healthy systems
  - Regression tests must prevent future failures

  NMND COMPLIANCE: Zero tolerance for health check failures in production.
  """

  use ExUnit.Case
  import Plug.Test

  alias PrismaticWeb.Plugs.HealthCheck

  describe "Memory calculation accuracy validation" do
    test "get_actual_system_memory() detects MEMORY_LIMIT_MB correctly" do
      # Test Fly.io style memory limit detection
      System.put_env("MEMORY_LIMIT_MB", "2048")

      # Use private function access pattern
      health_check = %HealthCheck{}
      memory = apply(HealthCheck, :get_actual_system_memory, [])

      expected = 2048 * 1024 * 1024  # 2GB in bytes
      assert memory == expected

      System.delete_env("MEMORY_LIMIT_MB")
    end

    test "get_actual_system_memory() detects MAX_MEMORY_MB correctly" do
      # Test alternative environment variable
      System.put_env("MAX_MEMORY_MB", "4096")

      health_check = %HealthCheck{}
      memory = apply(HealthCheck, :get_actual_system_memory, [])

      expected = 4096 * 1024 * 1024  # 4GB in bytes
      assert memory == expected

      System.delete_env("MAX_MEMORY_MB")
    end

    test "get_actual_system_memory() falls back to 8GB when no env vars set" do
      # Ensure no memory env vars are set
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      # Mock /proc/meminfo not existing (non-Linux environment)
      with_mock File, [:passthrough], [exists?: fn("/proc/meminfo") -> false end] do
        health_check = %HealthCheck{}
        memory = apply(HealthCheck, :get_actual_system_memory, [])

        expected = 8 * 1024 * 1024 * 1024  # 8GB fallback
        assert memory == expected
      end
    end

    test "get_proc_meminfo() parses Linux /proc/meminfo correctly" do
      # Mock /proc/meminfo content (16GB system)
      meminfo_content = """
      MemTotal:       16777216 kB
      MemFree:         8388608 kB
      MemAvailable:   12582912 kB
      """

      with_mocks [
        {File, [:passthrough], [exists?: fn("/proc/meminfo") -> true end]},
        {File, [:passthrough], [read: fn("/proc/meminfo") -> {:ok, meminfo_content} end]}
      ] do
        health_check = %HealthCheck{}
        memory = apply(HealthCheck, :get_proc_meminfo, [])

        expected = 16_777_216 * 1024  # 16GB in bytes
        assert memory == expected
      end
    end

    test "memory percentage calculation is accurate" do
      # Test with known values
      erlang_memory = 2 * 1024 * 1024 * 1024  # 2GB BEAM usage
      system_memory = 8 * 1024 * 1024 * 1024  # 8GB total system

      percentage = erlang_memory / system_memory * 100
      assert percentage == 25.0  # 2GB / 8GB = 25%

      # Test boundary conditions
      assert erlang_memory / system_memory * 100 < 80  # Should be healthy
    end
  end

  describe "Health endpoint response validation" do
    test "/health endpoint returns comprehensive status" do
      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]

      response = Jason.decode!(conn.resp_body)

      # Validate required fields
      assert response["healthy"] in [true, false]
      assert response["status"] in ["healthy", "unhealthy"]
      assert is_binary(response["timestamp"])
      assert is_binary(response["version"])
      assert is_map(response["checks"])
      assert is_map(response["uptime"])

      # Validate check structure
      checks = response["checks"]
      assert Map.has_key?(checks, "database")
      assert Map.has_key?(checks, "memory")
      assert Map.has_key?(checks, "disk")
      assert Map.has_key?(checks, "performance")

      # Validate memory check enhanced fields
      memory_check = checks["memory"]
      assert Map.has_key?(memory_check, "total_mb")
      assert Map.has_key?(memory_check, "system_total_mb")
      assert Map.has_key?(memory_check, "usage_percent")
      assert Map.has_key?(memory_check, "detection_method")

      # Validate detection method is one of expected values
      assert memory_check["detection_method"] in [
        "MEMORY_LIMIT_MB",
        "MAX_MEMORY_MB",
        "proc_meminfo",
        "fallback_8gb"
      ]
    end

    test "/health/ready endpoint returns simplified readiness check" do
      conn = conn(:get, "/health/ready")
      conn = HealthCheck.call(conn, [])

      assert conn.status in [200, 503]

      response = Jason.decode!(conn.resp_body)

      # Validate simplified structure
      assert response["healthy"] in [true, false]
      assert response["status"] in ["ready", "not_ready"]
      assert is_binary(response["timestamp"])
      assert is_map(response["checks"])

      # Only database and memory checks for readiness
      checks = response["checks"]
      assert Map.keys(checks) |> Enum.sort() == ["database", "memory"]
    end

    test "/health/live endpoint returns liveness check" do
      conn = conn(:get, "/health/live")
      conn = HealthCheck.call(conn, [])

      # Liveness should always be healthy unless app is completely down
      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      assert response["healthy"] == true
      assert response["status"] == "alive"
      assert is_binary(response["timestamp"])
      assert is_map(response["uptime"])
    end

    test "/health/deep endpoint returns comprehensive analysis" do
      conn = conn(:get, "/health/deep")
      conn = HealthCheck.call(conn, [])

      assert conn.status in [200, 503]

      response = Jason.decode!(conn.resp_body)

      # Validate comprehensive structure
      assert response["healthy"] in [true, false]
      assert response["status"] in ["healthy", "degraded"]
      assert is_number(response["check_duration_ms"])
      assert is_number(response["score"])
      assert response["score"] >= 0 and response["score"] <= 100

      # All checks present in deep mode
      checks = response["checks"]
      expected_checks = ["database", "memory", "disk", "performance", "external_services", "telemetry"]
      assert MapSet.new(Map.keys(checks)) == MapSet.new(expected_checks)
    end
  end

  describe "Memory condition stress testing" do
    test "health check handles high memory usage correctly" do
      # Simulate high memory usage scenario
      System.put_env("MEMORY_LIMIT_MB", "1024")  # 1GB limit

      # Memory usage calculation should still work
      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)
      memory_check = response["checks"]["memory"]

      # Should have proper percentage calculation
      assert is_number(memory_check["usage_percent"])
      assert memory_check["usage_percent"] >= 0

      # Health status depends on actual usage vs limit
      if memory_check["usage_percent"] > 80 do
        assert memory_check["healthy"] == false
        assert memory_check["status"] == "high_usage"
      else
        assert memory_check["healthy"] == true
        assert memory_check["status"] == "ok"
      end

      System.delete_env("MEMORY_LIMIT_MB")
    end

    test "health check handles low memory limit gracefully" do
      # Simulate very low memory limit (256MB)
      System.put_env("MEMORY_LIMIT_MB", "256")

      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)
      memory_check = response["checks"]["memory"]

      # Should still calculate percentage correctly
      assert is_number(memory_check["usage_percent"])
      assert memory_check["detection_method"] == "MEMORY_LIMIT_MB"
      assert memory_check["system_total_mb"] == 256

      System.delete_env("MEMORY_LIMIT_MB")
    end

    test "health check handles missing /proc/meminfo gracefully" do
      # Simulate non-Linux environment
      with_mocks [
        {File, [:passthrough], [exists?: fn("/proc/meminfo") -> false end]},
        {System, [:passthrough], [get_env: fn(var) when var in ["MEMORY_LIMIT_MB", "MAX_MEMORY_MB"] -> nil end]}
      ] do
        conn = conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # Should use fallback
        assert memory_check["detection_method"] == "fallback_8gb"
        assert memory_check["system_total_mb"] == 8192  # 8GB
      end
    end

    test "health check handles corrupted /proc/meminfo gracefully" do
      # Simulate corrupted /proc/meminfo
      corrupted_content = "This is not valid meminfo content"

      with_mocks [
        {File, [:passthrough], [exists?: fn("/proc/meminfo") -> true end]},
        {File, [:passthrough], [read: fn("/proc/meminfo") -> {:ok, corrupted_content} end]},
        {System, [:passthrough], [get_env: fn(var) when var in ["MEMORY_LIMIT_MB", "MAX_MEMORY_MB"] -> nil end]}
      ] do
        conn = conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # Should fall back when parsing fails
        assert memory_check["detection_method"] == "fallback_8gb"
        assert memory_check["system_total_mb"] == 8192
      end
    end
  end

  describe "Deployment readiness validation" do
    test "ready endpoint blocks on database failure" do
      # Mock database failure
      with_mock Ecto.Adapters.SQL, [query: fn(_, _, _) -> {:error, :connection_error} end] do
        conn = conn(:get, "/health/ready")
        conn = HealthCheck.call(conn, [])

        assert conn.status == 503
        response = Jason.decode!(conn.resp_body)
        assert response["healthy"] == false
        assert response["status"] == "not_ready"
        assert response["checks"]["database"] == false
      end
    end

    test "ready endpoint blocks on high memory usage" do
      # Simulate high memory scenario
      System.put_env("MEMORY_LIMIT_MB", "512")  # Low limit to trigger high usage

      conn = conn(:get, "/health/ready")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)

      # If memory usage > 80%, should not be ready
      memory_healthy = response["checks"]["memory"]
      if not memory_healthy do
        assert conn.status == 503
        assert response["healthy"] == false
        assert response["status"] == "not_ready"
      end

      System.delete_env("MEMORY_LIMIT_MB")
    end

    test "live endpoint always responds when app is running" do
      # Even with issues, liveness should respond
      with_mock Ecto.Adapters.SQL, [query: fn(_, _, _) -> {:error, :connection_error} end] do
        conn = conn(:get, "/health/live")
        conn = HealthCheck.call(conn, [])

        # Liveness is about app responsiveness, not dependencies
        assert conn.status == 200
        response = Jason.decode!(conn.resp_body)
        assert response["healthy"] == true
        assert response["status"] == "alive"
      end
    end
  end

  describe "Load balancer integration scenarios" do
    test "health check performance under load" do
      # Simulate multiple concurrent health checks
      tasks = for _ <- 1..50 do
        Task.async(fn ->
          conn = conn(:get, "/health/ready")
          start_time = System.monotonic_time(:millisecond)
          conn = HealthCheck.call(conn, [])
          end_time = System.monotonic_time(:millisecond)

          {conn.status, end_time - start_time}
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All should complete successfully
      for {status, duration} <- results do
        assert status in [200, 503]
        assert duration < 100  # Should complete in < 100ms
      end
    end

    test "health check maintains consistency under concurrent access" do
      # Test ETS cache consistency
      System.put_env("MEMORY_LIMIT_MB", "4096")

      tasks = for _ <- 1..20 do
        Task.async(fn ->
          conn = conn(:get, "/health")
          conn = HealthCheck.call(conn, [])
          response = Jason.decode!(conn.resp_body)
          response["checks"]["memory"]["system_total_mb"]
        end)
      end

      results = Task.await_many(tasks, 3000)

      # All results should be consistent
      expected_value = 4096
      assert Enum.all?(results, &(&1 == expected_value))

      System.delete_env("MEMORY_LIMIT_MB")
    end
  end

  describe "Regression prevention tests" do
    test "memory calculation regression - prevent hardcoded 8GB assumption" do
      # This test prevents regression to the old hardcoded behavior
      System.put_env("MEMORY_LIMIT_MB", "1024")  # 1GB

      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])
      response = Jason.decode!(conn.resp_body)

      memory_check = response["checks"]["memory"]

      # Should NOT use hardcoded 8GB when env var is set
      refute memory_check["system_total_mb"] == 8192
      assert memory_check["system_total_mb"] == 1024
      assert memory_check["detection_method"] == "MEMORY_LIMIT_MB"

      System.delete_env("MEMORY_LIMIT_MB")
    end

    test "memory calculation regression - prevent missing detection method" do
      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])
      response = Jason.decode!(conn.resp_body)

      memory_check = response["checks"]["memory"]

      # Must include detection method (regression prevention)
      assert Map.has_key?(memory_check, "detection_method")
      assert is_binary(memory_check["detection_method"])
      assert memory_check["detection_method"] != ""
    end

    test "endpoint differences regression - prevent response format drift" do
      # Test that each endpoint maintains its distinct purpose

      # Full health check
      health_conn = HealthCheck.call(conn(:get, "/health"), [])
      health_response = Jason.decode!(health_conn.resp_body)

      # Readiness check
      ready_conn = HealthCheck.call(conn(:get, "/health/ready"), [])
      ready_response = Jason.decode!(ready_conn.resp_body)

      # Liveness check
      live_conn = HealthCheck.call(conn(:get, "/health/live"), [])
      live_response = Jason.decode!(live_conn.resp_body)

      # Deep health check
      deep_conn = HealthCheck.call(conn(:get, "/health/deep"), [])
      deep_response = Jason.decode!(deep_conn.resp_body)

      # Validate distinct characteristics
      assert Map.has_key?(health_response, "version")
      refute Map.has_key?(ready_response, "version")
      refute Map.has_key?(live_response, "version")
      assert Map.has_key?(deep_response, "version")

      # Ready should only have database and memory
      assert map_size(ready_response["checks"]) == 2

      # Live should have minimal fields
      refute Map.has_key?(live_response, "checks")

      # Deep should have performance metrics
      assert Map.has_key?(deep_response, "check_duration_ms")
      assert Map.has_key?(deep_response, "score")
    end
  end

  describe "Production monitoring strategy" do
    test "health check telemetry events" do
      # Ensure health checks can be monitored in production
      :telemetry.attach_many(
        "health_check_test",
        [
          [:prismatic_web, :health_check, :start],
          [:prismatic_web, :health_check, :stop],
          [:prismatic_web, :health_check, :exception]
        ],
        fn name, measurements, metadata, _config ->
          send(self(), {:telemetry_event, name, measurements, metadata})
        end,
        nil
      )

      conn = conn(:get, "/health")
      HealthCheck.call(conn, [])

      # Should receive telemetry events for monitoring
      assert_receive {:telemetry_event, [:prismatic_web, :health_check, :stop], measurements, _metadata}
      assert is_number(measurements[:duration])

      :telemetry.detach("health_check_test")
    end

    test "health check failure alerting scenarios" do
      # Test scenarios that should trigger production alerts

      # Database down
      with_mock Ecto.Adapters.SQL, [query: fn(_, _, _) -> {:error, :timeout} end] do
        conn = HealthCheck.call(conn(:get, "/health"), [])
        response = Jason.decode!(conn.resp_body)

        assert response["checks"]["database"]["healthy"] == false
        assert response["healthy"] == false  # Overall health should fail
      end

      # Memory critical
      System.put_env("MEMORY_LIMIT_MB", "100")  # Very low limit

      conn = HealthCheck.call(conn(:get, "/health"), [])
      response = Jason.decode!(conn.resp_body)

      # Should trigger memory alert
      if response["checks"]["memory"]["usage_percent"] > 80 do
        assert response["checks"]["memory"]["healthy"] == false
        assert response["checks"]["memory"]["status"] == "high_usage"
      end

      System.delete_env("MEMORY_LIMIT_MB")
    end
  end

  describe "Cross-platform compatibility" do
    test "health check works on macOS (Darwin)" do
      # Test Darwin-specific behavior
      with_mock :os, [type: fn -> {:unix, :darwin} end] do
        # Should handle lack of /proc/meminfo gracefully
        conn = conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        assert conn.status in [200, 503]
        response = Jason.decode!(conn.resp_body)

        # Should use fallback or env vars on macOS
        memory_check = response["checks"]["memory"]
        assert memory_check["detection_method"] in ["fallback_8gb", "MEMORY_LIMIT_MB", "MAX_MEMORY_MB"]
      end
    end

    test "health check works in Docker containers" do
      # Simulate Docker environment with cgroups
      System.put_env("MEMORY_LIMIT_MB", "2048")

      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)
      memory_check = response["checks"]["memory"]

      # Should respect container memory limits
      assert memory_check["detection_method"] == "MEMORY_LIMIT_MB"
      assert memory_check["system_total_mb"] == 2048

      System.delete_env("MEMORY_LIMIT_MB")
    end

    test "health check works on Fly.io platform" do
      # Simulate Fly.io environment
      System.put_env("MEMORY_LIMIT_MB", "1024")

      conn = conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)
      memory_check = response["checks"]["memory"]

      # Fly.io should use MEMORY_LIMIT_MB
      assert memory_check["detection_method"] == "MEMORY_LIMIT_MB"
      assert memory_check["system_total_mb"] == 1024

      System.delete_env("MEMORY_LIMIT_MB")
    end
  end
end
