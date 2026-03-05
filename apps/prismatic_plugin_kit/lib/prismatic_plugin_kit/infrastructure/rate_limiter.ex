defmodule PrismaticPluginKit.Infrastructure.RateLimiter do
  @moduledoc """
  Rate limiter for plugin execution using token bucket algorithm.

  Provides per-plugin rate limiting to prevent abuse and ensure fair resource
  usage across all registered plugins. Each plugin gets its own token bucket
  with configurable limits.

  ## Features

  - **Per-Plugin Limits** - Individual rate limits for each plugin
  - **Token Bucket Algorithm** - Smooth rate limiting with burst capacity
  - **ETS Storage** - High-performance concurrent access
  - **Automatic Refill** - Background process refills tokens periodically
  - **Graceful Degradation** - Returns `:rate_limited` instead of crashing

  ## Configuration

  Rate limits can be configured per plugin or use global defaults:

      config :prismatic_plugin_kit, PrismaticPluginKit.Infrastructure.RateLimiter,
        default_limits: %{
          max_tokens: 100,      # Burst capacity
          refill_rate: 10,      # Tokens per second
          refill_interval: 1000 # Refill every 1 second
        },
        plugin_limits: %{
          my_plugin: %{max_tokens: 50, refill_rate: 5, refill_interval: 1000}
        }

  ## Usage

      # Check rate limit before plugin execution
      case RateLimiter.check_rate_limit(:my_plugin) do
        :ok ->
          execute_plugin_action()
        {:error, :rate_limited} ->
          {:error, :rate_limited}
      end

      # Wait for rate limit to clear (with timeout)
      case RateLimiter.wait_for_rate_limit(:my_plugin, timeout: 5_000) do
        :ok -> execute_plugin_action()
        {:error, :timeout} -> {:error, :timeout}
      end

      # Get current rate limit status
      status = RateLimiter.get_status(:my_plugin)
      #=> %{current_tokens: 45.7, max_tokens: 100, refill_rate: 10}

  ## Token Bucket Algorithm

  Each plugin has a token bucket with:
  - **Max Tokens**: Maximum burst capacity
  - **Current Tokens**: Available tokens (decremented on use)
  - **Refill Rate**: Tokens added per second
  - **Refill Interval**: How often to add tokens (ms)

  Example:
  - Bucket: 100 max tokens, 10 tokens/sec, refill every 1 second
  - Can handle bursts of up to 100 requests immediately
  - Then limited to 10 requests per second sustained
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  require Logger

  @table_name :plugin_rate_limits
  @default_limits %{
    max_tokens: 100,
    refill_rate: 10,
    refill_interval: 1000
  }

  @type plugin_id :: atom()
  @type token_count :: float()
  @type rate_limit_config :: %{
          max_tokens: pos_integer(),
          refill_rate: pos_integer(),
          refill_interval: pos_integer()
        }

  @type rate_limit_status :: %{
          current_tokens: token_count(),
          max_tokens: pos_integer(),
          refill_rate: pos_integer(),
          last_refill: DateTime.t(),
          total_requests: non_neg_integer(),
          rate_limited_requests: non_neg_integer()
        }

  ## Public API

  @doc """
  Start the RateLimiter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if a request is allowed for the given plugin.

  Decrements token count if allowed.

  ## Examples

      RateLimiter.check_rate_limit(:my_plugin)
      #=> :ok

      # After many requests
      RateLimiter.check_rate_limit(:my_plugin)
      #=> {:error, :rate_limited}
  """
  @spec check_rate_limit(plugin_id()) :: :ok | {:error, :rate_limited}
  def check_rate_limit(plugin_id) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, current_tokens, max_tokens, refill_rate, last_refill, total_req, limited_req}] ->
        if current_tokens >= 1.0 do
          new_tokens = current_tokens - 1.0
          new_total = total_req + 1

          :ets.insert(
            @table_name,
            {plugin_id, new_tokens, max_tokens, refill_rate, last_refill, new_total, limited_req}
          )

          :ok
        else
          new_limited = limited_req + 1
          new_total = total_req + 1

          :ets.insert(
            @table_name,
            {plugin_id, current_tokens, max_tokens, refill_rate, last_refill, new_total,
             new_limited}
          )

          {:error, :rate_limited}
        end

      [] ->
        # Initialize with default limits if not found
        initialize_plugin(plugin_id)
        check_rate_limit(plugin_id)
    end
  end

  @doc """
  Wait for rate limit to allow a request.

  Blocks until a token becomes available or timeout is reached.

  ## Options

  - `:timeout` - Maximum wait time in milliseconds (default: 5000)

  ## Examples

      RateLimiter.wait_for_rate_limit(:my_plugin, timeout: 10_000)
      #=> :ok

      RateLimiter.wait_for_rate_limit(:overloaded_plugin, timeout: 1_000)
      #=> {:error, :timeout}
  """
  @spec wait_for_rate_limit(plugin_id(), keyword()) :: :ok | {:error, :timeout}
  def wait_for_rate_limit(plugin_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    start_time = System.monotonic_time(:millisecond)

    wait_loop(plugin_id, start_time, timeout)
  end

  @doc """
  Get current rate limit status for a plugin.

  ## Examples

      RateLimiter.get_status(:my_plugin)
      #=> %{
      #     current_tokens: 45.7,
      #     max_tokens: 100,
      #     refill_rate: 10,
      #     last_refill: ~U[2025-01-01 12:00:00Z],
      #     total_requests: 1542,
      #     rate_limited_requests: 23
      #   }
  """
  @spec get_status(plugin_id()) :: rate_limit_status() | {:error, :not_found}
  def get_status(plugin_id) do
    case :ets.lookup(@table_name, plugin_id) do
      [{^plugin_id, current_tokens, max_tokens, refill_rate, last_refill, total_req, limited_req}] ->
        %{
          current_tokens: current_tokens,
          max_tokens: max_tokens,
          refill_rate: refill_rate,
          last_refill: last_refill,
          total_requests: total_req,
          rate_limited_requests: limited_req
        }

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Reset rate limit for a plugin (useful for testing).

  ## Examples

      RateLimiter.reset(:my_plugin)
      #=> :ok
  """
  @spec reset(plugin_id()) :: :ok
  def reset(plugin_id) do
    GenServer.call(__MODULE__, {:reset, plugin_id})
  end

  @doc """
  Configure rate limits for a specific plugin.

  ## Examples

      RateLimiter.configure(:my_plugin, %{
        max_tokens: 50,
        refill_rate: 5,
        refill_interval: 2000
      })
      #=> :ok
  """
  @spec configure(plugin_id(), rate_limit_config()) :: :ok
  def configure(plugin_id, config) do
    GenServer.call(__MODULE__, {:configure, plugin_id, config})
  end

  @doc """
  List all plugins with their current status.

  ## Examples

      RateLimiter.list_all()
      #=> [
      #     {plugin1: %{current_tokens: 45.7, max_tokens: 100, ...}},
      #     {plugin2: %{current_tokens: 23.1, max_tokens: 50, ...}}
      #   ]
  """
  @spec list_all() :: [{plugin_id(), rate_limit_status()}]
  def list_all do
    @table_name
    |> :ets.tab2list()
    |> Enum.map(fn {plugin_id, current_tokens, max_tokens, refill_rate, last_refill, total_req,
                    limited_req} ->
      status = %{
        current_tokens: current_tokens,
        max_tokens: max_tokens,
        refill_rate: refill_rate,
        last_refill: last_refill,
        total_requests: total_req,
        rate_limited_requests: limited_req
      }

      {plugin_id, status}
    end)
    |> Enum.sort_by(&elem(&1, 0))
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Create ETS table for rate limits
    :ets.new(@table_name, [:named_table, :set, :public, :compressed])

    # Get configuration
    default_limits = Keyword.get(opts, :default_limits, @default_limits)
    plugin_limits = Keyword.get(opts, :plugin_limits, %{})
    refill_interval = default_limits.refill_interval

    # Start refill timer
    timer_ref = Process.send_after(self(), :refill_tokens, refill_interval)

    state = %{
      default_limits: default_limits,
      plugin_limits: plugin_limits,
      refill_interval: refill_interval,
      refill_timer: timer_ref
    }

    Logger.info("RateLimiter started with default limits: #{inspect(default_limits)}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:reset, plugin_id}, _from, state) do
    limits = get_plugin_limits(plugin_id, state)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    :ets.insert(
      @table_name,
      {plugin_id, limits.max_tokens * 1.0, limits.max_tokens, limits.refill_rate, now, 0, 0}
    )

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:configure, plugin_id, config}, _from, state) do
    # Validate config
    with {:ok, validated_config} <- validate_rate_limit_config(config) do
      # Update plugin limits
      new_plugin_limits = Map.put(state.plugin_limits, plugin_id, validated_config)
      new_state = %{state | plugin_limits: new_plugin_limits}

      # Reinitialize the plugin with new limits
      initialize_plugin(plugin_id, validated_config)

      {:reply, :ok, new_state}
    else
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_info(:refill_tokens, state) do
    refill_all_plugins()

    # Schedule next refill
    timer_ref = Process.send_after(self(), :refill_tokens, state.refill_interval)
    new_state = %{state | refill_timer: timer_ref}

    {:noreply, new_state}
  end

  ## Private Functions

  defp wait_loop(plugin_id, start_time, timeout) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time >= timeout do
      {:error, :timeout}
    else
      case check_rate_limit(plugin_id) do
        :ok ->
          :ok

        {:error, :rate_limited} ->
          # SAFE: Rate limiter backoff - essential for proper throttling
          receive do
          after
            50 -> :ok
          end

          wait_loop(plugin_id, start_time, timeout)
      end
    end
  end

  defp initialize_plugin(plugin_id, limits \\ nil) do
    # Use provided limits or get from config
    config =
      limits ||
        get_plugin_limits(plugin_id, %{
          default_limits: @default_limits,
          plugin_limits: %{}
        })

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    :ets.insert(
      @table_name,
      {plugin_id, config.max_tokens * 1.0, config.max_tokens, config.refill_rate, now, 0, 0}
    )
  end

  defp get_plugin_limits(plugin_id, state) do
    Map.get(state.plugin_limits, plugin_id, state.default_limits)
  end

  defp refill_all_plugins do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    @table_name
    |> :ets.tab2list()
    |> Enum.each(fn {plugin_id, current_tokens, max_tokens, refill_rate, last_refill, total_req,
                     limited_req} ->
      # Calculate tokens to add based on time elapsed
      time_diff = DateTime.diff(now, last_refill, :millisecond)
      tokens_to_add = refill_rate * time_diff / 1000.0

      new_tokens = min(current_tokens + tokens_to_add, max_tokens * 1.0)

      :ets.insert(
        @table_name,
        {plugin_id, new_tokens, max_tokens, refill_rate, now, total_req, limited_req}
      )
    end)
  end

  defp validate_rate_limit_config(config) when is_map(config) do
    required_keys = [:max_tokens, :refill_rate, :refill_interval]

    with :ok <- check_required_keys(config, required_keys),
         :ok <- validate_positive_integers(config, required_keys) do
      {:ok, config}
    end
  end

  defp validate_rate_limit_config(_), do: {:error, :invalid_config_format}

  defp check_required_keys(config, required_keys) do
    missing_keys = required_keys -- Map.keys(config)

    if missing_keys == [] do
      :ok
    else
      {:error, {:missing_keys, missing_keys}}
    end
  end

  defp validate_positive_integers(config, keys) do
    invalid_values =
      keys
      |> Enum.reject(fn key ->
        value = Map.get(config, key)
        is_integer(value) and value > 0
      end)

    if invalid_values == [] do
      :ok
    else
      {:error, {:invalid_values, invalid_values}}
    end
  end
end
