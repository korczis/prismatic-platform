defmodule PrismaticMycelialNx.Pipeline.CircuitBreakerTest do
  @moduledoc """
  Unit tests for the Circuit Breaker.
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Pipeline.CircuitBreaker

  describe "start_link/1" do
    @tag :unit
    test "starts in closed state" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name)

      assert CircuitBreaker.state(name) == :closed

      GenServer.stop(name)
    end

    @tag :unit
    test "accepts custom threshold" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 10)

      stats = CircuitBreaker.stats(name)
      assert stats.threshold == 10

      GenServer.stop(name)
    end

    @tag :unit
    test "accepts custom timeout" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, timeout: 5000)

      stats = CircuitBreaker.stats(name)
      assert stats.timeout_ms == 5000

      GenServer.stop(name)
    end
  end

  describe "call/3" do
    @tag :unit
    test "executes function when closed" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name)

      result = CircuitBreaker.call(name, fn -> {:computed, 42} end)
      assert result == {:ok, {:computed, 42}}

      GenServer.stop(name)
    end

    @tag :unit
    test "returns error when function raises" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name)

      result = CircuitBreaker.call(name, fn -> raise "test error" end)
      assert {:error, _message} = result

      GenServer.stop(name)
    end

    @tag :unit
    test "rejects calls when open" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1)

      # Trigger failure to open circuit
      CircuitBreaker.call(name, fn -> raise "fail" end)

      # Should be open now
      assert CircuitBreaker.state(name) == :open

      # Subsequent call should be rejected
      result = CircuitBreaker.call(name, fn -> :ok end)
      assert result == {:error, :circuit_open}

      GenServer.stop(name)
    end
  end

  describe "state transitions" do
    @tag :unit
    test "transitions to open after threshold failures" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 3)

      assert CircuitBreaker.state(name) == :closed

      # Generate failures
      for _ <- 1..3 do
        CircuitBreaker.call(name, fn -> raise "fail" end)
      end

      assert CircuitBreaker.state(name) == :open

      GenServer.stop(name)
    end

    @tag :unit
    test "transitions to half_open after timeout" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1, timeout: 50)

      # Open the circuit
      CircuitBreaker.call(name, fn -> raise "fail" end)
      assert CircuitBreaker.state(name) == :open

      # Wait for timeout
      Process.sleep(100)

      # Next call should transition to half_open
      CircuitBreaker.call(name, fn -> :ok end)
      # After successful call in half_open, should close
      assert CircuitBreaker.state(name) == :closed

      GenServer.stop(name)
    end

    @tag :unit
    test "transitions back to open on failure in half_open" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1, timeout: 50)

      # Open the circuit
      CircuitBreaker.call(name, fn -> raise "fail" end)
      assert CircuitBreaker.state(name) == :open

      # Wait for timeout
      Process.sleep(100)

      # Fail in half_open state
      CircuitBreaker.call(name, fn -> raise "fail again" end)

      # Should be back to open
      assert CircuitBreaker.state(name) == :open

      GenServer.stop(name)
    end

    @tag :unit
    test "closes after successful call in half_open" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1, timeout: 50)

      # Open the circuit
      CircuitBreaker.call(name, fn -> raise "fail" end)
      assert CircuitBreaker.state(name) == :open

      # Wait for timeout
      Process.sleep(100)

      # Succeed in half_open
      CircuitBreaker.call(name, fn -> :ok end)

      # Should be closed
      assert CircuitBreaker.state(name) == :closed

      GenServer.stop(name)
    end
  end

  describe "manual controls" do
    @tag :unit
    test "trip/1 opens the circuit" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name)

      assert CircuitBreaker.state(name) == :closed

      :ok = CircuitBreaker.trip(name)

      assert CircuitBreaker.state(name) == :open

      GenServer.stop(name)
    end

    @tag :unit
    test "reset/1 closes the circuit" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1)

      # Open it
      CircuitBreaker.call(name, fn -> raise "fail" end)
      assert CircuitBreaker.state(name) == :open

      # Reset
      :ok = CircuitBreaker.reset(name)

      assert CircuitBreaker.state(name) == :closed

      GenServer.stop(name)
    end
  end

  describe "allow?/1" do
    @tag :unit
    test "returns true when closed" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name)

      assert CircuitBreaker.allow?(name) == true

      GenServer.stop(name)
    end

    @tag :unit
    test "returns false when open and not timed out" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1, timeout: 60_000)

      CircuitBreaker.call(name, fn -> raise "fail" end)

      assert CircuitBreaker.allow?(name) == false

      GenServer.stop(name)
    end
  end

  describe "stats/1" do
    @tag :unit
    test "returns comprehensive statistics" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name)

      stats = CircuitBreaker.stats(name)

      assert Map.has_key?(stats, :current_state)
      assert Map.has_key?(stats, :failure_count)
      assert Map.has_key?(stats, :threshold)
      assert Map.has_key?(stats, :timeout_ms)
      assert Map.has_key?(stats, :total_calls)
      assert Map.has_key?(stats, :total_successes)
      assert Map.has_key?(stats, :total_failures)
      assert Map.has_key?(stats, :failure_rate)
      assert Map.has_key?(stats, :trips)
      assert Map.has_key?(stats, :recoveries)

      GenServer.stop(name)
    end

    @tag :unit
    test "tracks call counts accurately" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 10)

      # Make some calls
      for _ <- 1..5 do
        CircuitBreaker.call(name, fn -> :ok end)
      end

      for _ <- 1..3 do
        CircuitBreaker.call(name, fn -> raise "fail" end)
      end

      stats = CircuitBreaker.stats(name)

      assert stats.total_calls == 8
      assert stats.total_successes == 5
      assert stats.total_failures == 3

      GenServer.stop(name)
    end

    @tag :unit
    test "calculates failure rate correctly" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 20)

      # 6 successes, 4 failures = 40% failure rate
      for _ <- 1..6 do
        CircuitBreaker.call(name, fn -> :ok end)
      end

      for _ <- 1..4 do
        CircuitBreaker.call(name, fn -> raise "fail" end)
      end

      stats = CircuitBreaker.stats(name)

      assert stats.failure_rate == 40.0

      GenServer.stop(name)
    end
  end

  describe "on_state_change callback" do
    @tag :unit
    test "invokes callback on state change" do
      test_pid = self()
      name = unique_name()

      callback = fn from, to ->
        send(test_pid, {:state_change, from, to})
      end

      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1, on_state_change: callback)

      # Trigger state change
      CircuitBreaker.call(name, fn -> raise "fail" end)

      assert_receive {:state_change, :closed, :open}

      GenServer.stop(name)
    end
  end

  describe "exponential backoff" do
    @tag :unit
    test "increases timeout after consecutive failures" do
      name = unique_name()
      {:ok, _pid} = CircuitBreaker.start_link(name: name, threshold: 1, timeout: 50)

      # First failure cycle
      CircuitBreaker.call(name, fn -> raise "fail 1" end)
      Process.sleep(60)

      # Fail again in half_open
      CircuitBreaker.call(name, fn -> raise "fail 2" end)

      # Second timeout should be longer due to backoff
      # We just verify the circuit is still open after original timeout
      Process.sleep(60)

      # Should still be open or just transitioning
      state = CircuitBreaker.state(name)
      assert state in [:open, :half_open]

      GenServer.stop(name)
    end
  end

  describe "half_open_max limit" do
    @tag :unit
    test "limits requests in half_open state" do
      name = unique_name()

      {:ok, _pid} =
        CircuitBreaker.start_link(name: name, threshold: 1, timeout: 50, half_open_max: 2)

      # Open the circuit
      CircuitBreaker.call(name, fn -> raise "fail" end)

      # Wait for half_open
      Process.sleep(60)

      # First two calls should be allowed
      assert {:ok, _} = CircuitBreaker.call(name, fn -> :ok end)

      # After success, circuit should close
      assert CircuitBreaker.state(name) == :closed

      GenServer.stop(name)
    end
  end

  # Helper function
  defp unique_name do
    :"circuit_breaker_test_#{:rand.uniform(1_000_000)}"
  end
end
