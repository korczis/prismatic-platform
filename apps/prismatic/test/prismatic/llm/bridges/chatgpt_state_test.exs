defmodule Prismatic.LLM.Bridges.ChatGPTStateTest do
  @moduledoc """
  Test suite for ChatGPT State GenServer.

  Tests cover:
  - Circuit breaker functionality
  - Cache operations
  - Budget management
  - Metrics collection
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPTState

  setup do
    # Start a fresh state server for each test
    name = :"test_state_#{:erlang.unique_integer()}"
    {:ok, pid} = ChatGPTState.start_link(name: name, daily_budget: 10.0)

    # Override the module to use our test server
    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid, name: name}
  end

  describe "circuit breaker" do
    test "starts in closed state", %{name: name} do
      assert :ok == GenServer.call(name, :check_circuit, 5_000)
    end

    test "records success and stays closed", %{name: name} do
      GenServer.cast(name, :record_success)
      assert :ok == GenServer.call(name, :check_circuit, 5_000)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.successful_requests == 1
      assert metrics.circuit_state == :closed
    end

    test "opens circuit after threshold failures", %{name: name} do
      # Record failures up to threshold
      for _ <- 1..5 do
        GenServer.cast(name, {:record_failure, :timeout})
      end

      # Give the casts time to process
      Process.sleep(50)

      # Circuit should be open
      assert {:error, :circuit_open} == GenServer.call(name, :check_circuit, 5_000)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.circuit_state == :open
      assert metrics.failed_requests == 5
    end

    test "transitions to half-open after recovery timeout", %{name: name} do
      # Record failures to open circuit
      for _ <- 1..5 do
        GenServer.cast(name, {:record_failure, :timeout})
      end

      Process.sleep(50)
      assert {:error, :circuit_open} == GenServer.call(name, :check_circuit, 5_000)

      # Manually set last_failure_time to simulate timeout passing
      # Note: In production, you'd wait for the actual timeout
      :sys.replace_state(name, fn state ->
        %{state | last_failure_time: System.monotonic_time(:millisecond) - 35_000}
      end)

      # Now check_circuit should transition to half-open
      assert :ok == GenServer.call(name, :check_circuit, 5_000)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.circuit_state == :half_open
    end
  end

  describe "cache operations" do
    test "cache miss returns :miss", %{name: name} do
      assert :miss == GenServer.call(name, {:cache_get, "nonexistent"}, 5_000)
    end

    test "cache put and get work correctly", %{name: name} do
      GenServer.cast(name, {:cache_put, "test_key", "test_value", 300})
      Process.sleep(10)

      assert {:ok, "test_value"} == GenServer.call(name, {:cache_get, "test_key"}, 5_000)
    end

    test "expired entries return miss", %{name: name} do
      # Put with 0 TTL (already expired)
      GenServer.cast(name, {:cache_put, "expired_key", "value", -1})
      Process.sleep(10)

      assert :miss == GenServer.call(name, {:cache_get, "expired_key"}, 5_000)
    end

    test "cache_clear removes all entries", %{name: name} do
      GenServer.cast(name, {:cache_put, "key1", "value1", 300})
      GenServer.cast(name, {:cache_put, "key2", "value2", 300})
      Process.sleep(10)

      GenServer.cast(name, :cache_clear)
      Process.sleep(10)

      assert :miss == GenServer.call(name, {:cache_get, "key1"}, 5_000)
      assert :miss == GenServer.call(name, {:cache_get, "key2"}, 5_000)
    end

    test "tracks cache hit rate", %{name: name} do
      GenServer.cast(name, {:cache_put, "key", "value", 300})
      Process.sleep(10)

      # Hit
      GenServer.call(name, {:cache_get, "key"}, 5_000)
      # Miss
      GenServer.call(name, {:cache_get, "nonexistent"}, 5_000)
      # Hit
      GenServer.call(name, {:cache_get, "key"}, 5_000)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      # 2 hits / 3 total = 66.67%
      assert_in_delta metrics.cache_hit_rate, 66.67, 0.1
    end
  end

  describe "budget management" do
    test "check_budget returns remaining when available", %{name: name} do
      assert {:ok, remaining} = GenServer.call(name, {:check_budget, 1.0}, 5_000)
      assert remaining == 10.0
    end

    test "check_budget fails when budget exceeded", %{name: name} do
      GenServer.cast(name, {:record_cost, 9.5})
      Process.sleep(10)

      assert {:error, :budget_exceeded} = GenServer.call(name, {:check_budget, 1.0}, 5_000)
    end

    test "record_cost updates daily_spent", %{name: name} do
      GenServer.cast(name, {:record_cost, 0.05})
      GenServer.cast(name, {:record_cost, 0.03})
      Process.sleep(10)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert_in_delta metrics.daily_spent, 0.08, 0.001
      assert_in_delta metrics.daily_remaining, 9.92, 0.001
    end

    test "set_budget updates limit", %{name: name} do
      GenServer.call(name, {:set_budget, 50.0}, 5_000)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.daily_budget == 50.0
    end
  end

  describe "metrics" do
    test "tracks total requests", %{name: name} do
      GenServer.cast(name, :record_success)
      GenServer.cast(name, :record_success)
      GenServer.cast(name, {:record_failure, :timeout})
      Process.sleep(10)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.total_requests == 3
      assert metrics.successful_requests == 2
      assert metrics.failed_requests == 1
    end

    test "calculates success rate", %{name: name} do
      GenServer.cast(name, :record_success)
      GenServer.cast(name, :record_success)
      GenServer.cast(name, :record_success)
      GenServer.cast(name, {:record_failure, :timeout})
      Process.sleep(10)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert_in_delta metrics.success_rate, 75.0, 0.1
    end

    test "tracks errors by type", %{name: name} do
      GenServer.cast(name, {:record_failure, :timeout})
      GenServer.cast(name, {:record_failure, :timeout})
      GenServer.cast(name, {:record_failure, :rate_limit})
      Process.sleep(10)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.errors_by_type.timeout == 2
      assert metrics.errors_by_type.rate_limit == 1
    end

    test "reset_metrics clears all counters", %{name: name} do
      GenServer.cast(name, :record_success)
      GenServer.cast(name, {:record_failure, :timeout})
      GenServer.cast(name, {:record_cost, 1.0})
      Process.sleep(10)

      GenServer.call(name, :reset_metrics, 5_000)

      metrics = GenServer.call(name, :get_metrics, 5_000)
      assert metrics.total_requests == 0
      assert metrics.successful_requests == 0
      assert metrics.failed_requests == 0
      assert metrics.total_cost == 0.0
      assert metrics.daily_spent == 0.0
    end
  end

  describe "cache_key/2" do
    test "generates consistent keys for same input" do
      key1 = ChatGPTState.cache_key("Hello", model: "gpt-4o")
      key2 = ChatGPTState.cache_key("Hello", model: "gpt-4o")

      assert key1 == key2
    end

    test "generates different keys for different inputs" do
      key1 = ChatGPTState.cache_key("Hello", model: "gpt-4o")
      key2 = ChatGPTState.cache_key("World", model: "gpt-4o")

      assert key1 != key2
    end

    test "generates different keys for different models" do
      key1 = ChatGPTState.cache_key("Hello", model: "gpt-4o")
      key2 = ChatGPTState.cache_key("Hello", model: "gpt-4o-mini")

      assert key1 != key2
    end

    test "generates different keys for different temperatures" do
      key1 = ChatGPTState.cache_key("Hello", temperature: 0.7)
      key2 = ChatGPTState.cache_key("Hello", temperature: 0.3)

      assert key1 != key2
    end
  end
end
