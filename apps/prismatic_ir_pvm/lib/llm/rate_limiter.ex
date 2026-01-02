defmodule LLM.RateLimiter do
  @moduledoc """
  Token bucket rate limiter for LLM API calls.

  Implements a token bucket algorithm to limit API requests per minute.

  ## Usage

      # Check if request is allowed
      case LLM.RateLimiter.check_rate(:claude) do
        :ok -> make_api_call()
        {:error, :rate_limited} -> wait_and_retry()
      end

      # Record a request
      LLM.RateLimiter.record_request(:claude)

  ## Configuration

      config :prismatic_ir_pvm, :llm,
        rate_limit: 10  # requests per minute

  ## Implementation

  Uses ETS table to track requests per client type.
  Tokens regenerate at rate of `rate_limit / 60` per second.
  """

  use GenServer
  require Logger
  alias LLM.Config

  @table_name :llm_rate_limiter
  @cleanup_interval 60_000  # Clean up old entries every minute

  # Client API

  @doc """
  Starts the rate limiter GenServer.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> LLM.RateLimiter.start_link(arg_1)
    result

    iex> LLM.RateLimiter.start_link(arg_2)
    result

    iex> LLM.RateLimiter.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request is allowed for the given client.

  Returns :ok if request is allowed, {:error, :rate_limited} otherwise.
  """
  @spec check_rate(atom()) :: :ok | {:error, :rate_limited}
  @doc """
  Checks rate given client type.

    iex> LLM.RateLimiter.check_rate(arg_1)
    result

    iex> LLM.RateLimiter.check_rate(arg_2)
    result

    iex> LLM.RateLimiter.check_rate(arg_3)
    result
  """
  def check_rate(client_type) do
    GenServer.call(__MODULE__, {:check_rate, client_type}, 30_000)
  end

  @doc """
  Records a request for the given client.

  Should be called after successful API call.
  """
  @spec record_request(atom()) :: :ok
  @doc """
  Executes record request.

    iex> LLM.RateLimiter.record_request(arg_1)
    result

    iex> LLM.RateLimiter.record_request(arg_2)
    result

    iex> LLM.RateLimiter.record_request(arg_3)
    result
  """
  def record_request(client_type) do
    GenServer.cast(__MODULE__, {:record_request, client_type})
  end

  @doc """
  Gets current rate limit statistics for client.

  Returns map with requests_made, requests_remaining, window_reset_at.
  """
  @spec stats(atom()) :: map()
  @doc """
  Executes stats.

    iex> LLM.RateLimiter.stats(arg_1)
    result

    iex> LLM.RateLimiter.stats(arg_2)
    result

    iex> LLM.RateLimiter.stats(arg_3)
    result
  """
  def stats(client_type) do
    GenServer.call(__MODULE__, {:stats, client_type}, 30_000)
  end

  @doc """
  Resets rate limit for client (for testing).
  """
  @spec reset(atom()) :: :ok
  @doc """
  Executes reset.

    iex> LLM.RateLimiter.reset(arg_1)
    result

    iex> LLM.RateLimiter.reset(arg_2)
    result

    iex> LLM.RateLimiter.reset(arg_3)
    result
  """
  def reset(client_type) do
    GenServer.call(__MODULE__, {:reset, client_type}, 30_000)
  end

  # GenServer Implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> LLM.RateLimiter.init([])
    result

    iex> LLM.RateLimiter.init([])
    result

    iex> LLM.RateLimiter.init([])
    result
  """
  def init(_opts) do
    # Create ETS table for storing request timestamps
    :ets.new(@table_name, [:named_table, :public, :set])

    # Schedule cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:ok, %{}}
  end

  @impl true
  def handle_call({:check_rate, client_type}, _from, state) do
    rate_limit = Config.rate_limit()
    now = System.monotonic_time(:millisecond)
    window_ms = 60_000  # 1 minute

    # Get recent requests within the time window
    requests = get_recent_requests(client_type, now, window_ms)

    reply =
      if length(requests) < rate_limit do
        :ok
      else
        {:error, :rate_limited}
      end

    {:reply, reply, state}
  end

  @impl true
  def handle_call({:stats, client_type}, _from, state) do
    rate_limit = Config.rate_limit()
    now = System.monotonic_time(:millisecond)
    window_ms = 60_000

    requests = get_recent_requests(client_type, now, window_ms)
    requests_made = length(requests)
    requests_remaining = max(0, rate_limit - requests_made)

    # Find when the oldest request will expire
    window_reset_at =
      case List.first(requests) do
        nil -> now
        oldest -> oldest + window_ms
      end

    stats = %{
      requests_made: requests_made,
      requests_remaining: requests_remaining,
      rate_limit: rate_limit,
      window_ms: window_ms,
      window_reset_at: window_reset_at
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:reset, client_type}, _from, state) do
    :ets.delete(@table_name, client_type)
    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:record_request, client_type}, state) do
    now = System.monotonic_time(:millisecond)

    # Get existing requests
    requests =
      case :ets.lookup(@table_name, client_type) do
        [{^client_type, reqs}] -> reqs
        [] -> []
      end

    # Add new request timestamp
    updated_requests = [now | requests]

    # Store updated list
    :ets.insert(@table_name, {client_type, updated_requests})

    {:noreply, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> LLM.RateLimiter.handle_info(:value, %{})
    result

    iex> LLM.RateLimiter.handle_info(:value, %{})
    result

    iex> LLM.RateLimiter.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup, state) do
    # Clean up old entries from all clients
    now = System.monotonic_time(:millisecond)
    window_ms = 60_000

    :ets.foldl(
      fn {client_type, requests}, _acc ->
        recent = Enum.filter(requests, fn req_time -> now - req_time < window_ms end)
        :ets.insert(@table_name, {client_type, recent})
        :ok
      end,
      :ok,
      @table_name
    )

    # Schedule next cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:noreply, state}
  end

  # Private Helpers

  defp get_recent_requests(client_type, now, window_ms) do
    case :ets.lookup(@table_name, client_type) do
      [{^client_type, requests}] ->
        # Filter to only recent requests within the window
        Enum.filter(requests, fn req_time -> now - req_time < window_ms end)

      [] ->
        []
    end
  end
end
