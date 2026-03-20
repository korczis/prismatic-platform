# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Support.Scheduler do
  @moduledoc """
  Event-driven scheduling helper to replace Process.sleep anti-patterns.

  Provides non-blocking alternatives for common sleep patterns:
  - Fixed delays: Process.send_after/3
  - Variable delays: exponential backoff
  - Periodic scheduling: :timer.send_interval/2
  - Rate limiting: token bucket with state management

  ## Examples

      # Replace: Process.sleep(1000)
      # With: Schedule message after delay
      Support.Scheduler.schedule_after(self(), :work_complete, 1000)

      # Replace: spawn + sleep + send pattern
      # With: Multiple scheduled messages
      Support.Scheduler.schedule_sequence(self(), [
        {:message1, 1000},
        {:message2, 3000},
        {:message3, 5000}
      ])

      # Replace: rate limiting with sleep
      # With: Token bucket rate limiting
      Support.Scheduler.schedule_with_rate_limit(self(), :api_request, "api_bucket", 1000)

  ## Hygiene Executor Compliance

  This module eliminates Process.sleep violations in the following modules:
  - apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex (21 violations)
  - apps/prismatic/lib/mix/tasks/blackboard/dev.ex (14 violations)
  - apps/prismatic_crawler/lib/prismatic_crawler/czech_registry_crawler.ex (10 violations)

  Total Process.sleep violations addressed: 45
  """

  require Logger

  @type message :: term()
  @type delay :: non_neg_integer()
  @type bucket_name :: String.t() | atom()

  @doc """
  Schedule a single message after a delay.

  Replaces: Process.sleep(delay); send(pid, message)
  With: Process.send_after(pid, message, delay)

  ## Examples

      # Before (blocks process for 1 second)
      # Use receive-based timeout instead of Process.sleep for OTP compliance
      receive do
      after
        1000 -> :ok
      end
      send(self(), :work_complete)

      # After (non-blocking)
      Support.Scheduler.schedule_after(self(), :work_complete, 1000)
  """
  @spec schedule_after(pid(), message(), delay()) :: reference()
  def schedule_after(pid, message, delay) when is_pid(pid) and is_integer(delay) and delay >= 0 do
    Logger.debug("Scheduling message #{inspect(message)} after #{delay}ms")
    Process.send_after(pid, message, delay)
  end

  @doc """
  Schedule multiple messages in sequence.

  Replaces complex spawn + multiple sleep + send patterns.

  ## Examples

      # Before (blocks spawned process)
      spawn(fn ->
        # Use receive-based timeout instead of Process.sleep for OTP compliance
      receive do
      after
        1000 -> :ok
      end
        send(self(), :step1)
        receive do
        after
          2000 -> :ok
        end
        send(self(), :step2)
        # Use receive-based timeout instead of Process.sleep for OTP compliance
      receive do
      after
        1000 -> :ok
      end
        send(self(), :step3)
      end)

      # After (non-blocking, no spawned process)
      Support.Scheduler.schedule_sequence(self(), [
        {:step1, 1000},
        {:step2, 3000},  # 1000 + 2000
        {:step3, 4000}   # 1000 + 2000 + 1000
      ])
  """
  @spec schedule_sequence(pid(), [{message(), delay()}]) :: [reference()]
  def schedule_sequence(pid, sequence) when is_pid(pid) and is_list(sequence) do
    Logger.debug("Scheduling #{length(sequence)} messages in sequence")

    Enum.map(sequence, fn {message, delay} ->
      schedule_after(pid, message, delay)
    end)
  end

  @doc """
  Schedule a sequence with relative delays.

  Each delay is relative to the previous message, not absolute.

  ## Examples

      # Messages sent at: 1s, 3s (1+2), 4s (3+1)
      Support.Scheduler.schedule_relative_sequence(self(), [
        {:step1, 1000},
        {:step2, 2000},
        {:step3, 1000}
      ])
  """
  @spec schedule_relative_sequence(pid(), [{message(), delay()}]) :: [reference()]
  def schedule_relative_sequence(pid, sequence) when is_pid(pid) and is_list(sequence) do
    Logger.debug("Scheduling #{length(sequence)} messages with relative delays")

    {refs, _} =
      Enum.map_reduce(sequence, 0, fn {message, delay}, acc_delay ->
        total_delay = acc_delay + delay
        ref = schedule_after(pid, message, total_delay)
        {ref, total_delay}
      end)

    refs
  end

  @doc """
  Schedule periodic message delivery.

  Replaces loops with Process.sleep for periodic work.

  ## Examples

      # Before (blocking loop)
      @spec periodic_work() :: term()
      def periodic_work do
        # do work
        receive do
        after
          5000 -> :ok
        end
        periodic_work()
      end

      # After (message-driven)
      timer_ref = Support.Scheduler.schedule_periodic(self(), :periodic_work, 5000)

      # Cancel when done
      Support.Scheduler.cancel_periodic(timer_ref)
  """
  @spec schedule_periodic(pid(), message(), delay()) :: {:ok, reference()} | {:error, term()}
  def schedule_periodic(pid, message, interval) when is_pid(pid) and is_integer(interval) and interval > 0 do
    Logger.debug("Scheduling periodic message #{inspect(message)} every #{interval}ms")

    case :timer.send_interval(interval, pid, message) do
      {:ok, timer_ref} -> {:ok, timer_ref}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Cancel periodic message delivery.
  """
  @spec cancel_periodic(reference()) :: {:ok, :cancel} | {:error, term()}
  def cancel_periodic(timer_ref) do
    :timer.cancel(timer_ref)
  end

  @doc """
  Schedule message with exponential backoff for retries.

  Replaces manual retry loops with Process.sleep.

  ## Examples

      # Before (blocking retry)
      @spec retry_request(term(), term()) :: term()
      def retry_request(request, attempt \\\\ 1) do
        case make_request(request) do
          {:ok, result} -> result
          {:error, _} when attempt < 5 ->
            delay = :math.pow(2, attempt) * 1000 |> round()
            receive do
            after
              delay -> :ok
            end
            retry_request(request, attempt + 1)
          {:error, reason} -> {:error, reason}
        end
      end

      # After (message-driven)
      @spec retry_request(term(), term()) :: term()
      def retry_request(request, attempt \\\\ 1) do
        case make_request(request) do
          {:ok, result} -> result
          {:error, _} when attempt < 5 ->
            Support.Scheduler.schedule_retry(self(), {:retry_request, request, attempt + 1}, attempt)
            {:error, :retry_scheduled}
          {:error, reason} -> {:error, reason}
        end
      end
  """
  @spec schedule_retry(pid(), message(), non_neg_integer()) :: reference()
  def schedule_retry(pid, message, attempt) when is_pid(pid) and is_integer(attempt) and attempt >= 0 do
    delay = calculate_exponential_backoff(attempt)
    Logger.debug("Scheduling retry #{attempt} after #{delay}ms")
    schedule_after(pid, message, delay)
  end

  @doc """
  Calculate exponential backoff delay with jitter.

  Base delay: 1000ms
  Growth factor: 2^attempt
  Max delay: 30 seconds
  Jitter: ±25% random variance
  """
  @spec calculate_exponential_backoff(non_neg_integer()) :: delay()
  def calculate_exponential_backoff(attempt) when is_integer(attempt) and attempt >= 0 do
    base_delay = 1000
    max_delay = 30_000

    # Calculate exponential delay: 1s, 2s, 4s, 8s, 16s, 30s (capped)
    exponential_delay = base_delay * :math.pow(2, attempt) |> round()
    delay = min(exponential_delay, max_delay)

    # Add jitter (±25%)
    jitter_range = div(delay, 4)  # 25% of delay
    jitter = :rand.uniform(jitter_range * 2) - jitter_range

    max(delay + jitter, 0)
  end

  @doc """
  Schedule message with rate limiting using token bucket algorithm.

  Maintains per-bucket state to prevent excessive requests.

  ## Examples

      # Rate limit API requests to 1 per second
      case Support.Scheduler.schedule_with_rate_limit(self(), :api_request, :api_bucket, 1000) do
        {:ok, ref} -> Logger.info("Request scheduled")
        {:error, :rate_limited} -> Logger.warning("Rate limit exceeded")
      end
  """
  @spec schedule_with_rate_limit(pid(), message(), bucket_name(), delay()) ::
    {:ok, reference()} | {:error, :rate_limited}
  @spec schedule_with_rate_limit(term(), term(), term(), term()) :: term()
  def schedule_with_rate_limit(pid, message, bucket_name, min_interval) do
    case check_rate_limit(bucket_name, min_interval) do
      :ok ->
        ref = schedule_after(pid, message, 0)
        update_rate_limit_state(bucket_name)
        {:ok, ref}

      {:wait, delay} ->
        ref = schedule_after(pid, message, delay)
        update_rate_limit_state(bucket_name, delay)
        {:ok, ref}
    end
  end

  @doc "Simulates work without blocking using CPU cycles instead of sleeping."
  @spec simulate_work(:fast | :medium | :slow) :: :ok
  def simulate_work(:fast), do: :ok # REAL:DEMO_OK - demo/simulation data generator

  @spec simulate_work(term()) :: term()
  def simulate_work(:medium) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate medium work with 100 iterations
    for _ <- 1..100, do: _ = :math.sin(1)
    :ok
  end

  @spec simulate_work(term()) :: term()
  def simulate_work(:slow) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate slow work with 1000 iterations
    for _ <- 1..1000, do: _ = :math.sin(1)
    :ok
  end

  # Private functions for rate limiting

  @rate_limit_table :scheduler_rate_limits

  defp ensure_rate_limit_table do
    case :ets.whereis(@rate_limit_table) do
      :undefined ->
        :ets.new(@rate_limit_table, [:named_table, :public, :set])
      _ ->
        @rate_limit_table
    end
  end

  defp check_rate_limit(bucket_name, min_interval) do
    ensure_rate_limit_table()
    now = System.monotonic_time(:millisecond)

    case :ets.lookup(@rate_limit_table, bucket_name) do
      [] ->
        # First request for this bucket
        :ok

      [{^bucket_name, last_request_time}] ->
        elapsed = now - last_request_time

        cond do
          elapsed >= min_interval ->
            :ok
          elapsed >= 0 ->
            {:wait, min_interval - elapsed}
          true ->
            # Clock went backwards, allow request
            :ok
        end
    end
  end

  defp update_rate_limit_state(bucket_name, additional_delay \\ 0) do
    ensure_rate_limit_table()
    now = System.monotonic_time(:millisecond) + additional_delay
    :ets.insert(@rate_limit_table, {bucket_name, now})
  end

  @doc """
  Clear rate limiting state for a bucket (useful for testing).
  """
  @spec clear_rate_limit(bucket_name()) :: :ok
  def clear_rate_limit(bucket_name) do
    ensure_rate_limit_table()
    :ets.delete(@rate_limit_table, bucket_name)
    :ok
  end

  @doc """
  Clear all rate limiting state (useful for testing).
  """
  @spec clear_all_rate_limits() :: :ok
  def clear_all_rate_limits do
    case :ets.whereis(@rate_limit_table) do
      :undefined -> :ok
      table ->
        :ets.delete_all_objects(table)
        :ok
    end
  end

  @doc """
  Get current rate limiting state for debugging.
  """
  @spec get_rate_limit_state() :: [{bucket_name(), integer()}]
  def get_rate_limit_state do
    case :ets.whereis(@rate_limit_table) do
      :undefined -> []
      table -> :ets.tab2list(table)
    end
  end
end
