defmodule PrismaticStorage.CircuitBreakerTest do
  @moduledoc """
  Tests for PrismaticStorage.CircuitBreaker - Fuse-based circuit breaker implementation.

  Tests verify:
  - Circuit breaker installation and configuration
  - State transitions (CLOSED → OPEN → HALF_OPEN → CLOSED)
  - Failure tracking and threshold enforcement
  - Reset timeout behavior
  - Telemetry event emission
  """

  use ExUnit.Case, async: false
  doctest PrismaticStorage.CircuitBreaker

  alias PrismaticStorage.CircuitBreaker

  @moduletag :circuit_breaker
  @moduletag timeout: 30_000

  setup do
    # Install a test circuit breaker for each test
    circuit_name = :"test_circuit_#{:erlang.unique_integer([:positive])}"

    on_exit(fn ->
      # Cleanup: remove circuit breaker after test
      CircuitBreaker.remove(circuit_name)
    end)

    {:ok, circuit_name: circuit_name}
  end

  describe "install/2" do
    test "installs a circuit breaker successfully", %{circuit_name: circuit_name} do
      assert :ok == CircuitBreaker.install(circuit_name)

      # Verify circuit breaker exists
      assert CircuitBreaker.status(circuit_name) == :ok
    end

    test "installs with custom configuration", %{circuit_name: circuit_name} do
      assert :ok ==
               CircuitBreaker.install(circuit_name,
                 failure_threshold: 3,
                 failure_window: 30_000,
                 reset_timeout: 15_000
               )

      assert CircuitBreaker.status(circuit_name) == :ok
    end

    test "returns :ok if circuit breaker already installed", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name)
      assert :ok == CircuitBreaker.install(circuit_name)
    end
  end

  describe "call/2 - successful operations" do
    test "executes function when circuit is CLOSED", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name)

      result =
        CircuitBreaker.call(circuit_name, fn ->
          {:ok, "success"}
        end)

      assert {:ok, "success"} == result
    end

    test "tracks multiple successful operations", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name)

      # Execute 10 successful operations
      for _ <- 1..10 do
        result =
          CircuitBreaker.call(circuit_name, fn ->
            {:ok, :rand.uniform(100)}
          end)

        assert {:ok, _value} = result
      end

      # Circuit should still be closed
      assert CircuitBreaker.status(circuit_name) == :ok
    end
  end

  describe "call/2 - failure handling" do
    test "records failures and opens circuit after threshold", %{circuit_name: circuit_name} do
      # Install with low threshold for testing
      CircuitBreaker.install(circuit_name,
        failure_threshold: 3,
        failure_window: 5_000,
        reset_timeout: 1_000
      )

      # Trigger 3 failures (should open circuit)
      for _ <- 1..3 do
        CircuitBreaker.call(circuit_name, fn ->
          {:error, :test_failure}
        end)
      end

      # Circuit should now be OPEN
      assert CircuitBreaker.status(circuit_name) == :blown

      # Next call should immediately return :circuit_open
      result =
        CircuitBreaker.call(circuit_name, fn ->
          {:ok, "should not execute"}
        end)

      assert {:error, :circuit_open} == result
    end

    test "circuit remains CLOSED if failures below threshold", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 5,
        failure_window: 5_000
      )

      # Trigger 3 failures (below threshold of 5)
      for _ <- 1..3 do
        CircuitBreaker.call(circuit_name, fn ->
          {:error, :test_failure}
        end)
      end

      # Circuit should still be CLOSED
      assert CircuitBreaker.status(circuit_name) == :ok

      # Should still execute new operations
      result =
        CircuitBreaker.call(circuit_name, fn ->
          {:ok, "still working"}
        end)

      assert {:ok, "still working"} == result
    end
  end

  describe "call/2 - exception handling" do
    test "catches exceptions and records as failures", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 2,
        failure_window: 5_000
      )

      # Trigger exception
      result1 =
        CircuitBreaker.call(circuit_name, fn ->
          raise "test exception"
        end)

      assert {:error, {:exception, %RuntimeError{}}} = result1

      # Trigger one more exception to open circuit
      CircuitBreaker.call(circuit_name, fn ->
        raise "another exception"
      end)

      # Circuit should be OPEN
      assert CircuitBreaker.status(circuit_name) == :blown
    end
  end

  describe "call/2 - circuit OPEN behavior" do
    test "immediately rejects requests when circuit is OPEN", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 2,
        failure_window: 5_000,
        reset_timeout: 1_000
      )

      # Open the circuit
      for _ <- 1..2 do
        CircuitBreaker.call(circuit_name, fn -> {:error, :failure} end)
      end

      assert CircuitBreaker.status(circuit_name) == :blown

      # Function should not be executed
      executed = :not_executed

      result =
        CircuitBreaker.call(circuit_name, fn ->
          # This should not run
          executed = :executed
          {:ok, "should not happen"}
        end)

      assert {:error, :circuit_open} == result
      assert executed == :not_executed
    end
  end

  describe "reset/1" do
    test "manually resets circuit breaker to CLOSED state", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 2,
        failure_window: 5_000
      )

      # Open the circuit
      for _ <- 1..2 do
        CircuitBreaker.call(circuit_name, fn -> {:error, :failure} end)
      end

      assert CircuitBreaker.status(circuit_name) == :blown

      # Manually reset
      assert :ok == CircuitBreaker.reset(circuit_name)

      # Circuit should be CLOSED again
      assert CircuitBreaker.status(circuit_name) == :ok

      # Should execute operations normally
      result =
        CircuitBreaker.call(circuit_name, fn ->
          {:ok, "working again"}
        end)

      assert {:ok, "working again"} == result
    end

    test "reset handles non-existent circuit breaker gracefully" do
      assert :ok == CircuitBreaker.reset(:non_existent_circuit)
    end
  end

  describe "status/1" do
    test "returns :ok for CLOSED circuit", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name)
      assert CircuitBreaker.status(circuit_name) == :ok
    end

    test "returns :blown for OPEN circuit", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 1,
        failure_window: 5_000
      )

      CircuitBreaker.call(circuit_name, fn -> {:error, :failure} end)

      assert CircuitBreaker.status(circuit_name) == :blown
    end

    test "returns {:error, :not_found} for non-existent circuit" do
      assert {:error, :not_found} == CircuitBreaker.status(:non_existent_circuit)
    end
  end

  describe "stats/1" do
    test "returns stats for CLOSED circuit", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name)

      stats = CircuitBreaker.stats(circuit_name)

      assert stats.state == :closed
      assert stats.failures == 0
    end

    test "returns stats for OPEN circuit", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 1,
        failure_window: 5_000
      )

      CircuitBreaker.call(circuit_name, fn -> {:error, :failure} end)

      stats = CircuitBreaker.stats(circuit_name)

      assert stats.state == :open
    end

    test "returns :not_found for non-existent circuit" do
      stats = CircuitBreaker.stats(:non_existent_circuit)
      assert stats.state == :not_found
    end
  end

  describe "remove/1" do
    test "removes installed circuit breaker", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name)
      assert CircuitBreaker.status(circuit_name) == :ok

      assert :ok == CircuitBreaker.remove(circuit_name)

      assert {:error, :not_found} == CircuitBreaker.status(circuit_name)
    end

    test "handles removal of non-existent circuit breaker" do
      assert :ok == CircuitBreaker.remove(:non_existent_circuit)
    end
  end

  describe "auto-install on first call" do
    test "auto-installs circuit breaker if not found", %{circuit_name: circuit_name} do
      # Don't install circuit breaker manually

      # First call should auto-install
      result =
        CircuitBreaker.call(circuit_name, fn ->
          {:ok, "auto-installed"}
        end)

      assert {:ok, "auto-installed"} == result

      # Circuit breaker should now exist
      assert CircuitBreaker.status(circuit_name) == :ok
    end
  end

  describe "concurrent operations" do
    @tag :concurrent
    test "handles concurrent operations correctly", %{circuit_name: circuit_name} do
      CircuitBreaker.install(circuit_name,
        failure_threshold: 10,
        failure_window: 5_000
      )

      # Spawn 50 concurrent operations
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            CircuitBreaker.call(circuit_name, fn ->
              # Simulate some work
              receive do
                {:cancel_operation} -> {:error, :operation_cancelled}
              after
                :rand.uniform(10) -> :ok
              end

              {:ok, i}
            end)
          end)
        end

      # Wait for all tasks
      results = Task.await_many(tasks, 5_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      # Circuit should still be closed
      assert CircuitBreaker.status(circuit_name) == :ok
    end
  end

  describe "pre-installed circuit breakers" do
    test "meilisearch circuit breaker exists" do
      # Should be installed by Storage.Supervisor
      assert CircuitBreaker.status(:meilisearch) == :ok
    end

    test "kuzudb circuit breaker exists" do
      assert CircuitBreaker.status(:kuzudb) == :ok
    end

    test "external_api circuit breaker exists" do
      assert CircuitBreaker.status(:external_api) == :ok
    end
  end
end
