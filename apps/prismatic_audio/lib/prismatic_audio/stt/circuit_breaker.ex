defmodule PrismaticAudio.STT.CircuitBreaker do
  @moduledoc """
  Circuit breaker for STT providers.

  Implements the circuit breaker pattern to prevent cascading failures.

  ## States
  - `:closed` - Normal operation, requests pass through
  - `:open` - Failure threshold exceeded, requests fail fast
  - `:half_open` - Testing if service recovered

  ## Configuration
  - Failure threshold: 5 failures in 60 seconds
  - Timeout: 30 seconds before transitioning to half_open
  - Success threshold in half_open: 2 consecutive successes
  """
  use GenServer
  require Logger

  @failure_threshold 5
  @failure_window_ms 60_000
  @timeout_ms 30_000
  @success_threshold 2

  defstruct [
    :provider,
    :state,
    :failures,
    :last_failure_time,
    :opened_at,
    :consecutive_successes
  ]

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

iex> PrismaticAudio.STT.CircuitBreaker.start_link([])
    result

iex> PrismaticAudio.STT.CircuitBreaker.start_link([])
    result

iex> PrismaticAudio.STT.CircuitBreaker.start_link([])
    result
  """
  def start_link(opts) do
    provider = Keyword.fetch!(opts, :provider)
    GenServer.start_link(__MODULE__, provider, name: via_tuple(provider))
  end

  @spec call(term(), term()) :: term()
  @doc """
  Executes call.

iex> PrismaticAudio.STT.CircuitBreaker.call("id_1", fn x -> x end)
    result

iex> PrismaticAudio.STT.CircuitBreaker.call("id_2", fn x -> x end)
    result

iex> PrismaticAudio.STT.CircuitBreaker.call("id_3", fn x -> x end)
    result
  """
  def call(provider, fun) when is_function(fun, 0) do
    GenServer.call(via_tuple(provider), {:call, fun})
  end

  @spec status(term()) :: term()
  @doc """
  Executes status.

iex> PrismaticAudio.STT.CircuitBreaker.status("id_1")
    result

iex> PrismaticAudio.STT.CircuitBreaker.status("id_2")
    result

iex> PrismaticAudio.STT.CircuitBreaker.status("id_3")
    result
  """
  def status(provider) do
    GenServer.call(via_tuple(provider), :status)
  end

  @spec reset(term()) :: term()
  @doc """
  Executes reset.

iex> PrismaticAudio.STT.CircuitBreaker.reset("id_1")
    result

iex> PrismaticAudio.STT.CircuitBreaker.reset("id_2")
    result

iex> PrismaticAudio.STT.CircuitBreaker.reset("id_3")
    result
  """
  def reset(provider) do
    GenServer.cast(via_tuple(provider), :reset)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(provider) do
    state = %__MODULE__{
      provider: provider,
      state: :closed,
      failures: [],
      last_failure_time: nil,
      opened_at: nil,
      consecutive_successes: 0
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:call, fun}, _from, %{state: :open} = state) do
    if should_attempt_reset?(state) do
      # Transition to half_open and try the call
      new_state = %{state | state: :half_open, consecutive_successes: 0}
      execute_call(fun, new_state)
    else
      {:reply, {:error, :circuit_open}, state}
    end
  end

  @impl true
  def handle_call({:call, fun}, _from, state) do
    execute_call(fun, state)
  end

  @impl true
  @doc """
  Handles call given  from.

iex> PrismaticAudio.STT.CircuitBreaker.handle_call(arg_1, arg_1, match_1)
    result

iex> PrismaticAudio.STT.CircuitBreaker.handle_call(arg_2, arg_2, match_2)
    result

iex> PrismaticAudio.STT.CircuitBreaker.handle_call(arg_3, arg_3, match_3)
    result
  """
  def handle_call(:status, _from, state) do
    {:reply, circuit_status(state), state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @doc """
  Handles cast given state.

iex> PrismaticAudio.STT.CircuitBreaker.handle_cast(:value, %{})
    result

iex> PrismaticAudio.STT.CircuitBreaker.handle_cast(:value, %{})
    result

iex> PrismaticAudio.STT.CircuitBreaker.handle_cast(:value, %{})
    result
  """
  def handle_cast(:reset, state) do
    {:noreply, %{state | state: :closed, failures: [], consecutive_successes: 0}}
  end

  # Private Functions

  defp execute_call(fun, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = fun.()
      latency = System.monotonic_time(:millisecond) - start_time

      :telemetry.execute(
        [:prismatic_audio, :stt, :request],
        %{latency_ms: latency},
        %{provider: state.provider, result: :success}
      )

      handle_success(result, state)
    rescue
      error ->
        latency = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_audio, :stt, :request],
          %{latency_ms: latency},
          %{provider: state.provider, result: :error}
        )

        handle_failure(error, state)
    end
  end

  defp handle_success(result, %{state: :half_open} = state) do
    new_successes = state.consecutive_successes + 1

    if new_successes >= @success_threshold do
      Logger.info("Circuit breaker closed for #{state.provider}")
      {:reply, result, %{state | state: :closed, failures: [], consecutive_successes: 0}}
    else
      {:reply, result, %{state | consecutive_successes: new_successes}}
    end
  end

  defp handle_success(result, state) do
    {:reply, result, %{state | consecutive_successes: 0}}
  end

  defp handle_failure(error, state) do
    now = System.monotonic_time(:millisecond)
    new_failures = add_failure(state.failures, now)

    if length(new_failures) >= @failure_threshold do
      Logger.warning("Circuit breaker opened for #{state.provider}")

      :telemetry.execute(
        [:prismatic_audio, :circuit_breaker, :opened],
        %{failures: length(new_failures)},
        %{provider: state.provider}
      )

      new_state = %{
        state
        | state: :open,
          failures: new_failures,
          last_failure_time: now,
          opened_at: now
      }

      {:reply, {:error, error}, new_state}
    else
      {:reply, {:error, error}, %{state | failures: new_failures, last_failure_time: now}}
    end
  end

  defp add_failure(failures, now) do
    cutoff = now - @failure_window_ms
    recent_failures = Enum.filter(failures, fn ts -> ts > cutoff end)
    [now | recent_failures]
  end

  defp should_attempt_reset?(%{opened_at: opened_at}) when not is_nil(opened_at) do
    System.monotonic_time(:millisecond) - opened_at >= @timeout_ms
  end

  defp should_attempt_reset?(_), do: false

  defp circuit_status(state) do
    %{
      state: state.state,
      provider: state.provider,
      failures: length(state.failures),
      consecutive_successes: state.consecutive_successes,
      last_failure_time: state.last_failure_time,
      opened_at: state.opened_at
    }
  end

  defp via_tuple(provider) do
    {:via, Registry, {PrismaticAudio.STT.Registry, {:circuit_breaker, provider}}}
  end
end
