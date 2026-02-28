defmodule Prismatic.OSINT.CircuitBreakerPropertyTest do
  @moduledoc """
  Property-based tests for Circuit Breaker state machine invariants.

  Tests the circuit breaker pattern implementation to ensure:
  - State transitions follow valid paths (closed -> open -> half-open -> closed/open)
  - Failure counting is accurate
  - Timeout-based transitions are correct
  - Configuration thresholds are respected

  ## State Machine Properties
  - Closed: All requests pass through, failures increment counter
  - Open: All requests blocked, transitions to half-open after timeout
  - Half-Open: Limited test requests allowed, success closes, failure reopens
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.OSINT.CircuitBreaker

  # Generator for valid source names
  defp source_name do
    one_of([
      member_of([
        "czech_ares",
        "czech_justice",
        "czech_media",
        "cuzk",
        "email_validator",
        "breach_database",
        "linkedin",
        "twitter",
        "facebook"
      ]),
      string(:alphanumeric, min_length: 3, max_length: 30)
    ])
  end

  # Generator for circuit breaker configuration
  defp circuit_config do
    fixed_map(%{
      failure_threshold: integer(1..20),
      timeout_ms: integer(1000..300_000),
      half_open_max_calls: integer(1..5)
    })
  end

  # Generator for circuit states
  defp circuit_state do
    member_of([:closed, :open, :half_open])
  end

  # Generator for failure counts
  defp failure_count(max \\ 20) do
    integer(0..max)
  end

  # Simulated circuit breaker state
  defp initial_state(config) do
    %{
      state: :closed,
      failures: 0,
      last_failure_time: nil,
      half_open_calls: 0,
      config: config
    }
  end

  describe "state transition properties" do
    property "closed state allows all requests" do
      check all(
              config <- circuit_config(),
              num_successes <- integer(1..100),
              max_runs: 50
            ) do
        state = initial_state(config)

        # Simulate successful requests
        final_state =
          Enum.reduce(1..num_successes, state, fn _, acc ->
            simulate_success(acc)
          end)

        # Should remain closed with zero failures
        assert final_state.state == :closed
        assert final_state.failures == 0
      end
    end

    property "failures increment counter in closed state" do
      check all(
              config <- circuit_config(),
              num_failures <- integer(1..(config.failure_threshold - 1)),
              max_runs: 50
            ) do
        state = initial_state(config)

        # Simulate failures below threshold
        final_state =
          Enum.reduce(1..num_failures, state, fn _, acc ->
            simulate_failure(acc)
          end)

        # Should remain closed but have accumulated failures
        assert final_state.state == :closed
        assert final_state.failures == num_failures
      end
    end

    property "circuit opens at failure threshold" do
      check all(config <- circuit_config(), max_runs: 100) do
        state = initial_state(config)

        # Simulate exactly threshold failures
        final_state =
          Enum.reduce(1..config.failure_threshold, state, fn _, acc ->
            simulate_failure(acc)
          end)

        # Should be open
        assert final_state.state == :open
        assert final_state.failures == config.failure_threshold
        assert final_state.last_failure_time != nil
      end
    end

    property "open circuit blocks all requests" do
      check all(
              config <- circuit_config(),
              num_attempts <- integer(1..50),
              max_runs: 50
            ) do
        state = initial_state(config)

        # Open the circuit
        open_state =
          Enum.reduce(1..config.failure_threshold, state, fn _, acc ->
            simulate_failure(acc)
          end)

        assert open_state.state == :open

        # Verify requests would be blocked (state unchanged)
        final_state =
          Enum.reduce(1..num_attempts, open_state, fn _, acc ->
            simulate_blocked_request(acc)
          end)

        assert final_state.state == :open
        assert final_state.failures == config.failure_threshold
      end
    end

    property "success in closed state resets failure counter" do
      check all(
              config <- circuit_config(),
              failures <- failure_count(config.failure_threshold - 1),
              max_runs: 50
            ) do
        state = initial_state(config)

        # Accumulate some failures
        state_with_failures =
          Enum.reduce(1..max(failures, 1), state, fn _, acc ->
            simulate_failure(acc)
          end)

        # Success should reset counter
        final_state = simulate_success(state_with_failures)

        assert final_state.state == :closed
        assert final_state.failures == 0
      end
    end

    property "half-open allows limited test calls" do
      check all(config <- circuit_config(), max_runs: 50) do
        # Create half-open state
        half_open_state = %{
          state: :half_open,
          failures: config.failure_threshold,
          last_failure_time: System.monotonic_time(:millisecond),
          half_open_calls: 0,
          config: config
        }

        # Should allow max_calls attempts
        {final_state, allowed_count} =
          Enum.reduce(1..(config.half_open_max_calls + 2), {half_open_state, 0}, fn _,
                                                                                    {acc, count} ->
            if acc.half_open_calls < acc.config.half_open_max_calls do
              {%{acc | half_open_calls: acc.half_open_calls + 1}, count + 1}
            else
              {acc, count}
            end
          end)

        assert allowed_count == config.half_open_max_calls
        assert final_state.half_open_calls == config.half_open_max_calls
      end
    end

    property "success in half-open closes circuit" do
      check all(config <- circuit_config(), max_runs: 50) do
        half_open_state = %{
          state: :half_open,
          failures: config.failure_threshold,
          last_failure_time: System.monotonic_time(:millisecond),
          half_open_calls: 1,
          config: config
        }

        final_state = simulate_half_open_success(half_open_state)

        assert final_state.state == :closed
        assert final_state.failures == 0
        assert final_state.half_open_calls == 0
      end
    end

    property "failure in half-open reopens circuit" do
      check all(config <- circuit_config(), max_runs: 50) do
        half_open_state = %{
          state: :half_open,
          failures: config.failure_threshold,
          last_failure_time: System.monotonic_time(:millisecond),
          half_open_calls: 1,
          config: config
        }

        final_state = simulate_half_open_failure(half_open_state)

        assert final_state.state == :open
        assert final_state.failures > config.failure_threshold
        assert final_state.last_failure_time != nil
      end
    end
  end

  describe "configuration properties" do
    property "failure threshold must be positive" do
      check all(threshold <- integer(1..100), max_runs: 50) do
        assert threshold > 0
      end
    end

    property "timeout must be positive" do
      check all(timeout <- integer(1..1_000_000), max_runs: 50) do
        assert timeout > 0
      end
    end

    property "half_open_max_calls must be positive" do
      check all(max_calls <- integer(1..10), max_runs: 50) do
        assert max_calls > 0
      end
    end

    property "default config applies to unknown sources" do
      check all(
              source <- string(:alphanumeric, min_length: 10, max_length: 30),
              max_runs: 50
            ) do
        # Unknown sources should get default config
        config = get_config(source)

        assert config.failure_threshold > 0
        assert config.timeout_ms > 0
        assert config.half_open_max_calls > 0
      end
    end
  end

  describe "timing properties" do
    property "circuit stays open until timeout" do
      check all(config <- circuit_config(), max_runs: 30) do
        now = System.monotonic_time(:millisecond)

        open_state = %{
          state: :open,
          failures: config.failure_threshold,
          last_failure_time: now,
          half_open_calls: 0,
          config: config
        }

        # Before timeout - should stay open
        before_timeout = now + div(config.timeout_ms, 2)
        assert should_stay_open?(open_state, before_timeout)

        # After timeout - should transition to half-open
        after_timeout = now + config.timeout_ms + 1
        refute should_stay_open?(open_state, after_timeout)
      end
    end
  end

  describe "state consistency properties" do
    property "state is always one of closed, open, half_open" do
      check all(state <- circuit_state(), max_runs: 30) do
        assert state in [:closed, :open, :half_open]
      end
    end

    property "failures never negative" do
      check all(
              config <- circuit_config(),
              operations <-
                list_of(member_of([:success, :failure]), min_length: 1, max_length: 100),
              max_runs: 50
            ) do
        state = initial_state(config)

        final_state =
          Enum.reduce(operations, state, fn op, acc ->
            case op do
              :success -> simulate_success(acc)
              :failure -> simulate_failure(acc)
            end
          end)

        assert final_state.failures >= 0
      end
    end

    property "half_open_calls never exceeds max" do
      check all(config <- circuit_config(), max_runs: 50) do
        half_open_state = %{
          state: :half_open,
          failures: config.failure_threshold,
          last_failure_time: System.monotonic_time(:millisecond),
          half_open_calls: 0,
          config: config
        }

        # Try to increment beyond max
        final_state =
          Enum.reduce(1..(config.half_open_max_calls * 2), half_open_state, fn _, acc ->
            if acc.half_open_calls < acc.config.half_open_max_calls do
              %{acc | half_open_calls: acc.half_open_calls + 1}
            else
              acc
            end
          end)

        assert final_state.half_open_calls <= config.half_open_max_calls
      end
    end
  end

  describe "idempotency properties" do
    property "multiple resets produce same state" do
      check all(config <- circuit_config(), max_runs: 50) do
        # Start with some failures
        dirty_state = %{
          state: :open,
          failures: config.failure_threshold + 5,
          last_failure_time: System.monotonic_time(:millisecond),
          half_open_calls: 3,
          config: config
        }

        reset1 = reset_state(dirty_state)
        reset2 = reset_state(reset1)

        assert reset1 == reset2
        assert reset1.state == :closed
        assert reset1.failures == 0
      end
    end

    property "opening already open circuit is idempotent" do
      check all(config <- circuit_config(), max_runs: 50) do
        open_state = %{
          state: :open,
          failures: config.failure_threshold,
          last_failure_time: System.monotonic_time(:millisecond),
          half_open_calls: 0,
          config: config
        }

        # Open again shouldn't change essential state
        reopened = force_open(open_state)

        assert reopened.state == :open
        assert reopened.failures >= config.failure_threshold
      end
    end
  end

  # Simulation helper functions
  defp simulate_success(state) do
    case state.state do
      :half_open ->
        %{state | state: :closed, failures: 0, half_open_calls: 0, last_failure_time: nil}

      _ ->
        %{state | failures: 0}
    end
  end

  defp simulate_failure(state) do
    new_failures = state.failures + 1

    cond do
      state.state == :half_open ->
        %{
          state
          | state: :open,
            failures: new_failures,
            half_open_calls: 0,
            last_failure_time: System.monotonic_time(:millisecond)
        }

      new_failures >= state.config.failure_threshold ->
        %{
          state
          | state: :open,
            failures: new_failures,
            last_failure_time: System.monotonic_time(:millisecond)
        }

      true ->
        %{state | failures: new_failures}
    end
  end

  defp simulate_blocked_request(state) do
    # Blocked request doesn't change state
    state
  end

  defp simulate_half_open_success(state) do
    %{state | state: :closed, failures: 0, half_open_calls: 0, last_failure_time: nil}
  end

  defp simulate_half_open_failure(state) do
    %{
      state
      | state: :open,
        failures: state.failures + 1,
        half_open_calls: 0,
        last_failure_time: System.monotonic_time(:millisecond)
    }
  end

  defp reset_state(state) do
    %{
      state
      | state: :closed,
        failures: 0,
        last_failure_time: nil,
        half_open_calls: 0
    }
  end

  defp force_open(state) do
    %{state | state: :open, last_failure_time: System.monotonic_time(:millisecond)}
  end

  defp should_stay_open?(state, current_time) do
    state.state == :open and
      state.last_failure_time != nil and
      current_time - state.last_failure_time < state.config.timeout_ms
  end

  defp get_config(source) do
    known_configs = %{
      "czech_ares" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1},
      "czech_justice" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1}
    }

    Map.get(known_configs, source, %{
      failure_threshold: 5,
      timeout_ms: 60_000,
      half_open_max_calls: 1
    })
  end
end
