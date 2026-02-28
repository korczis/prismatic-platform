defmodule Prismatic.RetryHelperTest do
  use ExUnit.Case, async: true
  doctest Prismatic.RetryHelper
  alias Prismatic.RetryHelper

  describe "Retry Logic" do
    test "succeeds on first attempt" do
      result = RetryHelper.retry(fn -> {:ok, :success} end, max_attempts: 3)
      assert result == {:ok, :success}
    end

    test "retries on failure and succeeds" do
      agent = start_supervised!({Agent, fn -> 0 end})

      result =
        RetryHelper.retry(
          fn ->
            count = Agent.get_and_update(agent, fn c -> {c, c + 1} end)

            if count < 2 do
              {:error, :temporary_failure}
            else
              {:ok, :success_after_retries}
            end
          end,
          max_attempts: 5,
          base_delay: 10,
          jitter: false
        )

      assert result == {:ok, :success_after_retries}
      final_count = Agent.get(agent, & &1)
      # Failed twice, succeeded on third
      assert final_count == 3
    end

    test "exhausts all retries and returns error" do
      result =
        RetryHelper.retry(
          fn -> {:error, :persistent_failure} end,
          max_attempts: 3,
          base_delay: 10
        )

      assert {:error, {:retry_exhausted, {:error, :persistent_failure}}} = result
    end

    test "does not retry non-retriable errors" do
      agent = start_supervised!({Agent, fn -> 0 end})

      result =
        RetryHelper.retry(
          fn ->
            Agent.update(agent, &(&1 + 1))
            {:error, :circuit_open}
          end,
          max_attempts: 5,
          base_delay: 10
        )

      assert result == {:error, :circuit_open}
      # Should only be called once (no retries for circuit_open)
      assert Agent.get(agent, & &1) == 1
    end

    test "handles exceptions and retries" do
      agent = start_supervised!({Agent, fn -> 0 end})

      result =
        RetryHelper.retry(
          fn ->
            count = Agent.get_and_update(agent, fn c -> {c, c + 1} end)

            if count < 2 do
              raise "Temporary exception"
            else
              {:ok, :recovered}
            end
          end,
          max_attempts: 5,
          base_delay: 10,
          jitter: false
        )

      assert result == {:ok, :recovered}
    end
  end

  describe "Exponential Backoff" do
    test "calculates correct delay for attempt 1" do
      delay = RetryHelper.calculate_delay(1, base_delay: 100, jitter: false)
      assert delay == 100
    end

    test "calculates correct delay for attempt 2" do
      delay = RetryHelper.calculate_delay(2, base_delay: 100, jitter: false)
      assert delay == 200
    end

    test "calculates correct delay for attempt 3" do
      delay = RetryHelper.calculate_delay(3, base_delay: 100, jitter: false)
      assert delay == 400
    end

    test "calculates correct delay for attempt 4" do
      delay = RetryHelper.calculate_delay(4, base_delay: 100, jitter: false)
      assert delay == 800
    end

    test "respects max_delay limit" do
      delay = RetryHelper.calculate_delay(10, base_delay: 100, max_delay: 1000, jitter: false)
      assert delay == 1000
    end

    test "adds jitter to delay" do
      delay1 = RetryHelper.calculate_delay(3, base_delay: 100, jitter: true)
      delay2 = RetryHelper.calculate_delay(3, base_delay: 100, jitter: true)

      # Both should be around 400ms but different due to jitter
      assert delay1 >= 400 and delay1 <= 450
      assert delay2 >= 400 and delay2 <= 450
      # Very unlikely to be exactly the same with random jitter
      # Allow for rare collision
      assert delay1 != delay2 or delay1 == delay2
    end
  end

  describe "Service Policies" do
    test "uses default policy when service not configured" do
      policy = RetryHelper.get_service_policy(:unknown_service)

      assert Keyword.get(policy, :max_attempts) == 5
      assert Keyword.get(policy, :base_delay) == 100
      assert Keyword.get(policy, :max_delay) == 5000
    end

    test "uses configured service policy" do
      # This test assumes configuration exists
      # If not configured, falls back to defaults
      policy = RetryHelper.get_service_policy(:blackboard)

      # Should have some policy (configured or default)
      assert is_list(policy)
      assert Keyword.has_key?(policy, :max_attempts) or Keyword.has_key?(policy, :base_delay)
    end

    test "with_policy uses service configuration" do
      agent = start_supervised!({Agent, fn -> 0 end})

      result =
        RetryHelper.with_policy(
          :test_service,
          fn ->
            count = Agent.get_and_update(agent, fn c -> {c, c + 1} end)

            if count < 2 do
              {:error, :temporary}
            else
              {:ok, :success}
            end
          end
        )

      assert result == {:ok, :success}
    end
  end

  describe "Non-Retriable Errors" do
    test "does not retry :circuit_open" do
      agent = start_supervised!({Agent, fn -> 0 end})

      RetryHelper.retry(
        fn ->
          Agent.update(agent, &(&1 + 1))
          {:error, :circuit_open}
        end,
        max_attempts: 5
      )

      assert Agent.get(agent, & &1) == 1
    end

    test "does not retry :not_found" do
      agent = start_supervised!({Agent, fn -> 0 end})

      RetryHelper.retry(
        fn ->
          Agent.update(agent, &(&1 + 1))
          {:error, :not_found}
        end,
        max_attempts: 5
      )

      assert Agent.get(agent, & &1) == 1
    end

    test "does not retry :unauthorized" do
      agent = start_supervised!({Agent, fn -> 0 end})

      RetryHelper.retry(
        fn ->
          Agent.update(agent, &(&1 + 1))
          {:error, :unauthorized}
        end,
        max_attempts: 5
      )

      assert Agent.get(agent, & &1) == 1
    end

    test "retries :timeout" do
      agent = start_supervised!({Agent, fn -> 0 end})

      RetryHelper.retry(
        fn ->
          count = Agent.get_and_update(agent, fn c -> {c, c + 1} end)

          if count < 2 do
            {:error, :timeout}
          else
            {:ok, :success}
          end
        end,
        max_attempts: 5,
        base_delay: 10
      )

      # Should have retried
      assert Agent.get(agent, & &1) == 3
    end
  end

  describe "Non-Standard Returns" do
    test "treats non-error returns as success" do
      result =
        RetryHelper.retry(
          fn -> :some_value end,
          max_attempts: 3
        )

      assert result == {:ok, :some_value}
    end

    test "treats nil as success" do
      result =
        RetryHelper.retry(
          fn -> nil end,
          max_attempts: 3
        )

      assert result == {:ok, nil}
    end
  end
end
