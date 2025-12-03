defmodule PrismaticWeb.CzechLegal.RateLimiter do
  @moduledoc """
  Token bucket rate limiter for 150 data sources.

  Each source has individual rate limit configuration:
  - Critical sources: Higher limits (e.g., 20/sec)
  - Medium sources: Moderate limits (e.g., 5/sec)
  - Low priority: Stricter limits (e.g., 1/sec)

  Uses token bucket algorithm with:
  - Per-source token buckets
  - Automatic token refill
  - Configurable burst capacity
  """

  use GenServer

  alias PrismaticWeb.CzechLegal.SourceRegistry

  require Logger

  @type source_id :: atom()

  ## Client API

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Check if request is allowed under rate limit"
  @spec allow?(source_id()) :: boolean()
  def allow?(source) do
    GenServer.call(__MODULE__, {:allow?, source}, 30_000)
  end

  @doc "Get remaining tokens for source"
  @spec get_tokens(source_id()) :: non_neg_integer()
  def get_tokens(source) do
    GenServer.call(__MODULE__, {:get_tokens, source}, 30_000)
  end

  @doc "Reset rate limiter for source"
  @spec reset(source_id()) :: :ok
  def reset(source) do
    GenServer.cast(__MODULE__, {:reset, source})
  end

  @doc "Get rate limiter statistics"
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # ETS table: {source_id, tokens, capacity, refill_rate, last_refill}
    :ets.new(:rate_limiter_buckets, [:set, :named_table, :public, read_concurrency: true])

    # Schedule periodic refill
    schedule_refill()

    Logger.info("Rate limiter started for 150 sources")

    {:ok, %{}}
  end

  @impl true
  def handle_call({:allow?, source}, _from, state) do
    {tokens, _capacity, _refill_rate, _last_refill} = get_or_init_bucket(source)

    if tokens > 0 do
      # Consume token
      new_tokens = tokens - 1
      :ets.update_element(:rate_limiter_buckets, source, {2, new_tokens})
      {:reply, true, state}
    else
      {:reply, false, state}
    end
  end

  @impl true
  def handle_call({:get_tokens, source}, _from, state) do
    {tokens, _, _, _} = get_or_init_bucket(source)
    {:reply, tokens, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      :ets.foldl(
        fn {source, tokens, capacity, _rate, _time}, acc ->
          usage_pct = Float.round((capacity - tokens) / capacity * 100, 1)
          Map.put(acc, source, %{tokens: tokens, capacity: capacity, usage_pct: usage_pct})
        end,
        %{},
        :rate_limiter_buckets
      )

    total_stats = %{
      total_sources: map_size(stats),
      by_source: stats,
      average_usage: calculate_average_usage(stats)
    }

    {:reply, total_stats, state}
  end

  @impl true
  def handle_cast({:reset, source}, state) do
    case SourceRegistry.get_config(source) do
      nil ->
        Logger.warning("Unknown source for rate limiter: #{source}")

      config ->
        {capacity, _period} = parse_rate_limit(config.rate_limit)

        :ets.insert(
          :rate_limiter_buckets,
          {source, capacity, capacity, 1, DateTime.truncate(DateTime.utc_now(), :second)}
        )
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:refill_tokens, state) do
    # Refill tokens for all buckets
    now = DateTime.truncate(DateTime.utc_now(), :second)

    :ets.foldl(
      fn {source, tokens, capacity, refill_rate, last_refill}, _acc ->
        # Calculate tokens to add based on elapsed time
        elapsed_sec = DateTime.diff(now, last_refill)
        tokens_to_add = refill_rate * elapsed_sec

        new_tokens = min(tokens + tokens_to_add, capacity)
        :ets.insert(:rate_limiter_buckets, {source, new_tokens, capacity, refill_rate, now})

        :ok
      end,
      :ok,
      :rate_limiter_buckets
    )

    schedule_refill()

    {:noreply, state}
  end

  ## Private Functions

  defp get_or_init_bucket(source) do
    case :ets.lookup(:rate_limiter_buckets, source) do
      [{^source, tokens, capacity, refill_rate, last_refill}] ->
        {tokens, capacity, refill_rate, last_refill}

      [] ->
        # Initialize bucket from source config
        case SourceRegistry.get_config(source) do
          nil ->
            Logger.warning("Unknown source for rate limiter: #{source}")
            {10, 10, 1, DateTime.truncate(DateTime.utc_now(), :second)}

          config ->
            {capacity, period} = parse_rate_limit(config.rate_limit)
            refill_rate = calculate_refill_rate(capacity, period)

            :ets.insert(
              :rate_limiter_buckets,
              {source, capacity, capacity, refill_rate, DateTime.truncate(DateTime.utc_now(), :second)}
            )

            {capacity, capacity, refill_rate, DateTime.truncate(DateTime.utc_now(), :second)}
        end
    end
  end

  defp parse_rate_limit({requests, period}) do
    {requests, period}
  end

  defp calculate_refill_rate(capacity, period) do
    # Tokens per second
    case period do
      :second -> capacity
      :minute -> Float.round(capacity / 60, 2)
      :hour -> Float.round(capacity / 3600, 2)
    end
  end

  defp calculate_average_usage(stats) do
    if map_size(stats) == 0 do
      0.0
    else
      total_usage =
        stats
        |> Enum.map(fn {_source, data} -> data.usage_pct end)
        |> Enum.sum()

      Float.round(total_usage / map_size(stats), 1)
    end
  end

  defp schedule_refill do
    # Refill every second
    Process.send_after(self(), :refill_tokens, 1000)
  end
end
