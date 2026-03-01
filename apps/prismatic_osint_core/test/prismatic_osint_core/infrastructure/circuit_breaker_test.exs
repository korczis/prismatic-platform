defmodule PrismaticOsintCore.Infrastructure.CircuitBreakerTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.CircuitBreaker

  @service_name :test_service
  @opts [
    failure_threshold: 3,
    recovery_timeout: 1_000,
    success_threshold: 2,
    redis_enabled: false
  ]

  setup do
    # Ensure application is started (Registry may already exist)
    {:ok, _} = Application.ensure_all_started(:prismatic_osint_core)

    # Stop any existing circuit breaker first
    try do
      case Registry.lookup(PrismaticOsintCore.CircuitBreakerRegistry, @service_name) do
        [{pid, _}] -> GenServer.stop(pid)
        [] -> :ok
      end
    catch
      _, _ -> :ok
    end

    # Small delay to ensure cleanup
    Process.sleep(50)

    # Start fresh circuit breaker for testing
    {:ok, _pid} = CircuitBreaker.start_link(@service_name, @opts)

    # Reset circuit before each test (uses cast, so add delay)
    CircuitBreaker.reset(@service_name)
    Process.sleep(50)

    on_exit(fn ->
      # Clean up - stop the circuit breaker
      try do
        case Registry.lookup(PrismaticOsintCore.CircuitBreakerRegistry, @service_name) do
          [{pid, _}] -> GenServer.stop(pid)
          [] -> :ok
        end
      catch
        _, _ -> :ok
      end
    end)

    :ok
  end

  describe "initialization" do
    test "starts in closed state" do
      assert {:ok, :closed} = CircuitBreaker.status(@service_name)
    end

    test "has zero failure count initially" do
      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.failure_count == 0
      assert stats.success_count == 0
    end

    test "configuration matches initialization options" do
      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.thresholds.failure == 3
      assert stats.thresholds.success == 2
      assert stats.thresholds.recovery_timeout_ms == 1_000
    end
  end

  describe "successful calls" do
    test "successful call returns result" do
      result =
        CircuitBreaker.call(@service_name, fn ->
          {:ok, :success}
        end)

      assert result == {:ok, :success}
    end

    test "successful call maintains closed state" do
      CircuitBreaker.call(@service_name, fn -> {:ok, :success} end)
      assert {:ok, :closed} = CircuitBreaker.status(@service_name)
    end

    test "multiple successful calls reset failure count" do
      # Cause some failures
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Successful call resets count
      CircuitBreaker.call(@service_name, fn -> {:ok, :success} end)

      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.failure_count == 0
    end
  end

  describe "failed calls" do
    test "failed call increments failure count" do
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.failure_count == 1
    end

    test "circuit opens after threshold failures" do
      # Trigger 3 failures (threshold)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      assert {:ok, :open} = CircuitBreaker.status(@service_name)
    end

    test "open circuit rejects calls immediately" do
      # Open the circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Allow async state propagation (record_failure uses GenServer.cast)
      Process.sleep(50)

      # Verify circuit is open
      assert {:ok, :open} = CircuitBreaker.status(@service_name)

      # Next call should use fallback
      result =
        CircuitBreaker.call(@service_name, fn ->
          # This should NOT execute
          flunk("Function executed when circuit should be open")
        end)

      assert result == {:error, :circuit_open}
    end

    test "open circuit uses fallback handler" do
      # Open the circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Synchronize: GenServer.call forces processing of pending casts
      assert {:ok, :open} = CircuitBreaker.status(@service_name)

      # Call with custom fallback
      result =
        CircuitBreaker.call(
          @service_name,
          fn -> {:ok, :primary} end,
          fallback: fn -> {:ok, :fallback_result} end
        )

      assert result == {:ok, :fallback_result}
    end
  end

  describe "recovery" do
    test "circuit transitions to half-open after recovery timeout" do
      # Open the circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Allow async state propagation
      Process.sleep(150)

      assert {:ok, :open} = CircuitBreaker.status(@service_name)

      # Wait for recovery timeout (1000ms) with small buffer
      # Now using microsecond precision internally, no need for 2000ms buffer
      Process.sleep(1_200)

      # Next call should transition to half-open and execute successfully
      result = CircuitBreaker.call(@service_name, fn -> {:ok, :success} end)
      assert result == {:ok, :success}

      # Allow state transition to complete
      Process.sleep(150)

      # Circuit should now be half-open or closed
      # (half-open if only 1 success with threshold=2, closed if threshold=1 or after 2 successes)
      {:ok, status} = CircuitBreaker.status(@service_name)
      assert status in [:half_open, :closed]
    end

    test "half-open circuit closes after success threshold" do
      # Open the circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Allow state propagation
      Process.sleep(150)

      # Wait for recovery (microsecond precision, no 2000ms buffer needed)
      Process.sleep(1_200)

      # Successful calls to close circuit (threshold = 2)
      CircuitBreaker.call(@service_name, fn -> {:ok, :success} end)
      Process.sleep(100)
      CircuitBreaker.call(@service_name, fn -> {:ok, :success} end)

      # Allow state propagation
      Process.sleep(150)

      assert {:ok, :closed} = CircuitBreaker.status(@service_name)
    end

    test "half-open circuit reopens on failure" do
      # Open the circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Allow state propagation
      Process.sleep(150)

      # Wait for recovery (microsecond precision, no 2000ms buffer needed)
      Process.sleep(1_200)

      # Trigger recovery attempt
      CircuitBreaker.call(@service_name, fn -> {:ok, :success} end)

      # Allow state transition
      Process.sleep(150)

      # Fail during half-open
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Allow state propagation
      Process.sleep(150)

      assert {:ok, :open} = CircuitBreaker.status(@service_name)
    end
  end

  describe "timeout handling" do
    test "timeout treated as failure" do
      result =
        CircuitBreaker.call(
          @service_name,
          fn ->
            Process.sleep(1_000)
            {:ok, :should_timeout}
          end,
          timeout: 100
        )

      assert result == {:error, :timeout}

      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.failure_count == 1
    end

    test "multiple timeouts open circuit" do
      # Trigger timeouts
      CircuitBreaker.call(@service_name, fn -> Process.sleep(1_000) end, timeout: 100)
      CircuitBreaker.call(@service_name, fn -> Process.sleep(1_000) end, timeout: 100)
      CircuitBreaker.call(@service_name, fn -> Process.sleep(1_000) end, timeout: 100)

      assert {:ok, :open} = CircuitBreaker.status(@service_name)
    end
  end

  describe "exception handling" do
    test "exception treated as failure" do
      result =
        CircuitBreaker.call(@service_name, fn ->
          raise "Test exception"
        end)

      assert {:error, _} = result

      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.failure_count == 1
    end

    test "multiple exceptions open circuit" do
      CircuitBreaker.call(@service_name, fn -> raise "Exception 1" end)
      CircuitBreaker.call(@service_name, fn -> raise "Exception 2" end)
      CircuitBreaker.call(@service_name, fn -> raise "Exception 3" end)

      assert {:ok, :open} = CircuitBreaker.status(@service_name)
    end
  end

  describe "reset" do
    test "reset clears failure count" do
      # Cause failures
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      CircuitBreaker.reset(@service_name)

      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.failure_count == 0
    end

    test "reset closes open circuit" do
      # Open circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      CircuitBreaker.reset(@service_name)

      assert {:ok, :closed} = CircuitBreaker.status(@service_name)
    end
  end

  describe "statistics" do
    test "stats include service name" do
      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.service == @service_name
    end

    test "stats include current status" do
      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert stats.status in [:closed, :open, :half_open]
    end

    test "stats include threshold configuration" do
      {:ok, stats} = CircuitBreaker.stats(@service_name)
      assert is_map(stats.thresholds)
      assert stats.thresholds.failure == 3
      assert stats.thresholds.success == 2
    end
  end

  describe "telemetry" do
    test "emits state change event on circuit open" do
      test_pid = self()
      handler_id = "circuit-breaker-test-#{System.unique_integer([:positive])}"

      # Attach telemetry handler with unique ID to avoid conflicts
      :telemetry.attach(
        handler_id,
        [:prismatic_osint_core, :circuit_breaker, :state_change],
        fn _event_name, _measurements, metadata, _config ->
          send(test_pid, {:state_change, metadata})
        end,
        nil
      )

      # Ensure cleanup even if test fails
      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      # Open circuit
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
      CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)

      # Allow async state propagation and telemetry emission
      Process.sleep(200)

      # Should receive state change event
      assert_receive {:state_change, metadata}, 1000
      assert metadata.service == @service_name
      assert metadata.new_status == :open
    end
  end

  describe "concurrent access" do
    test "handles concurrent calls correctly" do
      # Spawn multiple concurrent calls
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            CircuitBreaker.call(@service_name, fn ->
              Process.sleep(:rand.uniform(10))
              {:ok, :success}
            end)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed (circuit closed)
      assert Enum.all?(results, fn result -> result == {:ok, :success} end)
    end

    test "circuit breaker state remains consistent under load" do
      # Cause failures concurrently
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            CircuitBreaker.call(@service_name, fn -> {:error, :failure} end)
          end)
        end

      Task.await_many(tasks)

      # Circuit should be open (>= 3 failures)
      assert {:ok, :open} = CircuitBreaker.status(@service_name)
    end
  end
end
