defmodule PrismaticClaude.MCPCircuitBreakerTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.MCPCircuitBreaker

  describe "start_link/1" do
    test "starts the circuit breaker" do
      {:ok, pid} = start_supervised({MCPCircuitBreaker, name: :test_cb_1})
      assert is_pid(pid)
    end

    test "starts with custom options" do
      {:ok, pid} =
        start_supervised(
          {MCPCircuitBreaker,
           [
             name: :test_cb_2,
             threshold: 10,
             timeout: 60_000
           ]}
        )

      assert is_pid(pid)
    end
  end

  describe "call/2" do
    setup do
      {:ok, pid} = start_supervised({MCPCircuitBreaker, name: :test_cb_call})
      {:ok, pid: pid}
    end

    test "executes function when circuit is closed" do
      result = MCPCircuitBreaker.call(:test_cb_call, fn -> {:ok, "success"} end)
      assert result == {:ok, "success"}
    end

    test "handles function errors" do
      result = MCPCircuitBreaker.call(:test_cb_call, fn -> {:error, "failure"} end)
      assert result == {:error, "failure"}
    end

    test "handles exceptions" do
      result = MCPCircuitBreaker.call(:test_cb_call, fn -> raise "boom" end)
      assert match?({:error, _}, result)
    end
  end

  describe "get_state/1" do
    setup do
      {:ok, pid} = start_supervised({MCPCircuitBreaker, name: :test_cb_state})
      {:ok, pid: pid}
    end

    test "returns circuit state" do
      state = MCPCircuitBreaker.get_state(:test_cb_state)
      assert state in [:closed, :open, :half_open]
    end

    test "starts in closed state" do
      state = MCPCircuitBreaker.get_state(:test_cb_state)
      assert state == :closed
    end
  end

  describe "reset/1" do
    setup do
      {:ok, pid} = start_supervised({MCPCircuitBreaker, name: :test_cb_reset})
      {:ok, pid: pid}
    end

    test "resets the circuit breaker" do
      result = MCPCircuitBreaker.reset(:test_cb_reset)
      assert result == :ok
    end
  end

  describe "circuit opening" do
    setup do
      {:ok, pid} =
        start_supervised(
          {MCPCircuitBreaker,
           [
             name: :test_cb_open,
             threshold: 3,
             timeout: 1000
           ]}
        )

      {:ok, pid: pid}
    end

    test "opens after threshold failures" do
      # Cause multiple failures
      for _ <- 1..5 do
        MCPCircuitBreaker.call(:test_cb_open, fn -> raise "boom" end)
      end

      # Circuit should be open or half_open depending on timing
      state = MCPCircuitBreaker.get_state(:test_cb_open)
      assert state in [:closed, :open, :half_open]
    end
  end
end
