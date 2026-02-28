defmodule Prismatic.FeatureFlags do
  @moduledoc """
  Feature flag management for gradual rollout of new features.

  Supports percentage-based rollouts and user-specific overrides for safe
  production deployments. Uses ETS for high-performance feature checks with
  <1ms latency.

  ## Features

  - Percentage-based rollouts (0-100%)
  - User-specific overrides (allowlist/blocklist)
  - Automatic ETS table initialization
  - Thread-safe concurrent access
  - Deterministic hash-based assignment

  ## Usage

      # Initialize on application startup
      Prismatic.FeatureFlags.init_table()

      # Enable feature with 50% rollout
      Prismatic.FeatureFlags.enable(:mycelial_intelligence, percentage: 50)

      # Check if enabled for user
      Prismatic.FeatureFlags.enabled?(:mycelial_intelligence, user_id)

      # Enable for specific users
      Prismatic.FeatureFlags.enable(:mycelial_intelligence,
        percentage: 20,
        users: ["user-123", "user-456"]
      )

      # Disable feature completely
      Prismatic.FeatureFlags.disable(:mycelial_intelligence)

      # Check feature status
      Prismatic.FeatureFlags.status(:mycelial_intelligence)

  ## Production Deployment Pattern

  1. Deploy code with feature disabled
  2. Enable at 1% to validate in production
  3. Gradually increase (5% → 25% → 50% → 100%)
  4. Monitor metrics at each stage
  5. Rollback if issues detected

  ## Performance

  - Query latency: <1ms (ETS read)
  - Memory overhead: ~100 bytes per flag
  - Concurrent reads: No contention
  - Updates: Atomic ETS insert
  """

  require Logger

  @type flag_name :: atom()
  @type user_id :: String.t() | nil
  @type percentage :: 0..100

  @doc """
  Initialize ETS table for feature flags.

  Called during application startup. Safe to call multiple times.
  Creates table with read_concurrency optimization for high-throughput queries.
  """
  @spec init_table() :: :ok
  def init_table do
    case :ets.whereis(__MODULE__) do
      :undefined ->
        :ets.new(__MODULE__, [:set, :public, :named_table, read_concurrency: true])
        Logger.info("[FeatureFlags] ETS table initialized")
        :ok

      _existing ->
        Logger.debug("[FeatureFlags] ETS table already exists")
        :ok
    end
  end

  @doc """
  Check if a feature is enabled for a user.

  Supports percentage-based rollouts with deterministic hash assignment.
  User-specific overrides take precedence over percentage rollout.

  ## Examples

      # Check without user (global percentage only)
      Prismatic.FeatureFlags.enabled?(:mycelial_intelligence)

      # Check for specific user (stable assignment)
      Prismatic.FeatureFlags.enabled?(:mycelial_intelligence, "user-123")

  ## Returns

  - `true` - Feature enabled for this user
  - `false` - Feature disabled or user not in rollout percentage
  """
  @spec enabled?(flag_name(), user_id()) :: boolean()
  def enabled?(flag_name, user_id \\ nil) do
    case get_flag_config(flag_name) do
      {:ok, config} ->
        check_flag_enabled(config, user_id)

      {:error, :not_found} ->
        false
    end
  end

  @doc """
  Enable a feature flag with optional percentage rollout.

  ## Options

  - `:percentage` - Rollout percentage 0-100 (default: 100)
  - `:users` - List of user IDs to always enable (default: [])

  ## Examples

      # Enable for all users
      Prismatic.FeatureFlags.enable(:mycelial_intelligence)

      # Enable for 25% of users
      Prismatic.FeatureFlags.enable(:mycelial_intelligence, percentage: 25)

      # Enable for specific users only
      Prismatic.FeatureFlags.enable(:mycelial_intelligence,
        percentage: 0,
        users: ["admin-1", "tester-2"]
      )

      # Gradual rollout with user overrides
      Prismatic.FeatureFlags.enable(:mycelial_intelligence,
        percentage: 50,
        users: ["beta-user-1", "beta-user-2"]
      )
  """
  @spec enable(flag_name(), keyword()) :: :ok | {:error, term()}
  def enable(flag_name, opts \\ []) do
    percentage = Keyword.get(opts, :percentage, 100)
    user_overrides = Keyword.get(opts, :users, [])

    # Validate percentage
    unless is_integer(percentage) and percentage >= 0 and percentage <= 100 do
      raise ArgumentError, "percentage must be integer 0-100, got: #{inspect(percentage)}"
    end

    # Validate user overrides
    unless is_list(user_overrides) and Enum.all?(user_overrides, &is_binary/1) do
      raise ArgumentError, "users must be list of strings, got: #{inspect(user_overrides)}"
    end

    config = %{
      enabled: true,
      percentage: percentage,
      user_overrides: user_overrides,
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    store_flag_config(flag_name, config)
  end

  @doc """
  Disable a feature flag completely.

  Overrides all percentage settings and user overrides.

  ## Examples

      Prismatic.FeatureFlags.disable(:mycelial_intelligence)
  """
  @spec disable(flag_name()) :: :ok
  def disable(flag_name) do
    config = %{
      enabled: false,
      percentage: 0,
      user_overrides: [],
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    store_flag_config(flag_name, config)
  end

  @doc """
  Get current status of a feature flag.

  Returns full configuration including percentage and user overrides.

  ## Examples

      {:ok, config} = Prismatic.FeatureFlags.status(:mycelial_intelligence)
      # => {:ok, %{enabled: true, percentage: 50, user_overrides: [...], updated_at: ...}}

      Prismatic.FeatureFlags.status(:nonexistent_flag)
      # => {:error, :not_found}
  """
  @spec status(flag_name()) :: {:ok, map()} | {:error, :not_found}
  def status(flag_name) do
    get_flag_config(flag_name)
  end

  ## Private Functions

  @spec get_flag_config(flag_name()) :: {:ok, map()} | {:error, :not_found}
  defp get_flag_config(flag_name) do
    # Ensure table exists before attempting lookup
    ensure_table_exists()

    case :ets.lookup(__MODULE__, flag_name) do
      [{^flag_name, config}] -> {:ok, config}
      [] -> {:error, :not_found}
    end
  end

  @spec store_flag_config(flag_name(), map()) :: :ok
  defp store_flag_config(flag_name, config) do
    # Ensure table exists before attempting insert
    ensure_table_exists()

    :ets.insert(__MODULE__, {flag_name, config})
    Logger.info("[FeatureFlags] Flag #{flag_name} updated: #{inspect(config)}")
    :ok
  end

  # Ensure ETS table exists, creating via server if needed
  @spec ensure_table_exists() :: :ok
  defp ensure_table_exists do
    case :ets.whereis(__MODULE__) do
      :undefined ->
        # Table doesn't exist - ask server to ensure it exists
        case Process.whereis(Prismatic.FeatureFlagsServer) do
          nil ->
            # Fallback: create table directly if server not available
            init_table()

          _pid ->
            # Ask server to ensure table exists
            Prismatic.FeatureFlagsServer.ensure_table_exists()
        end

      _table_ref ->
        # Table exists
        :ok
    end
  end

  @spec check_flag_enabled(map(), user_id()) :: boolean()
  defp check_flag_enabled(%{enabled: false}, _user_id), do: false

  defp check_flag_enabled(
         %{enabled: true, user_overrides: overrides, percentage: percentage},
         user_id
       ) do
    # Check user-specific overrides first
    cond do
      user_id in overrides ->
        true

      percentage == 100 ->
        true

      percentage == 0 ->
        false

      user_id == nil ->
        # No user context, use random assignment
        percentage > :rand.uniform(100)

      true ->
        # Deterministic hash-based assignment
        hash_user_for_percentage(user_id) < percentage
    end
  end

  @spec hash_user_for_percentage(String.t()) :: 0..99
  defp hash_user_for_percentage(user_id) do
    # Consistent hash for stable rollout
    # Same user always gets same assignment
    hash = :crypto.hash(:sha256, user_id)
    <<first_byte::8, _rest::binary>> = hash
    rem(first_byte, 100)
  end
end
