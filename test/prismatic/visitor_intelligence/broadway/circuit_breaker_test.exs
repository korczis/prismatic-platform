defmodule Prismatic.VisitorIntelligence.Broadway.CircuitBreakerTest do
  use ExUnit.Case, async: true

  alias Prismatic.VisitorIntelligence.Broadway.{
    CircuitBreakerAdapter,
    CircuitBreakerServer,
    CircuitBreakerSupervisor
  }

  describe "CircuitBreakerServer" do
    setup do
      # Start a test circuit breaker
      {:ok, _pid} = CircuitBreakerServer.start_link(
        service: :test_service,
        config: %{
          threshold: 3,
          timeout: 1000,
          half_open_requests: 2,
          success_threshold: 2
        }
      )

      on_exit(fn ->
        # Clean up
        Process.exit(Process.whereis({:via, Registry, {Prismatic.VisitorIntelligence.CircuitBreakerRegistry, :test_service}}), :kill)
      end)

      :ok
    end

    test "starts in closed state" do
      {:ok, status} = CircuitBreakerServer.get_status(:test_service)
      assert status.status == :closed
      assert status.failure_count == 0
    end

    test "opens after threshold failures" do
      # Simulate failures
      for _ <- 1..3 do
        result = CircuitBreakerServer.call(:test_service, fn ->
          raise "Simulated failure"
        end)
        assert {:error, _} = result
      end

      # Circuit should now be open
      {:ok, status} = CircuitBreakerServer.get_status(:test_service)
      assert status.status == :open
      assert status.failure_count == 3
    end

    test "rejects calls when open" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreakerServer.call(:test_service, fn -> raise "Error" end)
      end

      # Calls should be rejected
      result = CircuitBreakerServer.call(:test_service, fn -> :ok end)
      assert {:error, :circuit_open} = result
    end

    test "transitions to half-open after timeout" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreakerServer.call(:test_service, fn -> raise "Error" end)
      end

      # Wait for timeout
      Process.sleep(1100)

      # Should transition to half-open and allow test request
      result = CircuitBreakerServer.call(:test_service, fn -> {:ok, :success} end)
      assert {:ok, {:ok, :success}} = result

      {:ok, status} = CircuitBreakerServer.get_status(:test_service)
      assert status.status == :half_open
    end

    test "closes after success threshold in half-open" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreakerServer.call(:test_service, fn -> raise "Error" end)
      end

      # Wait for timeout
      Process.sleep(1100)

      # Succeed twice to close
      CircuitBreakerServer.call(:test_service, fn -> {:ok, :success1} end)
      CircuitBreakerServer.call(:test_service, fn -> {:ok, :success2} end)

      {:ok, status} = CircuitBreakerServer.get_status(:test_service)
      assert status.status == :closed
      assert status.failure_count == 0
    end

    test "manual reset works" do
      # Open the circuit
      for _ <- 1..3 do
        CircuitBreakerServer.call(:test_service, fn -> raise "Error" end)
      end

      {:ok, status} = CircuitBreakerServer.get_status(:test_service)
      assert status.status == :open

      # Manual reset
      :ok = CircuitBreakerServer.reset(:test_service)

      {:ok, status} = CircuitBreakerServer.get_status(:test_service)
      assert status.status == :closed
      assert status.failure_count == 0
    end
  end

  describe "CircuitBreakerAdapter" do
    test "provides backward compatibility" do
      breaker = CircuitBreakerAdapter.new(:test_adapter, threshold: 5, timeout: 60_000)
      assert breaker.name == :test_adapter
      assert breaker.threshold == 5
      assert breaker.timeout == 60_000
    end

    test "executes function without circuit breaker for unknown service" do
      breaker = %{name: :unknown_service}
      result = CircuitBreakerAdapter.call(breaker, fn -> {:ok, :test} end)
      assert {:ok, {:ok, :test}} = result
    end
  end
end
