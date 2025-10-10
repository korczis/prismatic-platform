defmodule PrismaticWeb.CzechLegal.CircuitBreaker do
  @moduledoc """
  Circuit breaker for 150 data sources.

  Prevents cascading failures by:
  - Tracking failure rates per source
  - Opening circuit after threshold failures
  - Half-open state for recovery attempts
  - Automatic recovery after timeout

  ## States
  - `:closed` - Normal operation, requests allowed
  - `:open` - Failures exceeded, requests blocked
  - `:half_open` - Testing if source recovered

  ## Configuration
  - Failure threshold: 5 failures within 1 minute
  - Open timeout: 30 seconds
  - Half-open max requests: 3
  """

  use GenServer

  require Logger

  @failure_threshold 5
  @failure_window_ms to_timeout(minute: 1)
  @open_timeout_ms to_timeout(second: 30)
  @half_open_max_requests 3

  @type source_id :: atom()
  @type state :: :closed | :open | :half_open

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Check if requests to source are allowed"
  @spec allow?(source_id()) :: boolean()
  def allow?(source) do
    GenServer.call(__MODULE__, {:allow?, source})
  end

  @doc "Record successful request"
  @spec record_success(source_id()) :: :ok
  def record_success(source) do
    GenServer.cast(__MODULE__, {:success, source})
  end

  @doc "Record failed request"
  @spec record_failure(source_id()) :: :ok
  def record_failure(source) do
    GenServer.cast(__MODULE__, {:failure, source})
  end

  @doc "Get circuit breaker state for source"
  @spec get_state(source_id()) :: state()
  def get_state(source) do
    GenServer.call(__MODULE__, {:get_state, source})
  end

  @doc "Reset circuit breaker for source"
  @spec reset(source_id()) :: :ok
  def reset(source) do
    GenServer.cast(__MODULE__, {:reset, source})
  end

  @doc "Get statistics for all sources"
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # ETS table: {source_id, state, failures, last_failure_time, half_open_attempts}
    :ets.new(:circuit_breaker_state, [:set, :named_table, :public, read_concurrency: true])

    Logger.info("Circuit breaker started for 150 sources")

    {:ok, %{}}
  end

  @impl true
  def handle_call({:allow?, source}, _from, state) do
    result =
      case get_or_init_state(source) do
        {:closed, _, _, _} ->
          true

        {:open, _, _, last_failure_time} ->
          # Check if timeout elapsed, transition to half-open
          if DateTime.diff(DateTime.utc_now(), last_failure_time, :millisecond) > @open_timeout_ms do
            transition_to_half_open(source)
            true
          else
            false
          end

        {:half_open, _, _, _, attempts} ->
          attempts < @half_open_max_requests
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_state, source}, _from, state) do
    {circuit_state, _, _, _} = get_or_init_state(source)
    {:reply, circuit_state, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      :ets.foldl(
        fn {source, circuit_state, failures, _, _}, acc ->
          Map.update(acc, circuit_state, [{source, failures}], &[{source, failures} | &1])
        end,
        %{},
        :circuit_breaker_state
      )

    total_stats = %{
      by_state: Map.new(stats, fn {state, sources} -> {state, length(sources)} end),
      details: stats
    }

    {:reply, total_stats, state}
  end

  @impl true
  def handle_cast({:success, source}, state) do
    case get_or_init_state(source) do
      {:half_open, _, _, _, _} ->
        # Success in half-open, transition to closed
        transition_to_closed(source)

      _ ->
        # Reset failure count on success
        :ets.insert(:circuit_breaker_state, {source, :closed, 0, nil, 0})
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:failure, source}, state) do
    {circuit_state, failures, _, _half_open_attempts} = get_or_init_state(source)
    now = DateTime.utc_now()

    new_failures = failures + 1

    cond do
      circuit_state == :half_open ->
        # Failure in half-open, transition back to open
        Logger.warning("Circuit breaker: #{source} failed in half-open state")
        transition_to_open(source, now)

      new_failures >= @failure_threshold ->
        # Exceeded threshold, open circuit
        Logger.warning("Circuit breaker: #{source} exceeded failure threshold (#{new_failures})")
        transition_to_open(source, now)

      true ->
        # Increment failure count
        :ets.insert(:circuit_breaker_state, {source, :closed, new_failures, now, 0})
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:reset, source}, state) do
    :ets.insert(:circuit_breaker_state, {source, :closed, 0, nil, 0})
    Logger.info("Circuit breaker reset for #{source}")
    {:noreply, state}
  end

  ## Private Functions

  defp get_or_init_state(source) do
    case :ets.lookup(:circuit_breaker_state, source) do
      [{^source, state, failures, last_failure, half_open_attempts}] ->
        {state, failures, last_failure, half_open_attempts}

      [] ->
        # Initialize new source
        :ets.insert(:circuit_breaker_state, {source, :closed, 0, nil, 0})
        {:closed, 0, nil, 0}
    end
  end

  defp transition_to_open(source, timestamp) do
    :ets.insert(:circuit_breaker_state, {source, :open, @failure_threshold, timestamp, 0})
  end

  defp transition_to_half_open(source) do
    Logger.info("Circuit breaker: #{source} transitioning to half-open")
    :ets.insert(:circuit_breaker_state, {source, :half_open, 0, nil, 0})
  end

  defp transition_to_closed(source) do
    Logger.info("Circuit breaker: #{source} recovered, closing circuit")
    :ets.insert(:circuit_breaker_state, {source, :closed, 0, nil, 0})
  end
end
