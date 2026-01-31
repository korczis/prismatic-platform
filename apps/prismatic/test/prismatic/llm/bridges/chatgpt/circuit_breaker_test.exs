defmodule Prismatic.LLM.Bridges.ChatGPT.CircuitBreakerTest do
  @moduledoc """
  Test suite for ChatGPT per-model CircuitBreaker module.
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.Bridges.ChatGPT.CircuitBreaker

  setup do
    # Start a fresh circuit breaker for each test
    name = :"circuit_breaker_#{:rand.uniform(1_000_000)}"
    ets_table = :"circuit_breaker_ets_#{:rand.uniform(1_000_000)}"

    start_supervised!(
      {CircuitBreaker,
       name: name,
       ets_table: ets_table,
       failure_threshold: 3,
       success_threshold: 2,
       timeout_ms: 100,
       half_open_max_requests: 2,
       fallback_chain: ["gpt-4o", "gpt-4o-mini", "gpt-3.5-turbo"]}
    )

    {:ok, name: name}
  end

  describe "allow_request?/1" do
    test "allows requests for new model" do
      assert {:ok, :proceed} = CircuitBreaker.allow_request?("gpt-4o")
    end

    test "allows requests when circuit is closed" do
      # Record some successes
      CircuitBreaker.record_success("gpt-4o")
      CircuitBreaker.record_success("gpt-4o")

      assert {:ok, :proceed} = CircuitBreaker.allow_request?("gpt-4o")
    end
  end

  describe "record_result/2" do
    test "records successful results" do
      assert :ok = CircuitBreaker.record_success("gpt-4o")
    end

    test "records failed results" do
      assert :ok = CircuitBreaker.record_failure("gpt-4o", :timeout)
    end

    test "opens circuit after threshold failures" do
      # 3 failures should open the circuit
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      # Wait for async casts
      Process.sleep(10)

      # Should return fallback
      result = CircuitBreaker.allow_request?("gpt-4o")
      assert {:error, :circuit_open, fallback} = result
      assert fallback == "gpt-4o-mini"
    end
  end

  describe "get_circuit/1" do
    test "returns :not_found for unknown model" do
      assert {:error, :not_found} = CircuitBreaker.get_circuit("unknown-model")
    end

    test "returns circuit state after operations" do
      CircuitBreaker.allow_request?("gpt-4o")
      CircuitBreaker.record_success("gpt-4o")

      Process.sleep(10)

      assert {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      assert circuit.state == :closed
      assert circuit.model == "gpt-4o"
    end
  end

  describe "get_all_circuits/0" do
    test "returns empty map initially" do
      assert CircuitBreaker.get_all_circuits() == %{}
    end

    test "returns all tracked circuits" do
      for model <- ["gpt-4o", "gpt-4o-mini", "gpt-3.5-turbo"] do
        CircuitBreaker.allow_request?(model)
        CircuitBreaker.record_success(model)
      end

      Process.sleep(10)

      circuits = CircuitBreaker.get_all_circuits()
      assert map_size(circuits) == 3
    end
  end

  describe "reset_circuit/1" do
    test "resets a tripped circuit" do
      # Trip the circuit
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      Process.sleep(10)

      {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      assert circuit.state == :open

      # Reset it
      :ok = CircuitBreaker.reset_circuit("gpt-4o")

      {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      assert circuit.state == :closed
    end
  end

  describe "get_fallback/1" do
    test "returns next model in fallback chain" do
      # Trip gpt-4o
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      Process.sleep(10)

      assert {:ok, "gpt-4o-mini"} = CircuitBreaker.get_fallback("gpt-4o")
    end

    test "returns :no_fallback when all models are down" do
      for model <- ["gpt-4o", "gpt-4o-mini", "gpt-3.5-turbo"] do
        CircuitBreaker.record_failure(model, :timeout)
        CircuitBreaker.record_failure(model, :timeout)
        CircuitBreaker.record_failure(model, :timeout)
      end

      Process.sleep(10)

      assert {:error, :no_fallback} = CircuitBreaker.get_fallback("gpt-4o")
    end
  end

  describe "health_summary/0" do
    test "returns correct health summary" do
      # All healthy initially
      CircuitBreaker.allow_request?("gpt-4o")
      CircuitBreaker.record_success("gpt-4o")

      CircuitBreaker.allow_request?("gpt-4o-mini")
      CircuitBreaker.record_success("gpt-4o-mini")

      Process.sleep(10)

      summary = CircuitBreaker.health_summary()

      assert summary.healthy == 2
      assert summary.unhealthy == 0
      assert summary.recovering == 0
    end

    test "tracks unhealthy circuits" do
      # Trip one circuit
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      # Keep another healthy
      CircuitBreaker.allow_request?("gpt-4o-mini")
      CircuitBreaker.record_success("gpt-4o-mini")

      Process.sleep(10)

      summary = CircuitBreaker.health_summary()

      assert summary.healthy == 1
      assert summary.unhealthy == 1
      assert summary.by_model["gpt-4o"] == :open
      assert summary.by_model["gpt-4o-mini"] == :closed
    end
  end

  describe "half-open state" do
    test "transitions to half-open after timeout" do
      # Trip the circuit
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      Process.sleep(10)

      {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      assert circuit.state == :open

      # Wait for timeout (100ms in test config)
      Process.sleep(200)

      # Should now return half-open probe
      result = CircuitBreaker.allow_request?("gpt-4o")
      assert {:ok, :half_open_probe} = result
    end

    test "recovers after successful probes" do
      # Trip the circuit
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      Process.sleep(10)

      # Wait for timeout
      Process.sleep(200)

      # Transition to half-open
      CircuitBreaker.allow_request?("gpt-4o")

      # Record successes (threshold is 2)
      CircuitBreaker.record_success("gpt-4o")
      CircuitBreaker.record_success("gpt-4o")

      Process.sleep(10)

      {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      assert circuit.state == :closed
    end

    test "returns to open on failure in half-open" do
      # Trip the circuit
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      Process.sleep(10)

      # Wait for timeout
      Process.sleep(200)

      # Transition to half-open
      CircuitBreaker.allow_request?("gpt-4o")

      # Record a failure
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      Process.sleep(10)

      {:ok, circuit} = CircuitBreaker.get_circuit("gpt-4o")
      assert circuit.state == :open
    end
  end

  describe "independent circuits per model" do
    test "circuits are independent" do
      # Trip gpt-4o
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)
      CircuitBreaker.record_failure("gpt-4o", :timeout)

      # gpt-4o-mini should still work
      CircuitBreaker.allow_request?("gpt-4o-mini")
      CircuitBreaker.record_success("gpt-4o-mini")

      Process.sleep(10)

      {:ok, gpt4o} = CircuitBreaker.get_circuit("gpt-4o")
      {:ok, mini} = CircuitBreaker.get_circuit("gpt-4o-mini")

      assert gpt4o.state == :open
      assert mini.state == :closed
    end
  end
end
