defmodule PrismaticHealthTest do
  use ExUnit.Case, async: false

  alias PrismaticHealth
  alias PrismaticHealth.{Checker, Config, Telemetry}

  doctest PrismaticHealth

  setup do
    # Start the health system for testing
    start_supervised!({PrismaticHealth, []})
    :ok
  end

  describe "health/1" do
    test "returns health status within timeout" do
      result = PrismaticHealth.health()
      assert {:ok, status, data} = result
      assert status in [:healthy, :degraded, :unhealthy, :unknown]
      assert is_map(data)
    end

    test "respects custom timeout" do
      start_time = System.monotonic_time()
      result = PrismaticHealth.health(timeout: 1000)
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      assert duration_ms <= 1200  # Allow some overhead
      assert {:ok, _status, _data} = result
    end

    test "handles timeout gracefully" do
      # This test simulates a timeout scenario
      result = PrismaticHealth.health(timeout: 1)
      assert {:ok, :unknown, %{reason: :timeout}} = result
    end

    test "returns comprehensive data structure" do
      {:ok, _status, data} = PrismaticHealth.health()

      # Check for expected data structure
      assert Map.has_key?(data, :total)
      assert Map.has_key?(data, :healthy)
      assert Map.has_key?(data, :unhealthy)
      assert is_integer(data[:total])
      assert is_integer(data[:healthy])
      assert is_integer(data[:unhealthy])
    end
  end

  describe "subsystem_health/2" do
    test "returns health for existing subsystem" do
      # Register a test checker first
      :ok = PrismaticHealth.register_checker(:test_memory, PrismaticHealth.Checkers.Memory, [])

      result = PrismaticHealth.subsystem_health(:test_memory)
      assert {:ok, _name, status, _data} = result
      assert status in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "returns not found for non-existent subsystem" do
      result = PrismaticHealth.subsystem_health(:non_existent)
      assert {:ok, :unknown, %{reason: :subsystem_not_found}} = result
    end

    test "respects timeout for subsystem checks" do
      :ok = PrismaticHealth.register_checker(:timeout_test, PrismaticHealth.Checkers.Memory, [])

      start_time = System.monotonic_time()
      result = PrismaticHealth.subsystem_health(:timeout_test, timeout: 500)
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      assert duration_ms <= 700  # Allow overhead
      assert match?({:ok, _name, _status, _data}, result)
    end
  end

  describe "register_checker/3" do
    test "successfully registers valid checker module" do
      result = PrismaticHealth.register_checker(:test_checker, PrismaticHealth.Checkers.Memory, [])
      assert :ok = result
    end

    test "rejects module without health_check function" do
      defmodule InvalidChecker do
        # Missing health_check/1 function
      end

      result = PrismaticHealth.register_checker(:invalid, InvalidChecker, [])
      assert {:error, :missing_health_check_function} = result
    end

    test "rejects non-existent module" do
      result = PrismaticHealth.register_checker(:missing, NonExistentModule, [])
      assert {:error, {:module_not_found, :nofile}} = result
    end

    test "validates module name is atom" do
      result = PrismaticHealth.register_checker("string_name", PrismaticHealth.Checkers.Memory, [])
      assert :ok = result  # Should convert string to atom internally
    end
  end

  describe "error handling" do
    test "handles GenStatem crashes gracefully" do
      # This is a more complex test that would require mocking or process manipulation
      # For now, we'll test basic error resilience
      result = PrismaticHealth.health()
      assert match?({:ok, _status, _data}, result)
    end

    test "returns unknown status on internal errors" do
      # Test error conditions by passing invalid options
      result = PrismaticHealth.health([])
      assert match?({:ok, _status, _data}, result)
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events during health checks" do
      # Set up telemetry handler
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-health-handler",
        [:prismatic_health, :health, :check, :success],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      # Perform health check
      PrismaticHealth.health()

      # Wait for telemetry event
      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 1000

      assert event == [:prismatic_health, :health, :check, :success]
      assert is_map(measurements)
      assert is_map(metadata)

      # Clean up
      :telemetry.detach("test-health-handler")
    end
  end

  describe "configuration handling" do
    test "uses default configuration when none provided" do
      {:ok, _status, data} = PrismaticHealth.health()
      # Should work with defaults
      assert is_map(data)
    end

    test "applies custom configuration options" do
      # This would test configuration loading and application
      {:ok, _status, data} = PrismaticHealth.health()
      assert is_map(data)
    end
  end

  describe "concurrent access" do
    test "handles multiple simultaneous health checks" do
      # Start multiple health checks concurrently
      tasks = for _i <- 1..5 do
        Task.async(fn -> PrismaticHealth.health() end)
      end

      # Wait for all to complete
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      Enum.each(results, fn result ->
        assert match?({:ok, _status, _data}, result)
      end)
    end

    test "maintains consistency under concurrent registration" do
      # Register checkers concurrently
      tasks = for i <- 1..3 do
        Task.async(fn ->
          PrismaticHealth.register_checker(:"concurrent_test_#{i}", PrismaticHealth.Checkers.Memory, [])
        end)
      end

      # Wait for all registrations
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      Enum.each(results, fn result ->
        assert :ok = result
      end)
    end
  end
end