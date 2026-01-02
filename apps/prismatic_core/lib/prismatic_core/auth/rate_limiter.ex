defmodule PrismaticCore.Auth.RateLimiter do
  @moduledoc """
  Rate limiting system for the Prismatic Platform.

  Provides configurable rate limiting with sliding window algorithm for MCP endpoints
  and other critical platform services. Supports per-user and per-IP rate limiting
  with configurable windows and limits.

  ## Features

  - **Sliding Window Algorithm**: More accurate than fixed windows
  - **Multiple Rate Limit Types**: Per-user, per-IP, per-endpoint support
  - **ETS Storage**: Fast in-memory storage with read_concurrency
  - **Hot-swap Support**: Runtime code updates without losing state
  - **Feature Flag Integration**: Can be enabled/disabled via feature flags
  - **Configurable**: Window sizes, limits, and cleanup intervals

  ## Configuration

      config :prismatic_core, :rate_limiter,
        # Default rate limit window in milliseconds (1 minute)
        default_window_ms: 60_000,
        # Default maximum requests per window
        default_max_requests: 60,
        # Cleanup interval for expired entries (5 minutes)
        cleanup_interval_ms: 300_000,
        # Enable/disable rate limiting globally
        enabled: true

  ## Examples

      # Check if request is allowed
      case PrismaticCore.Auth.RateLimiter.check_rate_limit("user-123", "mcp:exec") do
        :ok ->
          # Process request
          handle_request()
        {:error, :rate_limited, retry_after_ms} ->
          # Return rate limit error
          {:error, :too_many_requests, retry_after_ms}
      end

      # Check with custom limits
      PrismaticCore.Auth.RateLimiter.check_rate_limit(
        "192.168.1.100",
        "api:general",
        window_ms: 300_000,  # 5 minutes
        max_requests: 1000
      )

  ## Rate Limit Types

  - **User-based**: Rate limits per authenticated user ID
  - **IP-based**: Rate limits per client IP address
  - **Endpoint-based**: Different limits for different endpoints
  - **Global**: System-wide rate limits

  ## Storage

  Uses ETS tables for fast in-memory storage:
  - Primary table: Stores request timestamps per identifier
  - Cleanup table: Tracks entries for garbage collection
  - Read-optimized with concurrent access support

  ## Hot-swap Support

  Supports hot code swapping without losing rate limit state:
  - Version annotation for safe updates
  - State migration on code changes
  - Graceful handling of configuration changes
  """

  use GenServer
  require Logger
  alias PrismaticCore.FeatureFlags

  # Version for hot-swap support
  @vsn "1.0.0"

  # Default configuration
  @default_config %{
    default_window_ms: 60_000,      # 1 minute
    default_max_requests: 60,        # 60 requests per minute
    cleanup_interval_ms: 300_000,   # Clean up every 5 minutes
    enabled: true
  }

  # ETS table configuration
  @rate_limit_table :rate_limit_requests
  @cleanup_table :rate_limit_cleanup

  defstruct [
    :rate_limit_table,
    :cleanup_table,
    :cleanup_timer_ref,
    :config
  ]

  ## Public API

  @doc """
  Starts the RateLimiter GenServer.

  ## Options

  - `:name` - Process name (default: `#{__MODULE__}`)
  - `:config` - Rate limiter configuration override

  ## Examples

      # Start with default name
      {:ok, pid} = PrismaticCore.Auth.RateLimiter.start_link([])

      # Start with custom name
      {:ok, pid} = PrismaticCore.Auth.RateLimiter.start_link(name: :test_rate_limiter)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticCore.Auth.RateLimiter.start_link(arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiter.start_link(arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiter.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    config = Keyword.get(opts, :config, load_config())

    Logger.info("Starting RateLimiter with config: #{inspect(config)}")
    GenServer.start_link(__MODULE__, config, name: name)
  end

  @doc """
  Checks if a request is within rate limits.

  ## Parameters

  - `identifier` - String identifier (user ID, IP address, etc.)
  - `category` - String category for different rate limit buckets
  - `opts` - Optional overrides for window_ms and max_requests

  ## Returns

  - `:ok` - Request is allowed
  - `{:error, :rate_limited, retry_after_ms}` - Request exceeds limits
  - `{:error, :disabled}` - Rate limiting is disabled

  ## Examples

      # Basic check with defaults
      RateLimiter.check_rate_limit("user-123", "api:general")
      #=> :ok

      # Check with custom limits
      RateLimiter.check_rate_limit("192.168.1.100", "mcp:exec",
        window_ms: 300_000, max_requests: 100)
      #=> {:error, :rate_limited, 45000}

      # Check when disabled
      RateLimiter.check_rate_limit("user-456", "api:auth")
      #=> {:error, :disabled}
  """
  @spec check_rate_limit(String.t(), String.t(), keyword()) ::
    :ok | {:error, :rate_limited, non_neg_integer()} | {:error, :disabled}
  @spec check_rate_limit(term(), term(), term()) :: term()
  @doc """
  Checks rate limit given identifier and given category.

    iex> PrismaticCore.Auth.RateLimiter.check_rate_limit("id_1", arg_1, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiter.check_rate_limit("id_2", arg_2, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiter.check_rate_limit("id_3", arg_3, arg_3)
    result
  """
  def check_rate_limit(identifier, category, opts \\ []) do
    # Check if rate limiting is enabled via feature flags
    unless FeatureFlags.enabled?(:rate_limiting) do
      {:error, :disabled}
    else
      GenServer.call(__MODULE__, {:check_rate_limit, identifier, category, opts}, 30_000)
    end
  end

  @doc """
  Gets current rate limit status for an identifier.

  Returns information about current usage without incrementing counters.

  ## Parameters

  - `identifier` - String identifier to check
  - `category` - String category

  ## Returns

  - `{:ok, %{requests: integer(), window_ms: integer(), max_requests: integer(), reset_at: integer()}}`
  - `{:error, :disabled}` - Rate limiting is disabled

  ## Examples

      RateLimiter.get_rate_limit_status("user-123", "api:general")
      #=> {:ok, %{requests: 45, window_ms: 60000, max_requests: 60, reset_at: 1634567890000}}
  """
  @spec get_rate_limit_status(String.t(), String.t()) ::
    {:ok, map()} | {:error, :disabled}
  @spec get_rate_limit_status(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets rate limit status given identifier and given category.

    iex> PrismaticCore.Auth.RateLimiter.get_rate_limit_status("id_1", arg_1, arg_1)
    {:ok, result}

    iex> PrismaticCore.Auth.RateLimiter.get_rate_limit_status("id_2", arg_2, arg_2)
    {:ok, result}

    iex> PrismaticCore.Auth.RateLimiter.get_rate_limit_status("id_3", arg_3, arg_3)
    {:ok, result}
  """
  def get_rate_limit_status(identifier, category, opts \\ []) do
    unless FeatureFlags.enabled?(:rate_limiting) do
      {:error, :disabled}
    else
      GenServer.call(__MODULE__, {:get_status, identifier, category, opts}, 30_000)
    end
  end

  @doc """
  Clears rate limit data for a specific identifier and category.

  Useful for testing or administrative reset operations.

  ## Parameters

  - `identifier` - String identifier to clear
  - `category` - String category to clear (optional, clears all if nil)

  ## Examples

      # Clear specific category
      RateLimiter.clear_rate_limit("user-123", "api:general")
      #=> :ok

      # Clear all categories for identifier
      RateLimiter.clear_rate_limit("user-123", nil)
      #=> :ok
  """
  @spec clear_rate_limit(String.t(), String.t() | nil) :: :ok
  @doc """
  Executes clear rate limit.

    iex> PrismaticCore.Auth.RateLimiter.clear_rate_limit("id_1", arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiter.clear_rate_limit("id_2", arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiter.clear_rate_limit("id_3", arg_3)
    result
  """
  def clear_rate_limit(identifier, category \\ nil) do
    GenServer.call(__MODULE__, {:clear_rate_limit, identifier, category}, 30_000)
  end

  @doc """
  Gets overall rate limiter statistics.

  ## Returns

  - `%{total_entries: integer(), active_identifiers: integer(), uptime_ms: integer()}`

  ## Examples

      RateLimiter.get_stats()
      #=> %{total_entries: 1250, active_identifiers: 89, uptime_ms: 3600000}
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Resets the rate limiter to clean state.

  Clears all rate limit data and resets statistics. Useful for testing.

  ## Examples

      RateLimiter.reset()
      #=> :ok
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  @spec init(keyword() | map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given config.

    iex> PrismaticCore.Auth.RateLimiter.init(%{})
    result

    iex> PrismaticCore.Auth.RateLimiter.init(%{})
    result

    iex> PrismaticCore.Auth.RateLimiter.init(%{})
    result
  """
  def init(config) when is_list(config) do
    # Convert keyword list to map
    config_map = Map.merge(@default_config, Enum.into(config, %{}))
    init_with_map(config_map)
  end

  @impl true
  def init(config) when is_map(config) do
    # Merge with defaults
    config_map = Map.merge(@default_config, config)
    init_with_map(config_map)
  end

  # Common initialization logic
  defp init_with_map(config_map) do
    Logger.info("Initializing RateLimiter with config: #{inspect(config_map)}")

    # Initialize ETS tables
    rate_limit_table = create_rate_limit_table()
    cleanup_table = create_cleanup_table()

    # Start cleanup timer
    cleanup_timer_ref = schedule_cleanup(Map.get(config_map, :cleanup_interval_ms))

    state = %__MODULE__{
      rate_limit_table: rate_limit_table,
      cleanup_table: cleanup_table,
      cleanup_timer_ref: cleanup_timer_ref,
      config: config_map
    }

    Logger.info("RateLimiter initialized successfully")
    {:ok, state}
  end

  @impl true
  def handle_call({:check_rate_limit, identifier, category, opts}, _from, state) do
    current_time = System.system_time(:millisecond)

    # Get window and limit settings
    window_ms = Keyword.get(opts, :window_ms, state.config.default_window_ms)
    max_requests = Keyword.get(opts, :max_requests, state.config.default_max_requests)

    key = rate_limit_key(identifier, category)

    # Get current requests in window
    current_requests = get_requests_in_window(state.rate_limit_table, key, current_time, window_ms)

    if Enum.count(current_requests) >= max_requests do
      # Rate limited - calculate retry after
      # Handle edge case: if current_requests is empty (max_requests = 0), use full window
      oldest_request = if current_requests != [], do: Enum.min(current_requests), else: current_time
      retry_after_ms = max(0, window_ms - (current_time - oldest_request))

      Logger.debug("Rate limit exceeded for #{key}: #{Enum.count(current_requests)}/#{max_requests}")
      {:reply, {:error, :rate_limited, retry_after_ms}, state}
    else
      # Add current request timestamp
      :ets.insert(state.rate_limit_table, {key, current_time})

      # Track for cleanup
      :ets.insert(state.cleanup_table, {key, current_time + window_ms})

      Logger.debug("Rate limit check passed for #{key}: #{Enum.count(current_requests) + 1}/#{max_requests}")
      {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:get_status, identifier, category, opts}, _from, state) do
    current_time = System.system_time(:millisecond)

    # Get window and limit settings from opts or defaults (same as check_rate_limit)
    window_ms = Keyword.get(opts, :window_ms, state.config.default_window_ms)
    max_requests = Keyword.get(opts, :max_requests, state.config.default_max_requests)

    key = rate_limit_key(identifier, category)
    current_requests = get_requests_in_window(state.rate_limit_table, key, current_time, window_ms)

    oldest_request = if current_requests != [], do: Enum.min(current_requests), else: current_time
    reset_at = oldest_request + window_ms

    status = %{
      requests: Enum.count(current_requests),
      window_ms: window_ms,
      max_requests: max_requests,
      reset_at: reset_at
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:clear_rate_limit, identifier, category}, _from, state) do
    if category do
      key = rate_limit_key(identifier, category)
      :ets.match_delete(state.rate_limit_table, {key, :_})
      :ets.match_delete(state.cleanup_table, {key, :_})
    else
      # Clear all categories for identifier - need to match all keys starting with "identifier:"
      # Get all keys, filter for matches, then delete
      prefix = "#{identifier}:"

      all_keys = :ets.match(state.rate_limit_table, {:"$1", :_})
        |> List.flatten()
        |> Enum.filter(&String.starts_with?(&1, prefix))
        |> Enum.uniq()

      Enum.each(all_keys, fn key ->
        :ets.match_delete(state.rate_limit_table, {key, :_})
        :ets.match_delete(state.cleanup_table, {key, :_})
      end)
    end

    {:reply, :ok, state}
  end

  @impl true
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 4-element tuple and given  from and given state.

    iex> PrismaticCore.Auth.RateLimiter.handle_call({1, 1, 1, 1}, arg_1, %{})
    result

    iex> PrismaticCore.Auth.RateLimiter.handle_call({2, 2, 2, 2}, arg_2, %{})
    result

    iex> PrismaticCore.Auth.RateLimiter.handle_call({3, 3, 3, 3}, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    total_entries = :ets.info(state.rate_limit_table, :size)

    # Count unique identifiers
    all_keys = :ets.match(state.rate_limit_table, {:"$1", :_})
    unique_identifiers = all_keys |> List.flatten() |> Enum.uniq() |> length()

    # Calculate uptime (approximate)
    {uptime_ms, _} = :erlang.statistics(:wall_clock)

    stats = %{
      total_entries: total_entries,
      active_identifiers: unique_identifiers,
      uptime_ms: uptime_ms
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    Logger.info("Resetting RateLimiter to clean state")

    # Clear all tables
    :ets.delete_all_objects(state.rate_limit_table)
    :ets.delete_all_objects(state.cleanup_table)

    {:reply, :ok, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticCore.Auth.RateLimiter.handle_info(:value, %{})
    result

    iex> PrismaticCore.Auth.RateLimiter.handle_info(:value, %{})
    result

    iex> PrismaticCore.Auth.RateLimiter.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup, state) do
    current_time = System.system_time(:millisecond)

    # Find expired entries
    expired_entries = :ets.select(state.cleanup_table, [
      {{:"$1", :"$2"}, [{:<, :"$2", current_time}], [:"$1"]}
    ])

    # Remove expired entries from both tables
    Enum.each(expired_entries, fn key ->
      :ets.match_delete(state.rate_limit_table, {key, :_})
      :ets.match_delete(state.cleanup_table, {key, :_})
    end)

    if expired_entries != [] do
      Logger.debug("Cleaned up #{Enum.count(expired_entries)} expired rate limit entries")
    end

    # Schedule next cleanup
    cleanup_timer_ref = schedule_cleanup(state.config.cleanup_interval_ms)

    {:noreply, %{state | cleanup_timer_ref: cleanup_timer_ref}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("RateLimiter received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @doc """
  Executes terminate.

    iex> PrismaticCore.Auth.RateLimiter.terminate(arg_1, %{})
    result

    iex> PrismaticCore.Auth.RateLimiter.terminate(arg_2, %{})
    result

    iex> PrismaticCore.Auth.RateLimiter.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("RateLimiter terminating: #{inspect(reason)}")

    # Cancel cleanup timer
    if state.cleanup_timer_ref do
      Process.cancel_timer(state.cleanup_timer_ref)
    end

    # Clean up ETS tables
    cleanup_existing_table(@rate_limit_table)
    cleanup_existing_table(@cleanup_table)

    :ok
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  @doc """
  Executes code change.

    iex> PrismaticCore.Auth.RateLimiter.code_change(arg_1, %{}, arg_1)
    result

    iex> PrismaticCore.Auth.RateLimiter.code_change(arg_2, %{}, arg_2)
    result

    iex> PrismaticCore.Auth.RateLimiter.code_change(arg_3, %{}, arg_3)
    result
  """
  def code_change(old_vsn, state, extra) do
    Logger.info("RateLimiter code change from #{old_vsn} to #{@vsn}, extra: #{inspect(extra)}")

    # Handle configuration changes
    new_config = load_config()

    # Migrate state if needed based on version
    new_state = case old_vsn do
      "1.0.0" ->
        # Same version, just update config
        %{state | config: new_config}
      _ ->
        # Future version migrations would go here
        %{state | config: new_config}
    end

    {:ok, new_state}
  end

  ## Private Functions

  # Load configuration from application environment
  defp load_config do
    app_config = Application.get_env(:prismatic_core, :rate_limiter, %{})
    # Convert keyword list to map if needed
    app_config_map = if is_list(app_config), do: Enum.into(app_config, %{}), else: app_config
    Map.merge(@default_config, app_config_map)
  end

  # Create the main rate limit ETS table
  defp create_rate_limit_table do
    # Create anonymous table (no :named_table) for test isolation
    # Each RateLimiter instance gets its own table
    :ets.new(@rate_limit_table, [
      :duplicate_bag,          # Multiple timestamps per key (allows duplicates for same millisecond)
      :public,                 # Allow access from other processes
      read_concurrency: true,  # Optimize for concurrent reads
      write_concurrency: true  # Optimize for concurrent writes
    ])
  end

  # Create the cleanup tracking ETS table
  defp create_cleanup_table do
    # Create anonymous table (no :named_table) for test isolation
    # Each RateLimiter instance gets its own table
    :ets.new(@cleanup_table, [
      :duplicate_bag,          # Multiple cleanup times per key (allows duplicates)
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])
  end

  # Clean up existing ETS table if it exists
  defp cleanup_existing_table(table_name) do
    case :ets.whereis(table_name) do
      :undefined -> :ok
      _tid -> :ets.delete(table_name)
    end
  end

  # Generate a rate limit key for identifier and category
  defp rate_limit_key(identifier, category) do
    "#{identifier}:#{category}"
  end

  # Get request timestamps within the current window
  defp get_requests_in_window(table, key, current_time, window_ms) do
    window_start = current_time - window_ms

    :ets.select(table, [
      {{key, :"$1"}, [{:>=, :"$1", window_start}], [:"$1"]}
    ])
  end

  # Schedule the next cleanup operation
  defp schedule_cleanup(interval_ms) do
    Process.send_after(self(), :cleanup, interval_ms)
  end
end
