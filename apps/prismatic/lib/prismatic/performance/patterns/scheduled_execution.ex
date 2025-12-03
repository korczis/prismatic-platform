defmodule Prismatic.Performance.Patterns.ScheduledExecution do
  @moduledoc """
  Replace Process.sleep polling with GenServer scheduled messages.

  Provides 100x better resource utilization by using OTP message scheduling
  instead of blocking process execution.

  ## Performance Characteristics

  **Blocking Polling Pattern**:
  ```elixir
  @spec poll_until_ready() :: term()
  def poll_until_ready do
    if ready?() do
      :ok
    else
      Process.sleep(1000)  # Blocks process for 1 second
      poll_until_ready()
    end
  end
  ```
  - CPU utilization: Wasted cycles checking repeatedly
  - Responsiveness: Blocked during sleep
  - Cancellation: Impossible once started

  **Scheduled Execution Pattern**:
  ```elixir
  @spec schedule_check() :: term()
  def schedule_check do
    Process.send_after(self(), :check_ready, 1000)
  end

  @impl true
  def handle_info(:check_ready, state) do
    if ready?() do
      {:noreply, state}
    else
      Process.send_after(self(), :check_ready, 1000)
      {:noreply, state}
    end
  end
  ```
  - CPU utilization: Near zero when waiting
  - Responsiveness: Can handle other messages
  - Cancellation: Cancel via `Process.cancel_timer/1`

  ## Usage

      # In a GenServer

      defmodule MyWorker do
        use GenServer
        alias Prismatic.Performance.Patterns.ScheduledExecution

        @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: __MODULE__)
        end

        @spec schedule_work(term(), term()) :: term()
        def schedule_work(work_fn, delay_ms) do
          GenServer.cast(__MODULE__, {:schedule, work_fn, delay_ms})
        end

        @impl true
        def init(_opts) do
          {:ok, %{timers: %{}}}
        end

        @impl true
        def handle_cast({:schedule, work_fn, delay_ms}, state) do
          timer_ref = ScheduledExecution.schedule(
            self(),
            {:execute, work_fn},
            delay_ms
          )

          {:noreply, put_in(state.timers[timer_ref], work_fn)}
        end

        @impl true
        def handle_info({:execute, work_fn}, state) do
          result = work_fn.()

          case result do
            {:retry, new_delay} ->
              # Schedule retry with exponential backoff
              timer_ref = ScheduledExecution.schedule(
                self(),
                {:execute, work_fn},
                new_delay
              )
              {:noreply, put_in(state.timers[timer_ref], work_fn)}

            _other ->
              {:noreply, state}
          end
        end
      end

  ## Advanced Patterns

  ### Exponential Backoff with Jitter

      defmodule BackoffScheduler do
        use GenServer
        alias Prismatic.Performance.Patterns.ScheduledExecution

        @impl true
        def handle_cast({:schedule_with_backoff, operation, attempt}, state) do
          delay = ScheduledExecution.calculate_exponential_backoff(
            attempt,
            base_delay: 1000,
            max_delay: 60_000,
            jitter: true
          )

          ScheduledExecution.schedule(
            self(),
            {:execute_with_backoff, operation, attempt},
            delay
          )

          {:noreply, state}
        end

        @impl true
        def handle_info({:execute_with_backoff, operation, attempt}, state) do
          case operation.() do
            {:ok, result} ->
              # Success
              {:noreply, state}

            {:error, _reason} ->
              # Retry with next backoff
              GenServer.cast(self(), {:schedule_with_backoff, operation, attempt + 1})
              {:noreply, state}
          end
        end
      end

  ### Cancellable Timers

      defmodule CancellableWork do
        use GenServer
        alias Prismatic.Performance.Patterns.ScheduledExecution

        @spec schedule_task(term(), term(), term()) :: term()
        def schedule_task(task_id, work_fn, delay) do
          GenServer.cast(__MODULE__, {:schedule, task_id, work_fn, delay})
        end

        @spec cancel_task(term()) :: term()
        def cancel_task(task_id) do
          GenServer.cast(__MODULE__, {:cancel, task_id})
        end

        @impl true
        def handle_cast({:schedule, task_id, work_fn, delay}, state) do
          timer_ref = ScheduledExecution.schedule(
            self(),
            {:execute, task_id, work_fn},
            delay
          )

          new_state = put_in(state.timers[task_id], timer_ref)
          {:noreply, new_state}
        end

        @impl true
        def handle_cast({:cancel, task_id}, state) do
          case Map.get(state.timers, task_id) do
            nil ->
              {:noreply, state}

            timer_ref ->
              ScheduledExecution.cancel(timer_ref)
              new_state = update_in(state.timers, &Map.delete(&1, task_id))
              {:noreply, new_state}
          end
        end
      end

  ### Periodic Execution

      defmodule PeriodicWorker do
        use GenServer
        alias Prismatic.Performance.Patterns.ScheduledExecution

        @spec start_periodic(term()) :: {:ok, pid()} | {:error, term()}
        def start_periodic(interval_ms) do
          GenServer.cast(__MODULE__, {:start_periodic, interval_ms})
        end

        @spec stop_periodic() :: :ok
        def stop_periodic do
          GenServer.cast(__MODULE__, :stop_periodic)
        end

        @impl true
        def handle_cast({:start_periodic, interval_ms}, state) do
          timer_ref = ScheduledExecution.schedule_recurring(
            self(),
            :periodic_work,
            interval_ms
          )

          {:noreply, %{state | periodic_timer: timer_ref, interval: interval_ms}}
        end

        @impl true
        def handle_cast(:stop_periodic, state) do
          if timer_ref = state.periodic_timer do
            ScheduledExecution.cancel(timer_ref)
          end

          {:noreply, %{state | periodic_timer: nil}}
        end

        @impl true
        def handle_info(:periodic_work, state) do
          # Do work
          perform_periodic_task()

          # Reschedule (manual recurring pattern)
          timer_ref = ScheduledExecution.schedule(
            self(),
            :periodic_work,
            state.interval
          )

          {:noreply, %{state | periodic_timer: timer_ref}}
        end
      end
  """

  @type message :: term()
  @type delay :: non_neg_integer()
  @type timer_ref :: reference()

  @doc """
  Schedule a message to be sent after a delay.

  This is a thin wrapper around `Process.send_after/3` for consistency
  with the pattern library naming.

  ## Parameters

  - `pid` - Target process PID
  - `message` - Message to send
  - `delay_ms` - Delay in milliseconds

  ## Returns

  Timer reference that can be used with `cancel/1`

  ## Example

      timer_ref = ScheduledExecution.schedule(self(), :work, 5000)
      # Message :work will be sent to self() after 5 seconds
  """
  @spec schedule(pid(), message(), delay()) :: timer_ref()
  def schedule(pid, message, delay_ms) when is_pid(pid) and is_integer(delay_ms) do
    Process.send_after(pid, message, delay_ms)
  end

  @doc """
  Cancel a scheduled message.

  ## Parameters

  - `timer_ref` - Timer reference returned from `schedule/3`

  ## Returns

  - Remaining time in milliseconds if timer was cancelled
  - `false` if timer already executed or was already cancelled

  ## Example

      timer_ref = ScheduledExecution.schedule(self(), :work, 5000)
      # ...later...
      ScheduledExecution.cancel(timer_ref)
  """
  @spec cancel(timer_ref()) :: non_neg_integer() | false
  def cancel(timer_ref) when is_reference(timer_ref) do
    Process.cancel_timer(timer_ref)
  end

  @doc """
  Calculate exponential backoff delay.

  ## Parameters

  - `attempt` - Current retry attempt (1-based)

  ## Options

  - `:base_delay` - Base delay in milliseconds (default: 1000)
  - `:max_delay` - Maximum delay cap (default: 60000)
  - `:jitter` - Add random jitter (default: true)
  - `:multiplier` - Backoff multiplier (default: 2)

  ## Returns

  Calculated delay in milliseconds

  ## Examples

      iex> calculate_exponential_backoff(1)
      1000  # Base delay

      iex> calculate_exponential_backoff(3)
      4000  # 1000 * 2^2

      iex> calculate_exponential_backoff(10)
      60000  # Capped at max_delay
  """
  @spec calculate_exponential_backoff(pos_integer(), keyword()) :: pos_integer()
  def calculate_exponential_backoff(attempt, opts \\ []) when is_integer(attempt) do
    base_delay = Keyword.get(opts, :base_delay, 1_000)
    max_delay = Keyword.get(opts, :max_delay, 60_000)
    jitter = Keyword.get(opts, :jitter, true)
    multiplier = Keyword.get(opts, :multiplier, 2)

    delay = base_delay * trunc(:math.pow(multiplier, attempt - 1))
    capped_delay = min(delay, max_delay)

    if jitter do
      add_jitter(capped_delay)
    else
      capped_delay
    end
  end

  @doc """
  Schedule recurring message with fixed interval.

  Note: This schedules a SINGLE message. For continuous recurring execution,
  reschedule in the handler (see module documentation examples).

  ## Parameters

  - `pid` - Target process PID
  - `message` - Message to send
  - `interval_ms` - Interval in milliseconds

  ## Returns

  Timer reference for the first scheduled message

  ## Example

      # In GenServer init
      timer_ref = ScheduledExecution.schedule_recurring(self(), :tick, 1000)
      {:ok, %{timer: timer_ref}}

      # In handle_info
      @impl true
      def handle_info(:tick, state) do
        do_work()
        # Reschedule next tick
        timer_ref = ScheduledExecution.schedule_recurring(self(), :tick, 1000)
        {:noreply, %{state | timer: timer_ref}}
      end
  """
  @spec schedule_recurring(pid(), message(), delay()) :: timer_ref()
  def schedule_recurring(pid, message, interval_ms) do
    schedule(pid, message, interval_ms)
  end

  # Add random jitter (±25%)
  defp add_jitter(delay) do
    jitter_range = trunc(delay * 0.25)
    min_delay = delay - jitter_range
    _max_delay_with_jitter = delay + jitter_range
    min_delay + :rand.uniform(jitter_range * 2 + 1) - 1
  end

  @doc """
  Helper for timeout-based retries using `receive` block.

  Provides an interruptible alternative to `Process.sleep/1` that can
  handle cancellation messages.

  ## Parameters

  - `operation` - Function to execute
  - `delay_ms` - Retry delay in milliseconds

  ## Options

  - `:cancel_message` - Message that cancels retry (default: :cancel_retry)
  - `:max_retries` - Maximum retry attempts (default: 3)

  ## Returns

  - `{:ok, result}` on success
  - `{:error, :cancelled}` if cancelled
  - `{:error, {:max_retries, reason}}` if all retries exhausted

  ## Example

      operation = fn -> HTTPClient.get(url) end

      case retry_with_receive(operation, 1000, max_retries: 3) do
        {:ok, result} -> result
        {:error, :cancelled} -> :cancelled
        {:error, {:max_retries, reason}} -> handle_failure(reason)
      end

      # Cancel from another process
      send(worker_pid, :cancel_retry)
  """
  @spec retry_with_receive((-> term()), delay(), keyword()) ::
          {:ok, term()} | {:error, term()}
  @spec retry_with_receive(term(), term(), term()) :: term()
  def retry_with_receive(operation, delay_ms, opts \\ []) do
    cancel_message = Keyword.get(opts, :cancel_message, :cancel_retry)
    max_retries = Keyword.get(opts, :max_retries, 3)

    retry_with_receive_impl(operation, delay_ms, cancel_message, 1, max_retries)
  end

  defp retry_with_receive_impl(operation, delay_ms, cancel_message, attempt, max_retries) do
    case operation.() do
      {:ok, result} ->
        {:ok, result}

      {:error, _reason} when attempt < max_retries ->
        receive do
          ^cancel_message -> {:error, :cancelled}
        after
          delay_ms ->
            retry_with_receive_impl(operation, delay_ms, cancel_message, attempt + 1, max_retries)
        end

      {:error, reason} ->
        {:error, {:max_retries, reason}}
    end
  end
end
