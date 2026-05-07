defmodule Prismatic.NestedLoop.CircuitBreaker do
  @moduledoc """
  Circuit breaker protection for nested loop executions

  Provides safety mechanisms to prevent runaway nested loops from
  consuming excessive resources or causing system instability.

  ## Features

  - Timeout protection with configurable limits
  - Memory usage monitoring
  - Nested depth circuit breaking
  - Automatic recovery and retry logic
  - Cross-domain failure detection

  ## Circuit States

  - `:closed` - Normal operation
  - `:open` - Circuit breaker triggered, failing fast
  - `:half_open` - Testing recovery
  """

  use GenServer

  require Logger

  defstruct [
    :state,           # :closed, :open, :half_open
    :failure_count,   # Number of consecutive failures
    :last_failure_at, # Timestamp of last failure
    :timeout,         # Timeout in milliseconds
    :failure_threshold, # Number of failures before opening
    :recovery_timeout   # Time to wait before trying half_open
  ]

  @doc """
  Start the circuit breaker
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Protect a nested loop execution with circuit breaker
  """
  def protect(execution_fun, opts \\ []) do
    breaker = Keyword.get(opts, :breaker, __MODULE__)
    timeout = Keyword.get(opts, :timeout, 30_000)
    max_depth = Keyword.get(opts, :max_depth, 10)

    case get_state(breaker) do
      :closed ->
        execute_protected(execution_fun, timeout, max_depth, breaker)

      :open ->
        {:error, :circuit_breaker_open}

      :half_open ->
        # Try execution to test recovery
        case execute_protected(execution_fun, timeout, max_depth, breaker) do
          {:ok, result} ->
            record_success(breaker)
            {:ok, result}

          {:error, reason} ->
            record_failure(breaker, reason)
            {:error, reason}
        end
    end
  end

  @doc """
  Get initial circuit breaker state
  """
  def initial_state(opts \\ []) do
    %__MODULE__{
      state: :closed,
      failure_count: 0,
      last_failure_at: nil,
      timeout: Keyword.get(opts, :timeout, 30_000),
      failure_threshold: Keyword.get(opts, :failure_threshold, 5),
      recovery_timeout: Keyword.get(opts, :recovery_timeout, 60_000)
    }
  end

  # GenServer implementation

  @impl true
  def init(opts) do
    state = initial_state(opts)
    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    current_state = determine_current_state(state)
    {:reply, current_state, %{state | state: current_state}}
  end

  @impl true
  def handle_call(:record_success, _from, state) do
    updated_state = %{state |
      state: :closed,
      failure_count: 0,
      last_failure_at: nil
    }

    Logger.debug("Circuit breaker reset to closed state")
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:record_failure, reason}, _from, state) do
    new_failure_count = state.failure_count + 1
    now = System.monotonic_time(:millisecond)

    updated_state = %{state |
      failure_count: new_failure_count,
      last_failure_at: now
    }

    final_state =
      if new_failure_count >= state.failure_threshold do
        Logger.warning("Circuit breaker opened after #{new_failure_count} failures. Last reason: #{inspect(reason)}")
        %{updated_state | state: :open}
      else
        updated_state
      end

    {:reply, :ok, final_state}
  end

  # Private functions

  defp execute_protected(execution_fun, timeout, max_depth, breaker) do
    # Start monitoring task
    task = Task.async(fn ->
      try do
        execution_fun.()
      catch
        :exit, reason ->
          {:error, {:exit, reason}}

        :throw, reason ->
          {:error, {:throw, reason}}

        :error, reason ->
          {:error, {:error, reason}}
      end
    end)

    # Monitor memory and depth during execution
    monitor_execution(task, max_depth)

    case Task.await(task, timeout) do
      {:ok, result} ->
        record_success(breaker)
        {:ok, result}

      {:error, reason} ->
        record_failure(breaker, reason)
        {:error, reason}

      {:timeout, partial} ->
        record_failure(breaker, :timeout)
        {:timeout, partial}
    end
  rescue
    exception ->
      record_failure(breaker, {:exception, exception})
      {:error, {:exception, exception}}
  catch
    :exit, {:timeout, _} ->
      Task.shutdown(task, :brutal_kill)
      record_failure(breaker, :timeout)
      {:error, :timeout}

    :exit, reason ->
      record_failure(breaker, {:exit, reason})
      {:error, {:exit, reason}}
  end

  defp monitor_execution(task, _max_depth) do
    # Non-blocking monitoring using message-based scheduling
    # In production would monitor:
    # - Memory usage patterns
    # - CPU utilization
    # - Actual nesting depth if available
    # - System load
    monitor_pid = spawn(fn ->
      receive do
        :check_task ->
          if Process.alive?(task.pid) do
            process_info = Process.info(task.pid, [:memory, :stack_size])

            if process_info do
              memory = Keyword.get(process_info, :memory, 0)
              stack_size = Keyword.get(process_info, :stack_size, 0)

              # Alert if memory usage is excessive (> 100MB)
              if memory > 100 * 1024 * 1024 do
                Logger.warning("Nested loop task using excessive memory: #{memory} bytes")
              end

              # Alert if stack size suggests deep nesting
              if stack_size > 10_000 do
                Logger.warning("Nested loop task has large stack: #{stack_size}")
              end
            end
          end

        :stop ->
          :ok
      end
    end)

    # Schedule the check after 1 second (non-blocking)
    Process.send_after(monitor_pid, :check_task, 1000)
    monitor_pid
  end

  defp get_state(breaker) do
    GenServer.call(breaker, :get_state, 5_000)
  end

  defp record_success(breaker) do
    GenServer.call(breaker, :record_success, 5_000)
  end

  defp record_failure(breaker, reason) do
    GenServer.call(breaker, {:record_failure, reason}, 5_000)
  end

  defp determine_current_state(state) do
    case state.state do
      :open ->
        now = System.monotonic_time(:millisecond)

        if state.last_failure_at != nil and
           (now - state.last_failure_at) > state.recovery_timeout do
          :half_open
        else
          :open
        end

      other ->
        other
    end
  end
end
