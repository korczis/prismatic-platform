defmodule PrismaticWeb.Plugs.HealthCheckTest do
  @moduledoc """
  Comprehensive tests for the health check plug with memory calculation fixes.

  REGRESSION PREVENTION: These tests prevent future failures of health checks
  by validating memory calculation accuracy across different deployment environments.
  """

  use ExUnit.Case, async: false
  use Plug.Test

  import Mock

  alias Ecto.Adapters.SQL
  alias PrismaticWeb.Plugs.HealthCheck

  describe "Memory detection system" do
    test "detects MEMORY_LIMIT_MB environment variable (Fly.io style)" do
      original_value = System.get_env("MEMORY_LIMIT_MB")
      System.put_env("MEMORY_LIMIT_MB", "2048")

      try do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        assert conn.status == 200
        response = Jason.decode!(conn.resp_body)

        memory_check = response["checks"]["memory"]
        assert memory_check["system_total_mb"] == 2048
        assert memory_check["detection_method"] == "MEMORY_LIMIT_MB"
        assert is_number(memory_check["usage_percent"])
      after
        if original_value do
          System.put_env("MEMORY_LIMIT_MB", original_value)
        else
          System.delete_env("MEMORY_LIMIT_MB")
        end
      end
    end

    test "detects MAX_MEMORY_MB environment variable (alternative)" do
      original_limit = System.get_env("MEMORY_LIMIT_MB")
      original_max = System.get_env("MAX_MEMORY_MB")

      # Ensure MEMORY_LIMIT_MB is not set to test fallback to MAX_MEMORY_MB
      System.delete_env("MEMORY_LIMIT_MB")
      System.put_env("MAX_MEMORY_MB", "4096")

      try do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        assert memory_check["system_total_mb"] == 4096
        assert memory_check["detection_method"] == "MAX_MEMORY_MB"
      after
        if original_limit, do: System.put_env("MEMORY_LIMIT_MB", original_limit)
        if original_max, do: System.put_env("MAX_MEMORY_MB", original_max), else: System.delete_env("MAX_MEMORY_MB")
      end
    end

    test "parses /proc/meminfo on Linux systems" do
      # Clear environment variables
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      # Mock /proc/meminfo for 32GB system
      meminfo_content = """
      MemTotal:       33554432 kB
      MemFree:        16777216 kB
      MemAvailable:   25165824 kB
      Buffers:          524288 kB
      Cached:          8388608 kB
      """

      # sysctl is forced to fail so detection falls through to /proc/meminfo even
      # when the test runs on a macOS host (where sysctl would otherwise win).
      with_mocks [
        {System, [:passthrough],
         [
           cmd: fn
             "sysctl", ["-n", "hw.memsize"], _opts -> {"", 1}
             cmd, args, opts -> :meck.passthrough([cmd, args, opts])
           end
         ]},
        {File, [:passthrough],
         [
           exists?: fn "/proc/meminfo" -> true end,
           read: fn "/proc/meminfo" -> {:ok, meminfo_content} end
         ]}
      ] do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # 33554432 KB = 32768 MB
        assert memory_check["system_total_mb"] == 32_768
        assert memory_check["detection_method"] == "proc_meminfo"
      end
    end

    test "uses 8GB fallback when no detection method works" do
      # Clear all environment variables
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      # sysctl reports failure and /proc/meminfo is absent → every method fails.
      # (:os is a sticky Erlang module and cannot be mocked, so we vary the
      # mockable boundaries — System.cmd and File — instead.)
      with_mocks [
        {System, [:passthrough],
         [
           cmd: fn
             "sysctl", ["-n", "hw.memsize"], _opts -> {"", 1}
             cmd, args, opts -> :meck.passthrough([cmd, args, opts])
           end
         ]},
        {File, [:passthrough], [exists?: fn "/proc/meminfo" -> false end]}
      ] do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # 8GB fallback
        assert memory_check["system_total_mb"] == 8192
        assert memory_check["detection_method"] == "fallback_8gb"
      end
    end

    test "handles corrupted /proc/meminfo gracefully" do
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      # Mock corrupted /proc/meminfo
      corrupted_content = "This is not valid meminfo\ngarbage data\n"

      with_mocks [
        {System, [:passthrough],
         [
           cmd: fn
             "sysctl", ["-n", "hw.memsize"], _opts -> {"", 1}
             cmd, args, opts -> :meck.passthrough([cmd, args, opts])
           end
         ]},
        {File, [:passthrough],
         [
           exists?: fn "/proc/meminfo" -> true end,
           read: fn "/proc/meminfo" -> {:ok, corrupted_content} end
         ]}
      ] do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # Should fall back to 8GB when parsing fails
        assert memory_check["system_total_mb"] == 8192
        assert memory_check["detection_method"] == "fallback_8gb"
      end
    end

    test "handles /proc/meminfo read errors gracefully" do
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      with_mocks [
        {System, [:passthrough],
         [
           cmd: fn
             "sysctl", ["-n", "hw.memsize"], _opts -> {"", 1}
             cmd, args, opts -> :meck.passthrough([cmd, args, opts])
           end
         ]},
        {File, [:passthrough],
         [
           exists?: fn "/proc/meminfo" -> true end,
           read: fn "/proc/meminfo" -> {:error, :eacces} end
         ]}
      ] do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # Should fall back when read fails
        assert memory_check["system_total_mb"] == 8192
        assert memory_check["detection_method"] == "fallback_8gb"
      end
    end

    test "handles invalid environment variable values" do
      System.put_env("MEMORY_LIMIT_MB", "not_a_number")

      try do
        # An invalid limit is ignored (falls through to real detection). With
        # sysctl failing and no /proc/meminfo, detection lands on the 8GB fallback.
        with_mocks [
          {System, [:passthrough],
           [
             cmd: fn
               "sysctl", ["-n", "hw.memsize"], _opts -> {"", 1}
               cmd, args, opts -> :meck.passthrough([cmd, args, opts])
             end
           ]},
          {File, [:passthrough], [exists?: fn "/proc/meminfo" -> false end]}
        ] do
          conn = build_conn(:get, "/health")
          conn = HealthCheck.call(conn, [])

          response = Jason.decode!(conn.resp_body)
          memory_check = response["checks"]["memory"]

          # Should fall back when env var is invalid
          assert memory_check["system_total_mb"] == 8192
          assert memory_check["detection_method"] == "fallback_8gb"
        end
      after
        System.delete_env("MEMORY_LIMIT_MB")
      end
    end

    # REGRESSION (2026-05-31): /health returned 503 on macOS dev because system
    # memory detection had no Darwin branch — it fell through to the 8GB fallback,
    # inflating usage_percent past the 80% threshold. The fix adds
    # `sysctl -n hw.memsize` detection. This pins that on macOS sysctl wins and the
    # reported detection_method matches the value actually used.
    # Runs only on Darwin hosts (:os is sticky and cannot be mocked to fake one).
    test "detects physical RAM on macOS via sysctl hw.memsize" do
      if match?({:unix, :darwin}, :os.type()) do
        System.delete_env("MEMORY_LIMIT_MB")
        System.delete_env("MAX_MEMORY_MB")

        # 16 GB in bytes, as `sysctl -n hw.memsize` prints it.
        sixteen_gb = 16 * 1024 * 1024 * 1024

        with_mock System, [:passthrough],
          cmd: fn
            "sysctl", ["-n", "hw.memsize"], _opts -> {"#{sixteen_gb}\n", 0}
            cmd, args, opts -> :meck.passthrough([cmd, args, opts])
          end do
          conn = build_conn(:get, "/health")
          conn = HealthCheck.call(conn, [])

          response = Jason.decode!(conn.resp_body)
          memory_check = response["checks"]["memory"]

          assert memory_check["detection_method"] == "sysctl_hw_memsize"
          assert memory_check["system_total_mb"] == 16 * 1024
        end
      end
    end

    test "falls back to 8GB when sysctl fails and /proc/meminfo is absent" do
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      with_mocks [
        {File, [:passthrough], [exists?: fn "/proc/meminfo" -> false end]},
        {System, [:passthrough],
         [
           cmd: fn
             "sysctl", ["-n", "hw.memsize"], _opts -> {"sysctl: unknown oid\n", 1}
             cmd, args, opts -> :meck.passthrough([cmd, args, opts])
           end
         ]}
      ] do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        assert memory_check["system_total_mb"] == 8192
        assert memory_check["detection_method"] == "fallback_8gb"
      end
    end
  end

  describe "Memory usage percentage calculation" do
    test "calculates percentage correctly with environment variable" do
      # 4GB
      System.put_env("MEMORY_LIMIT_MB", "4096")

      try do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # Validate percentage calculation
        total_mb = memory_check["total_mb"]
        system_total_mb = memory_check["system_total_mb"]
        usage_percent = memory_check["usage_percent"]

        expected_percent = total_mb * 1024 * 1024 / (system_total_mb * 1024 * 1024) * 100
        assert_in_delta usage_percent, expected_percent, 0.1

        # Health status should depend on percentage
        if usage_percent > 80 do
          assert memory_check["healthy"] == false
          assert memory_check["status"] == "high_usage"
        else
          assert memory_check["healthy"] == true
          assert memory_check["status"] == "ok"
        end
      after
        System.delete_env("MEMORY_LIMIT_MB")
      end
    end

    test "memory health status changes based on usage threshold" do
      # Test with very low memory limit to trigger high usage warning
      # 256MB - likely to trigger warning
      System.put_env("MEMORY_LIMIT_MB", "256")

      try do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        memory_check = response["checks"]["memory"]

        # With such a low limit, usage will likely exceed 80%
        if memory_check["usage_percent"] > 80 do
          assert memory_check["healthy"] == false
          assert memory_check["status"] == "high_usage"
        end
      after
        System.delete_env("MEMORY_LIMIT_MB")
      end
    end
  end

  describe "Health endpoint responses" do
    test "/health endpoint returns comprehensive health status" do
      conn = build_conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]

      response = Jason.decode!(conn.resp_body)

      # Validate top-level structure
      assert is_boolean(response["healthy"])
      assert response["status"] in ["healthy", "unhealthy"]
      assert is_binary(response["timestamp"])
      assert is_binary(response["version"])
      assert is_map(response["checks"])
      assert is_map(response["uptime"])

      # Validate checks structure
      checks = response["checks"]
      assert Map.has_key?(checks, "database")
      assert Map.has_key?(checks, "memory")
      assert Map.has_key?(checks, "disk")
      assert Map.has_key?(checks, "performance")

      # Validate memory check has all required fields
      memory_check = checks["memory"]
      required_fields = ~w[healthy status total_mb process_mb system_mb system_total_mb usage_percent detection_method]

      for field <- required_fields do
        assert Map.has_key?(memory_check, field), "Missing field: #{field}"
      end

      # Validate field types
      assert is_boolean(memory_check["healthy"])
      assert is_binary(memory_check["status"])
      assert is_number(memory_check["total_mb"])
      assert is_number(memory_check["usage_percent"])

      assert memory_check["detection_method"] in [
               "MEMORY_LIMIT_MB",
               "MAX_MEMORY_MB",
               "sysctl_hw_memsize",
               "proc_meminfo",
               "fallback_8gb"
             ]
    end

    test "/health/ready endpoint returns readiness status" do
      conn = build_conn(:get, "/health/ready")
      conn = HealthCheck.call(conn, [])

      assert conn.status in [200, 503]

      response = Jason.decode!(conn.resp_body)

      # Validate readiness structure
      assert is_boolean(response["healthy"])
      assert response["status"] in ["ready", "not_ready"]
      assert is_binary(response["timestamp"])
      assert is_map(response["checks"])

      # Only database and memory checks for readiness
      checks = response["checks"]
      assert checks |> Map.keys() |> Enum.sort() == ["database", "memory"]
      assert is_boolean(checks["database"])
      assert is_boolean(checks["memory"])
    end

    test "/health/live endpoint returns liveness status" do
      conn = build_conn(:get, "/health/live")
      conn = HealthCheck.call(conn, [])

      # Liveness should always return 200 when app is responsive
      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      assert response["healthy"] == true
      assert response["status"] == "alive"
      assert is_binary(response["timestamp"])
      assert is_map(response["uptime"])

      # Liveness should not include detailed checks
      refute Map.has_key?(response, "checks")
    end

    test "/health/deep endpoint returns comprehensive analysis" do
      conn = build_conn(:get, "/health/deep")
      conn = HealthCheck.call(conn, [])

      assert conn.status in [200, 503]

      response = Jason.decode!(conn.resp_body)

      # Validate deep health structure
      assert is_boolean(response["healthy"])
      assert response["status"] in ["healthy", "degraded"]
      assert is_number(response["check_duration_ms"])
      assert is_number(response["score"])
      assert response["score"] >= 0 and response["score"] <= 100
      assert is_map(response["checks"])

      # Validate all checks are present in deep mode
      checks = response["checks"]
      expected_checks = ["database", "memory", "disk", "performance", "external_services", "telemetry"]
      actual_checks = checks |> Map.keys() |> Enum.sort()
      assert MapSet.new(actual_checks) == MapSet.new(expected_checks)

      # Each check should have a healthy flag
      for {_name, check} <- checks do
        assert is_boolean(check["healthy"])
      end
    end

    test "non-health paths are passed through unchanged" do
      conn = build_conn(:get, "/some-other-path")
      result_conn = HealthCheck.call(conn, [])

      # Should be unchanged (not halted)
      assert result_conn == conn
      refute result_conn.halted
    end
  end

  describe "Database health check" do
    test "reports healthy when database is accessible" do
      # Assuming normal database connection works
      conn = build_conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)
      database_check = response["checks"]["database"]

      # Should be healthy if database is accessible
      assert is_boolean(database_check["healthy"])
      assert database_check["status"] in ["connected", "disconnected", "error"]

      if database_check["healthy"] do
        assert database_check["status"] == "connected"
        assert is_number(database_check["response_time"])
      end
    end

    test "reports unhealthy when database query fails" do
      with_mock SQL, query: fn _, _, _ -> {:error, :connection_error} end do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        database_check = response["checks"]["database"]

        assert database_check["healthy"] == false
        assert database_check["status"] == "disconnected"
        assert is_binary(database_check["error"])

        # Overall health should be affected
        assert response["healthy"] == false
      end
    end

    test "reports unhealthy when database query raises exception" do
      with_mock SQL, query: fn _, _, _ -> raise "database error" end do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        database_check = response["checks"]["database"]

        assert database_check["healthy"] == false
        assert database_check["status"] == "error"
        assert is_binary(database_check["error"])
      end
    end
  end

  describe "Readiness vs liveness behavior" do
    test "readiness fails when database is down but liveness succeeds" do
      with_mock SQL, query: fn _, _, _ -> {:error, :timeout} end do
        # Readiness should fail
        ready_conn = build_conn(:get, "/health/ready")
        ready_conn = HealthCheck.call(ready_conn, [])

        assert ready_conn.status == 503
        ready_response = Jason.decode!(ready_conn.resp_body)
        assert ready_response["healthy"] == false
        assert ready_response["status"] == "not_ready"

        # Liveness should still succeed (app is responsive)
        live_conn = build_conn(:get, "/health/live")
        live_conn = HealthCheck.call(live_conn, [])

        assert live_conn.status == 200
        live_response = Jason.decode!(live_conn.resp_body)
        assert live_response["healthy"] == true
        assert live_response["status"] == "alive"
      end
    end

    test "readiness fails when memory usage is too high" do
      # Very low limit
      System.put_env("MEMORY_LIMIT_MB", "128")

      try do
        ready_conn = build_conn(:get, "/health/ready")
        ready_conn = HealthCheck.call(ready_conn, [])

        ready_response = Jason.decode!(ready_conn.resp_body)

        # If memory usage exceeds threshold, readiness should fail
        if not ready_response["checks"]["memory"] do
          assert ready_conn.status == 503
          assert ready_response["healthy"] == false
          assert ready_response["status"] == "not_ready"
        end
      after
        System.delete_env("MEMORY_LIMIT_MB")
      end
    end
  end

  describe "Performance and load testing" do
    test "health check completes quickly under normal conditions" do
      start_time = System.monotonic_time(:millisecond)

      conn = build_conn(:get, "/health/ready")
      HealthCheck.call(conn, [])

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Health check should complete in under 100ms for readiness
      assert duration < 100
    end

    test "concurrent health checks work correctly" do
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            conn = build_conn(:get, "/health/ready")
            result_conn = HealthCheck.call(conn, [])
            {result_conn.status, Jason.decode!(result_conn.resp_body)}
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should complete and return valid responses
      for {status, response} <- results do
        assert status in [200, 503]
        assert is_boolean(response["healthy"])
        assert response["status"] in ["ready", "not_ready"]
      end
    end

    test "deep health check includes duration measurement" do
      conn = build_conn(:get, "/health/deep")
      conn = HealthCheck.call(conn, [])

      response = Jason.decode!(conn.resp_body)

      assert is_number(response["check_duration_ms"])
      assert response["check_duration_ms"] > 0
      # Should complete in under 5s
      assert response["check_duration_ms"] < 5000
    end
  end

  describe "Edge cases and error handling" do
    test "handles missing environment variables gracefully" do
      original_env = System.get_env()

      # Clear relevant environment variables
      System.delete_env("MEMORY_LIMIT_MB")
      System.delete_env("MAX_MEMORY_MB")

      try do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        # Should not crash, should use fallback
        assert conn.status == 200
        response = Jason.decode!(conn.resp_body)

        memory_check = response["checks"]["memory"]
        assert memory_check["detection_method"] in ["proc_meminfo", "fallback_8gb"]
      after
        # Restore environment (if needed)
        for {key, value} <- original_env do
          System.put_env(key, value)
        end
      end
    end

    test "handles disk space check failure gracefully" do
      # Mock system command failure
      with_mock System, [:passthrough], cmd: fn "df", _ -> raise "command not found" end do
        conn = build_conn(:get, "/health")
        conn = HealthCheck.call(conn, [])

        response = Jason.decode!(conn.resp_body)
        disk_check = response["checks"]["disk"]

        # Should not crash the entire health check
        assert is_map(disk_check)
        assert is_boolean(disk_check["healthy"])

        if not disk_check["healthy"] do
          assert disk_check["status"] == "unknown"
          assert is_binary(disk_check["error"])
        end
      end
    end

    test "validates JSON response format" do
      conn = build_conn(:get, "/health")
      conn = HealthCheck.call(conn, [])

      # Should produce valid JSON
      assert {:ok, _} = Jason.decode(conn.resp_body)

      response = Jason.decode!(conn.resp_body)

      # Response should be a map with string keys
      assert is_map(response)

      for key <- Map.keys(response) do
        assert is_binary(key)
      end
    end
  end

  describe "Cross-platform compatibility" do
    # :os is a sticky Erlang module and cannot be mocked (raises
    # {:module_is_sticky, :os}), so this verifies the readiness check works on
    # the real host OS rather than faking several. Per-OS detection branches are
    # covered by the sysctl / proc_meminfo / fallback tests above.
    test "readiness check works on the host operating system" do
      conn = build_conn(:get, "/health/ready")
      conn = HealthCheck.call(conn, [])

      assert conn.status in [200, 503]
      response = Jason.decode!(conn.resp_body)
      assert is_boolean(response["healthy"])
    end
  end

  # Helper function to build test connection
  defp build_conn(method, path) do
    method
    |> conn(path)
    |> put_req_header("content-type", "application/json")
  end
end
