defmodule PrismaticAgents.RetryTest do
  @moduledoc """
  Comprehensive tests for PrismaticAgents.Retry module.

  Tests cover:
  - Basic retry functionality
  - Exponential backoff calculation
  - Jitter application
  - Timeout handling
  - Circuit breaker integration
  - Telemetry events
  - Configuration options
  """

  use ExUnit.Case, async: true

  alias PrismaticAgents.Retry
  alias PrismaticAgents.Retry.Config

  describe "with_retry/2" do
    test "returns success on first attempt" do
      result = Retry.with_retry(fn -> {:ok, "success"} end)
      assert result == {:ok, "success"}
    end

    test "retries on retryable error and succeeds" do
      # Use agent to track call count
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      result = Retry.with_retry(
        fn ->
          count = Agent.get_and_update(counter, fn n -> {n, n + 1} end)

          if count < 2 do
            {:error, :timeout}
          else
            {:ok, "success after retries"}
          end
        end,
        max_retries: 3,
        base_delay: 10,
        timeout: 1_000
      )

      Agent.stop(counter)

      assert result == {:ok, "success after retries"}
    end

    test "fails after max retries exceeded" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      result = Retry.with_retry(
        fn ->
          Agent.update(counter, &(&1 + 1))
          {:error, :timeout}
        end,
        max_retries: 2,
        base_delay: 10,
        timeout: 1_000
      )

      final_count = Agent.get(counter, & &1)
      Agent.stop(counter)

      assert result == {:error, :max_retries_exceeded}
      # Initial attempt + 2 retries = 3 total attempts
      assert final_count == 3
    end

    test "does not retry on non-retryable error" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      result = Retry.with_retry(
        fn ->
          Agent.update(counter, &(&1 + 1))
          {:error, :not_found}
        end,
        max_retries: 3,
        base_delay: 10,
        timeout: 1_000,
        retryable_errors: [:timeout, :connection_refused]
      )

      final_count = Agent.get(counter, & &1)
      Agent.stop(counter)

      assert result == {:error, :not_found}
      # Only 1 attempt, no retries
      assert final_count == 1
    end

    test "respects custom retryable_errors" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      result = Retry.with_retry(
        fn ->
          count = Agent.get_and_update(counter, fn n -> {n, n + 1} end)

          if count < 1 do
            {:error, :custom_error}
          else
            {:ok, "success"}
          end
        end,
        max_retries: 3,
        base_delay: 10,
        timeout: 1_000,
        retryable_errors: [:custom_error]
      )

      Agent.stop(counter)

      assert result == {:ok, "success"}
    end

    test "handles exceptions gracefully" do
      result = Retry.with_retry(
        fn ->
          raise "boom"
        end,
        max_retries: 0,
        timeout: 1_000
      )

      assert {:error, {:error, %RuntimeError{message: "boom"}, _stacktrace}} = result
    end
  end

  describe "execute_with_timeout/2" do
    test "returns result within timeout" do
      result = Retry.execute_with_timeout(
        fn -> {:ok, "quick"} end,
        1_000
      )

      assert result == {:ok, "quick"}
    end

    test "returns timeout error when operation exceeds timeout" do
      result = Retry.execute_with_timeout(
        fn ->
          # Use receive to wait instead of Process.sleep
          receive do
            :never -> :ok
          after
            500 -> :ok
          end
          {:ok, "slow"}
        end,
        100
      )

      assert result == {:error, :timeout}
    end

    test "handles exceptions during execution" do
      result = Retry.execute_with_timeout(
        fn -> raise "error" end,
        1_000
      )

      assert {:error, {:error, %RuntimeError{}, _}} = result
    end

    test "handles throw during execution" do
      result = Retry.execute_with_timeout(
        fn -> throw(:thrown_value) end,
        1_000
      )

      assert {:error, {:throw, :thrown_value, _}} = result
    end
  end

  describe "calculate_delay/2" do
    test "returns base_delay for first attempt" do
      config = %Config{
        max_retries: 3,
        base_delay: 1_000,
        max_delay: 30_000,
        timeout: 30_000,
        jitter: 0.0,
        agent_type: nil,
        retryable_errors: []
      }

      delay = Retry.calculate_delay(config, 0)

      assert delay == 1_000
    end

    test "doubles delay for each subsequent attempt" do
      config = %Config{
        max_retries: 3,
        base_delay: 1_000,
        max_delay: 30_000,
        timeout: 30_000,
        jitter: 0.0,
        agent_type: nil,
        retryable_errors: []
      }

      delay_0 = Retry.calculate_delay(config, 0)
      delay_1 = Retry.calculate_delay(config, 1)
      delay_2 = Retry.calculate_delay(config, 2)

      assert delay_0 == 1_000
      assert delay_1 == 2_000
      assert delay_2 == 4_000
    end

    test "caps delay at max_delay" do
      config = %Config{
        max_retries: 10,
        base_delay: 1_000,
        max_delay: 5_000,
        timeout: 30_000,
        jitter: 0.0,
        agent_type: nil,
        retryable_errors: []
      }

      delay = Retry.calculate_delay(config, 10)

      # 1000 * 2^10 = 1024000, but capped at 5000
      assert delay == 5_000
    end

    test "applies jitter within expected range" do
      config = %Config{
        max_retries: 3,
        base_delay: 1_000,
        max_delay: 30_000,
        timeout: 30_000,
        jitter: 0.5,
        agent_type: nil,
        retryable_errors: []
      }

      # Run multiple times to test randomness range
      delays = for _ <- 1..100, do: Retry.calculate_delay(config, 0)

      # With 50% jitter, delays should be between 500 and 1500
      assert Enum.all?(delays, fn d -> d >= 500 and d <= 1500 end)
      # Should have some variance
      assert Enum.min(delays) != Enum.max(delays)
    end

    test "handles zero jitter" do
      config = %Config{
        max_retries: 3,
        base_delay: 1_000,
        max_delay: 30_000,
        timeout: 30_000,
        jitter: 0.0,
        agent_type: nil,
        retryable_errors: []
      }

      delays = for _ <- 1..10, do: Retry.calculate_delay(config, 0)

      # All delays should be exactly base_delay
      assert Enum.all?(delays, fn d -> d == 1_000 end)
    end
  end

  describe "retryable_error?/2" do
    test "returns true for atom in retryable list" do
      assert Retry.retryable_error?(:timeout, [:timeout, :connection_refused])
    end

    test "returns true for error tuple with retryable reason" do
      assert Retry.retryable_error?({:error, :timeout}, [:timeout, :connection_refused])
    end

    test "returns false for atom not in retryable list" do
      refute Retry.retryable_error?(:not_found, [:timeout, :connection_refused])
    end

    test "returns false for error tuple with non-retryable reason" do
      refute Retry.retryable_error?({:error, :not_found}, [:timeout, :connection_refused])
    end

    test "returns false for non-atom errors" do
      refute Retry.retryable_error?({:error, "string error"}, [:timeout])
      refute Retry.retryable_error?({:error, %{key: "value"}}, [:timeout])
    end

    test "handles empty retryable list" do
      refute Retry.retryable_error?(:timeout, [])
    end
  end

  describe "get_agent_timeout/1" do
    test "returns default timeout for nil agent_type" do
      timeout = Retry.get_agent_timeout(nil)

      # Default is 30_000
      assert timeout == 30_000
    end

    test "returns default timeout for unknown agent_type" do
      timeout = Retry.get_agent_timeout("unknown_type")

      assert timeout == 30_000
    end
  end

  describe "Config struct" do
    test "enforces required keys" do
      assert_raise ArgumentError, fn ->
        struct!(Config, %{})
      end
    end

    test "creates valid config with all required fields" do
      config = %Config{
        max_retries: 5,
        base_delay: 1_000,
        max_delay: 30_000,
        timeout: 60_000,
        jitter: 0.3,
        agent_type: "osint",
        retryable_errors: [:timeout]
      }

      assert config.max_retries == 5
      assert config.base_delay == 1_000
      assert config.agent_type == "osint"
    end
  end

  describe "telemetry events" do
    setup do
      # Attach telemetry handler for tests
      ref = make_ref()
      test_pid = self()

      handler_id = "test-handler-#{inspect(ref)}"

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_agents, :retry, :attempt],
          [:prismatic_agents, :retry, :success],
          [:prismatic_agents, :retry, :failure],
          [:prismatic_agents, :retry, :timeout],
          [:prismatic_agents, :retry, :circuit_open]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      :ok
    end

    test "emits success event on successful operation" do
      Retry.with_retry(fn -> {:ok, "success"} end, base_delay: 10, timeout: 1_000)

      assert_receive {:telemetry_event, [:prismatic_agents, :retry, :success], measurements, _metadata}
      assert is_integer(measurements.total_duration_ms)
      assert measurements.attempts == 1
    end

    test "emits attempt events on retries" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      Retry.with_retry(
        fn ->
          count = Agent.get_and_update(counter, fn n -> {n, n + 1} end)

          if count < 2 do
            {:error, :timeout}
          else
            {:ok, "success"}
          end
        end,
        max_retries: 3,
        base_delay: 10,
        timeout: 1_000
      )

      Agent.stop(counter)

      # Should receive attempt events for retries
      assert_receive {:telemetry_event, [:prismatic_agents, :retry, :attempt], %{attempt: 1}, _}
      assert_receive {:telemetry_event, [:prismatic_agents, :retry, :attempt], %{attempt: 2}, _}
      assert_receive {:telemetry_event, [:prismatic_agents, :retry, :success], _, _}
    end

    test "emits failure event when max retries exceeded" do
      Retry.with_retry(
        fn -> {:error, :timeout} end,
        max_retries: 1,
        base_delay: 10,
        timeout: 1_000
      )

      assert_receive {:telemetry_event, [:prismatic_agents, :retry, :failure], measurements, metadata}
      assert metadata.reason == :max_retries_exceeded
      assert is_integer(measurements.total_duration_ms)
    end

    test "emits timeout event when operation times out" do
      Retry.execute_with_timeout(
        fn ->
          receive do
            :never -> :ok
          after
            500 -> :ok
          end
          {:ok, "slow"}
        end,
        50
      )

      assert_receive {:telemetry_event, [:prismatic_agents, :retry, :timeout], %{timeout_ms: 50}, _}
    end
  end

  describe "with_retry_and_circuit_breaker/3" do
    test "proceeds with retry when circuit breaker not found" do
      result = Retry.with_retry_and_circuit_breaker(
        :nonexistent_circuit,
        fn -> {:ok, "success"} end,
        timeout: 1_000
      )

      assert result == {:ok, "success"}
    end
  end

  describe "integration scenarios" do
    test "handles intermittent failures with eventual success" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      result = Retry.with_retry(
        fn ->
          count = Agent.get_and_update(counter, fn n -> {n, n + 1} end)

          case count do
            0 -> {:error, :connection_refused}
            1 -> {:error, :timeout}
            _ -> {:ok, "recovered"}
          end
        end,
        max_retries: 5,
        base_delay: 10,
        timeout: 1_000
      )

      Agent.stop(counter)

      assert result == {:ok, "recovered"}
    end

    test "mixed retryable and non-retryable errors" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      # First call returns retryable error, second returns non-retryable
      result = Retry.with_retry(
        fn ->
          count = Agent.get_and_update(counter, fn n -> {n, n + 1} end)

          case count do
            0 -> {:error, :timeout}
            _ -> {:error, :permanent_failure}
          end
        end,
        max_retries: 5,
        base_delay: 10,
        timeout: 1_000,
        retryable_errors: [:timeout]
      )

      final_count = Agent.get(counter, & &1)
      Agent.stop(counter)

      # Should stop at permanent_failure, not retry
      assert result == {:error, :permanent_failure}
      assert final_count == 2
    end

    test "respects timeout per attempt" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      start_time = System.monotonic_time(:millisecond)

      result = Retry.with_retry(
        fn ->
          Agent.update(counter, &(&1 + 1))
          # Simulate slow operation
          receive do
            :never -> :ok
          after
            200 -> :ok
          end
          {:ok, "slow"}
        end,
        max_retries: 2,
        base_delay: 10,
        timeout: 50  # Each attempt times out at 50ms
      )

      elapsed = System.monotonic_time(:millisecond) - start_time

      final_count = Agent.get(counter, & &1)
      Agent.stop(counter)

      assert result == {:error, :max_retries_exceeded}
      # 3 attempts * ~50ms timeout + delays < 500ms reasonable
      assert elapsed < 1_000
      assert final_count == 3
    end
  end
end
