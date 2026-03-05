defmodule PrismaticResilience.CircuitBreakerTest do
  use ExUnit.Case, async: false

  alias PrismaticResilience.CircuitBreaker

  setup do
    name = :"cb_test_#{System.unique_integer([:positive])}"
    {:ok, name: name}
  end

  describe "start_link/1" do
    test "starts with default options", %{name: name} do
      assert {:ok, pid} = CircuitBreaker.start_link(name: name)
      assert Process.alive?(pid)
    end

    test "requires name option" do
      assert_raise KeyError, fn ->
        CircuitBreaker.start_link([])
      end
    end
  end

  describe "call/3 in closed state" do
    test "passes through successful calls", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name)

      assert {:ok, 42} = CircuitBreaker.call(name, fn -> {:ok, 42} end)
    end

    test "wraps non-tagged return values in {:ok, value}", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name)

      assert {:ok, "hello"} = CircuitBreaker.call(name, fn -> "hello" end)
    end

    test "passes through error tuples", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name)

      assert {:error, :boom} = CircuitBreaker.call(name, fn -> {:error, :boom} end)
    end

    test "records failures and trips at threshold", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 3, reset_timeout: 60_000)

      # 3 failures should trip the breaker
      for _ <- 1..3 do
        assert {:error, :fail} = CircuitBreaker.call(name, fn -> {:error, :fail} end)
      end

      # Now circuit should be open
      assert {:error, :circuit_open} = CircuitBreaker.call(name, fn -> {:ok, :should_not_run} end)
    end

    test "does not trip below threshold", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 5)

      for _ <- 1..4 do
        CircuitBreaker.call(name, fn -> {:error, :fail} end)
      end

      # Still closed - should execute
      assert {:ok, :still_works} = CircuitBreaker.call(name, fn -> {:ok, :still_works} end)
    end
  end

  describe "open state" do
    test "rejects all calls immediately", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 1, reset_timeout: 60_000)

      # Trip the breaker
      CircuitBreaker.call(name, fn -> {:error, :fail} end)

      # All subsequent calls rejected
      assert {:error, :circuit_open} = CircuitBreaker.call(name, fn -> {:ok, 1} end)
      assert {:error, :circuit_open} = CircuitBreaker.call(name, fn -> {:ok, 2} end)
    end
  end

  describe "half_open state" do
    test "transitions to half_open after reset timeout", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 1, reset_timeout: 50)

      # Trip the breaker
      CircuitBreaker.call(name, fn -> {:error, :fail} end)
      assert {:error, :circuit_open} = CircuitBreaker.call(name, fn -> {:ok, 1} end)

      # Wait for reset
      Process.sleep(100)

      # Should now be half_open - probe succeeds
      assert {:ok, :recovered} = CircuitBreaker.call(name, fn -> {:ok, :recovered} end)

      # Should now be closed again
      state = CircuitBreaker.get_state(name)
      assert state.state == :closed
    end

    test "re-opens on probe failure", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 1, reset_timeout: 50)

      # Trip the breaker
      CircuitBreaker.call(name, fn -> {:error, :fail} end)

      # Wait for reset
      Process.sleep(100)

      # Probe fails - should re-open
      CircuitBreaker.call(name, fn -> {:error, :still_broken} end)

      state = CircuitBreaker.get_state(name)
      assert state.state == :open
    end
  end

  describe "get_state/1" do
    test "returns current state info", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 10)

      state = CircuitBreaker.get_state(name)
      assert state.name == name
      assert state.state == :closed
      assert state.failure_count == 0
      assert state.threshold == 10
    end
  end

  describe "reset/1" do
    test "resets an open breaker to closed", %{name: name} do
      {:ok, _} = CircuitBreaker.start_link(name: name, threshold: 1, reset_timeout: 60_000)

      # Trip it
      CircuitBreaker.call(name, fn -> {:error, :fail} end)
      assert {:error, :circuit_open} = CircuitBreaker.call(name, fn -> {:ok, 1} end)

      # Manually reset
      assert :ok = CircuitBreaker.reset(name)

      # Should work again
      assert {:ok, :works} = CircuitBreaker.call(name, fn -> {:ok, :works} end)
    end
  end

  describe "timeout handling" do
    test "treats timeout as failure", %{name: name} do
      {:ok, _} =
        CircuitBreaker.start_link(
          name: name,
          threshold: 1,
          call_timeout: 50,
          reset_timeout: 60_000
        )

      result =
        CircuitBreaker.call(
          name,
          fn ->
            Process.sleep(200)
            {:ok, :late}
          end,
          timeout: 50
        )

      assert {:error, :timeout} = result

      # Should have tripped
      assert {:error, :circuit_open} = CircuitBreaker.call(name, fn -> {:ok, 1} end)
    end
  end
end
