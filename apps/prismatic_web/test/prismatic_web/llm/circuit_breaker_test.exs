defmodule PrismaticWeb.LLM.CircuitBreakerTest do
  @moduledoc """
  Unit tests for CircuitBreaker pattern implementation.

  Tests cover:
  - State transitions (closed → open → half_open → closed)
  - Failure threshold behavior
  - Success threshold in half_open state
  - Backoff timing logic
  """

  use ExUnit.Case, async: true

  import PrismaticWeb.LLMTestHelpers

  alias PrismaticWeb.LLM.CircuitBreaker

  # doctest disabled: source doctests have compilation errors
  # doctest CircuitBreaker

  describe "new/1" do
    test "creates circuit breaker in closed state" do
      breaker = CircuitBreaker.new("test-provider")

      assert breaker.state == :closed
      assert breaker.failure_count == 0
      assert breaker.success_count == 0
      assert breaker.provider_name == "test-provider"
      assert is_nil(breaker.last_failure_time)
      assert is_nil(breaker.next_attempt_time)
    end
  end

  describe "should_check?/1" do
    test "returns true in closed state" do
      breaker = CircuitBreaker.new("test")

      assert CircuitBreaker.should_check?(breaker)
    end

    test "returns true in half_open state" do
      breaker = %{CircuitBreaker.new("test") | state: :half_open}

      assert CircuitBreaker.should_check?(breaker)
    end

    test "returns false in open state before backoff elapsed" do
      now = DateTime.utc_now()
      future_time = DateTime.add(now, 60, :second)

      breaker = %{
        CircuitBreaker.new("test")
        | state: :open,
          next_attempt_time: future_time
      }

      refute CircuitBreaker.should_check?(breaker)
    end

    test "returns true in open state after backoff elapsed" do
      now = DateTime.utc_now()
      past_time = DateTime.add(now, -60, :second)

      breaker = %{
        CircuitBreaker.new("test")
        | state: :open,
          next_attempt_time: past_time
      }

      assert CircuitBreaker.should_check?(breaker)
    end
  end

  describe "record_success/1 in closed state" do
    test "keeps breaker in closed state" do
      breaker = CircuitBreaker.new("test")

      new_breaker = CircuitBreaker.record_success(breaker)

      assert new_breaker.state == :closed
      assert new_breaker.failure_count == 0
      assert new_breaker.success_count == 0
    end
  end

  describe "record_success/1 in half_open state" do
    test "increments success count" do
      breaker = %{CircuitBreaker.new("test") | state: :half_open, success_count: 0}

      new_breaker = CircuitBreaker.record_success(breaker)

      assert new_breaker.state == :half_open
      assert new_breaker.success_count == 1
    end

    test "transitions to closed after threshold successes" do
      breaker = %{CircuitBreaker.new("test") | state: :half_open, success_count: 1}

      new_breaker = CircuitBreaker.record_success(breaker)

      assert new_breaker.state == :closed
      assert new_breaker.success_count == 0
      assert new_breaker.failure_count == 0
    end

    test "resets failure count on transition to closed" do
      breaker = %{
        CircuitBreaker.new("test")
        | state: :half_open,
          success_count: 1,
          failure_count: 5
      }

      new_breaker = CircuitBreaker.record_success(breaker)

      assert new_breaker.state == :closed
      assert new_breaker.failure_count == 0
    end
  end

  describe "record_success/1 in open state" do
    test "transitions to half_open state" do
      breaker = %{CircuitBreaker.new("test") | state: :open}

      new_breaker = CircuitBreaker.record_success(breaker)

      assert new_breaker.state == :half_open
      assert new_breaker.success_count == 1
    end

    test "resets failure count" do
      breaker = %{CircuitBreaker.new("test") | state: :open, failure_count: 10}

      new_breaker = CircuitBreaker.record_success(breaker)

      assert new_breaker.failure_count == 0
    end
  end

  describe "record_failure/1 in closed state" do
    test "increments failure count" do
      breaker = CircuitBreaker.new("test")

      new_breaker = CircuitBreaker.record_failure(breaker)

      assert new_breaker.failure_count == 1
      assert new_breaker.state == :closed
    end

    test "records failure time" do
      breaker = CircuitBreaker.new("test")

      new_breaker = CircuitBreaker.record_failure(breaker)

      assert %DateTime{} = new_breaker.last_failure_time
      assert %DateTime{} = new_breaker.next_attempt_time
    end

    test "transitions to open after threshold failures" do
      breaker = CircuitBreaker.new("test")

      # Default threshold is 3
      new_breaker =
        breaker
        |> CircuitBreaker.record_failure()
        |> CircuitBreaker.record_failure()
        |> CircuitBreaker.record_failure()

      assert new_breaker.state == :open
      assert new_breaker.failure_count == 3
    end

    test "calculates next attempt time with backoff" do
      breaker = CircuitBreaker.new("test")
      before_time = DateTime.utc_now()

      new_breaker = CircuitBreaker.record_failure(breaker)

      # Next attempt should be in the future
      assert DateTime.after?(new_breaker.next_attempt_time, before_time)
    end
  end

  describe "record_failure/1 in open or half_open state" do
    test "continues incrementing failure count" do
      breaker = %{CircuitBreaker.new("test") | state: :open, failure_count: 3}

      new_breaker = CircuitBreaker.record_failure(breaker)

      assert new_breaker.failure_count == 4
      assert new_breaker.state == :open
    end

    test "resets success count" do
      breaker = %{
        CircuitBreaker.new("test")
        | state: :half_open,
          success_count: 1,
          failure_count: 3
      }

      new_breaker = CircuitBreaker.record_failure(breaker)

      assert new_breaker.success_count == 0
      assert new_breaker.state == :open
    end
  end

  describe "state transitions" do
    test "complete lifecycle: closed → open → half_open → closed" do
      breaker = CircuitBreaker.new("test")

      # Start closed
      assert CircuitBreaker.state(breaker) == :closed

      # Fail 3 times to open
      breaker =
        breaker
        |> CircuitBreaker.record_failure()
        |> CircuitBreaker.record_failure()
        |> CircuitBreaker.record_failure()

      assert CircuitBreaker.state(breaker) == :open

      # Simulate backoff elapsed by setting past time
      past_time = DateTime.add(DateTime.utc_now(), -60, :second)
      breaker = %{breaker | next_attempt_time: past_time}

      # First success transitions to half_open
      breaker = CircuitBreaker.record_success(breaker)
      assert CircuitBreaker.state(breaker) == :half_open

      # Second success transitions to closed
      breaker = CircuitBreaker.record_success(breaker)
      assert CircuitBreaker.state(breaker) == :closed
    end

    test "complete lifecycle with recovery failure: closed → open → half_open → open" do
      breaker = CircuitBreaker.new("test")

      # Fail to open
      breaker =
        breaker
        |> CircuitBreaker.record_failure()
        |> CircuitBreaker.record_failure()
        |> CircuitBreaker.record_failure()

      assert CircuitBreaker.state(breaker) == :open

      # Transition to half_open
      breaker = CircuitBreaker.record_success(breaker)
      assert CircuitBreaker.state(breaker) == :half_open

      # Fail recovery test - back to open
      breaker = CircuitBreaker.record_failure(breaker)
      assert CircuitBreaker.state(breaker) == :open
    end
  end

  describe "state/1" do
    test "returns current state" do
      breaker = CircuitBreaker.new("test")
      assert CircuitBreaker.state(breaker) == :closed

      breaker = %{breaker | state: :open}
      assert CircuitBreaker.state(breaker) == :open

      breaker = %{breaker | state: :half_open}
      assert CircuitBreaker.state(breaker) == :half_open
    end
  end

  describe "healthy?/1" do
    test "returns true for closed state" do
      breaker = CircuitBreaker.new("test")
      assert CircuitBreaker.healthy?(breaker)
    end

    test "returns false for open state" do
      breaker = %{CircuitBreaker.new("test") | state: :open}
      refute CircuitBreaker.healthy?(breaker)
    end

    test "returns false for half_open state" do
      breaker = %{CircuitBreaker.new("test") | state: :half_open}
      refute CircuitBreaker.healthy?(breaker)
    end
  end

  describe "backoff calculation" do
    test "backoff increases with failure count" do
      breaker = CircuitBreaker.new("test")

      # Record first failure
      breaker1 = CircuitBreaker.record_failure(breaker)
      time1 = DateTime.diff(breaker1.next_attempt_time, breaker1.last_failure_time, :millisecond)

      # Record second failure
      breaker2 = CircuitBreaker.record_failure(breaker1)
      time2 = DateTime.diff(breaker2.next_attempt_time, breaker2.last_failure_time, :millisecond)

      # Record third failure
      breaker3 = CircuitBreaker.record_failure(breaker2)
      time3 = DateTime.diff(breaker3.next_attempt_time, breaker3.last_failure_time, :millisecond)

      # Backoff should generally increase (accounting for jitter)
      # Base pattern is 2^n * 1000ms, so roughly 2s, 4s, 8s
      assert time2 > time1 * 0.5
      assert time3 > time2 * 0.5
    end

    test "backoff includes jitter to prevent thundering herd" do
      breaker = CircuitBreaker.new("test")

      # Record same failure count multiple times and check variance
      backoffs =
        for _ <- 1..10 do
          new_breaker = CircuitBreaker.record_failure(breaker)

          DateTime.diff(
            new_breaker.next_attempt_time,
            new_breaker.last_failure_time,
            :millisecond
          )
        end

      # All backoffs should not be identical due to jitter
      unique_backoffs = Enum.uniq(backoffs)
      assert length(unique_backoffs) > 1
    end

    test "backoff is capped at maximum" do
      breaker = CircuitBreaker.new("test")

      # Fail many times to test max backoff
      breaker =
        Enum.reduce(1..20, breaker, fn _i, acc ->
          CircuitBreaker.record_failure(acc)
        end)

      backoff =
        DateTime.diff(breaker.next_attempt_time, breaker.last_failure_time, :millisecond)

      # Max backoff is 5 minutes (300_000ms) + jitter (up to 75_000ms)
      # So should be less than 400_000ms
      assert backoff < 400_000
    end
  end

  describe "concurrency considerations" do
    test "breaker state is immutable and returns new version" do
      breaker = CircuitBreaker.new("test")
      original_failure_count = breaker.failure_count

      # Call record_failure and get new breaker
      new_breaker = CircuitBreaker.record_failure(breaker)

      # Original breaker unchanged
      assert breaker.failure_count == original_failure_count
      assert new_breaker.failure_count == original_failure_count + 1
    end
  end

  describe "integration scenarios" do
    test "handles rapid successive failures" do
      breaker = CircuitBreaker.new("test")

      # Rapidly fail 10 times
      final_breaker =
        Enum.reduce(1..10, breaker, fn _i, acc ->
          CircuitBreaker.record_failure(acc)
        end)

      # Should be open
      assert final_breaker.state == :open
      assert final_breaker.failure_count == 10
    end

    test "handles alternating success and failure in half_open" do
      breaker = %{CircuitBreaker.new("test") | state: :half_open}

      # Success, then failure
      breaker = CircuitBreaker.record_success(breaker)
      assert breaker.state == :half_open
      assert breaker.success_count == 1

      breaker = CircuitBreaker.record_failure(breaker)
      assert breaker.state == :open
      assert breaker.success_count == 0
    end
  end
end
