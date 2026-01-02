defmodule PrismaticCore.FeatureFlags do
  @moduledoc """
  Production-grade hierarchical feature flag system for MCP infrastructure.

  This GenServer-based system provides:
  - Hierarchical feature flags with inheritance
  - Per-user overrides
  - Percentage-based rollout (0-100%)
  - Hot-swap support via @vsn
  - ETS-backed fast lookups
  - Default-off in production

  ## Feature Hierarchy

      mcp (master)
      ├── mcp_manifest
      ├── mcp_state
      │   ├── mcp_state_read
      │   └── mcp_state_write
      ├── mcp_exec
      ├── mcp_events
      └── mcp_tools

      rate_limiting (master)
      ├── rate_limiting_user
      ├── rate_limiting_ip
      └── rate_limiting_endpoint

  ## Usage

      # Check if feature is enabled
      FeatureFlags.enabled?(:mcp, user)
      FeatureFlags.enabled?(:mcp_state_read)

      # Enable/disable features
      FeatureFlags.enable(:mcp)
      FeatureFlags.disable(:mcp_manifest)

      # Percentage-based rollout
      FeatureFlags.set_rollout(:mcp_exec, 25)  # 25% of users

      # Per-user overrides
      FeatureFlags.set_user_override(:mcp_tools, "user-123", true)

  ## Configuration

      # config/config.exs
      config :prismatic_core, :mcp_enabled, false

      # config/dev.exs
      config :prismatic_core, :mcp_enabled, true

      # config/test.exs
      config :prismatic_core, :mcp_enabled, true
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  @typedoc "Feature flag identifier"
  @type feature :: atom()

  @typedoc "User identifier (optional)"
  @type user_id :: String.t() | nil

  @typedoc "Rollout percentage (0-100)"
  @type percentage :: 0..100

  @typedoc "Feature configuration"
  @type feature_config :: %{
          enabled: boolean(),
          rollout_percentage: percentage(),
          user_overrides: %{user_id() => boolean()}
        }

  @doc """
  Starts the FeatureFlags GenServer.

  ## Options

    * `:name` - The name to register the GenServer (default: `__MODULE__`)
    * `:ets_table` - The name for the ETS table (default: `:feature_flags`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticCore.FeatureFlags.start_link(arg_1)
    result

    iex> PrismaticCore.FeatureFlags.start_link(arg_2)
    result

    iex> PrismaticCore.FeatureFlags.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  ## Client API

  @doc """
  Checks if a feature is enabled for the given user.

  Features inherit from their parent if not explicitly configured.
  User overrides take precedence over global settings.
  Rollout percentage is evaluated based on user_id hash.

  ## Examples

      iex> PrismaticCore.FeatureFlags.enabled?(:mcp)
      true

      iex> PrismaticCore.FeatureFlags.enabled?(:mcp_state_read, "user-123")
      true
  """
  @spec enabled?(feature(), user_id()) :: boolean()
  def enabled?(feature, user_id \\ nil) when is_atom(feature) do
    GenServer.call(__MODULE__, {:enabled?, feature, user_id}, 30_000)
  end

  @doc """
  Enables a feature globally.

  ## Examples

      iex> PrismaticCore.FeatureFlags.enable(:mcp)
      :ok
  """
  @spec enable(feature()) :: :ok
  def enable(feature) when is_atom(feature) do
    GenServer.call(__MODULE__, {:enable, feature}, 30_000)
  end

  @doc """
  Disables a feature globally.

  ## Examples

      iex> PrismaticCore.FeatureFlags.disable(:mcp)
      :ok
  """
  @spec disable(feature()) :: :ok
  def disable(feature) when is_atom(feature) do
    GenServer.call(__MODULE__, {:disable, feature}, 30_000)
  end

  @doc """
  Sets the rollout percentage for a feature (0-100).

  ## Examples

      iex> PrismaticCore.FeatureFlags.set_rollout(:mcp_exec, 25)
      :ok

      iex> PrismaticCore.FeatureFlags.set_rollout(:mcp_exec, 150)
      {:error, :invalid_percentage}
  """
  @spec set_rollout(feature(), percentage()) :: :ok | {:error, :invalid_percentage}
  def set_rollout(feature, percentage)
      when is_atom(feature) and is_integer(percentage) and percentage >= 0 and percentage <= 100 do
    GenServer.call(__MODULE__, {:set_rollout, feature, percentage}, 30_000)
  end

  def set_rollout(_feature, _percentage), do: {:error, :invalid_percentage}

  @doc """
  Sets a user-specific override for a feature.

  ## Examples

      iex> PrismaticCore.FeatureFlags.set_user_override(:mcp_tools, "user-123", true)
      :ok
  """
  @spec set_user_override(feature(), user_id(), boolean()) :: :ok
  def set_user_override(feature, user_id, enabled)
      when is_atom(feature) and is_binary(user_id) and is_boolean(enabled) do
    GenServer.call(__MODULE__, {:set_user_override, feature, user_id, enabled}, 30_000)
  end

  @doc """
  Gets the current configuration for a feature.

  ## Examples

      iex> PrismaticCore.FeatureFlags.get_config(:mcp)
      {:ok, %{enabled: true, rollout_percentage: 100, user_overrides: %{}}}
  """
  @spec get_config(feature()) :: {:ok, feature_config()} | {:error, :not_found}
  def get_config(feature) when is_atom(feature) do
    GenServer.call(__MODULE__, {:get_config, feature}, 30_000)
  end

  @doc """
  Lists all configured features.

  ## Examples

      iex> PrismaticCore.FeatureFlags.list_features()
      [:mcp, :mcp_manifest, :mcp_state, :mcp_state_read, :mcp_state_write]
  """
  @spec list_features() :: [feature()]
  def list_features do
    GenServer.call(__MODULE__, :list_features, 30_000)
  end

  @doc """
  Resets all feature flags to default configuration.

  ## Examples

      iex> PrismaticCore.FeatureFlags.reset()
      :ok
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticCore.FeatureFlags.init([])
    result

    iex> PrismaticCore.FeatureFlags.init([])
    result

    iex> PrismaticCore.FeatureFlags.init([])
    result
  """
  def init(opts) do
    ets_table = Keyword.get(opts, :ets_table, :feature_flags)

    # Create ETS table for fast lookups
    ^ets_table = :ets.new(ets_table, [:named_table, :set, :protected, read_concurrency: true])

    # Initialize with default configuration
    state = %{
      ets_table: ets_table,
      hierarchy: build_hierarchy(),
      master_enabled: Application.get_env(:prismatic_core, :mcp_enabled, false)
    }

    # Load initial configuration
    initialize_features(state)

    Logger.info("FeatureFlags initialized with master toggle: #{state.master_enabled}")

    {:ok, state}
  end

  @impl true
  def handle_call({:enabled?, feature, user_id}, _from, state) do
    enabled = check_enabled(feature, user_id, state)
    {:reply, enabled, state}
  end

  @impl true
  def handle_call({:enable, feature}, _from, state) do
    update_feature(feature, fn config -> %{config | enabled: true} end, state)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:disable, feature}, _from, state) do
    update_feature(feature, fn config -> %{config | enabled: false} end, state)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:set_rollout, feature, percentage}, _from, state) do
    update_feature(feature, fn config -> %{config | rollout_percentage: percentage} end, state)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:set_user_override, feature, user_id, enabled}, _from, state) do
    update_feature(
      feature,
      fn config ->
        %{config | user_overrides: Map.put(config.user_overrides, user_id, enabled)}
      end,
      state
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:get_config, feature}, _from, state) do
    case :ets.lookup(state.ets_table, feature) do
      [{^feature, config}] -> {:reply, {:ok, config}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticCore.FeatureFlags.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticCore.FeatureFlags.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticCore.FeatureFlags.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:list_features, _from, state) do
    features =
      :ets.tab2list(state.ets_table)
      |> Enum.map(fn {feature, _config} -> feature end)
      |> Enum.sort()

    {:reply, features, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(state.ets_table)
    initialize_features(state)
    {:reply, :ok, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  @doc """
  Executes code change.

    iex> PrismaticCore.FeatureFlags.code_change(arg_1, %{}, arg_1)
    result

    iex> PrismaticCore.FeatureFlags.code_change(arg_2, %{}, arg_2)
    result

    iex> PrismaticCore.FeatureFlags.code_change(arg_3, %{}, arg_3)
    result
  """
  def code_change(_old_vsn, state, _extra) do
    # Support hot code swapping
    Logger.info("FeatureFlags code changed, reloading configuration")
    {:ok, state}
  end

  ## Private Functions

  # Builds the feature hierarchy
  defp build_hierarchy do
    %{
      mcp: [:mcp_manifest, :mcp_state, :mcp_exec, :mcp_events, :mcp_tools],
      mcp_state: [:mcp_state_read, :mcp_state_write],
      rate_limiting: [:rate_limiting_user, :rate_limiting_ip, :rate_limiting_endpoint]
    }
  end

  # Initializes all features with default configuration
  defp initialize_features(state) do
    default_config = %{
      enabled: state.master_enabled,
      rollout_percentage: if(state.master_enabled, do: 100, else: 0),
      user_overrides: %{}
    }

    # Initialize all features in hierarchy
    all_features = get_all_features(state.hierarchy)

    Enum.each(all_features, fn feature ->
      :ets.insert(state.ets_table, {feature, default_config})
    end)
  end

  # Gets all features from hierarchy (including nested)
  defp get_all_features(hierarchy) do
    hierarchy
    |> Enum.flat_map(fn {parent, children} ->
      [parent | children]
    end)
    |> Enum.uniq()
  end

  # Checks if a feature is enabled for a user
  defp check_enabled(feature, user_id, state) do
    case :ets.lookup(state.ets_table, feature) do
      [{^feature, config}] ->
        # Check user override first
        case Map.get(config.user_overrides, user_id) do
          nil ->
            # If feature is explicitly configured, use its value
            if config.enabled do
              check_rollout(user_id, config.rollout_percentage)
            else
              # Feature is explicitly disabled
              false
            end

          override ->
            override
        end

      [] ->
        # Feature not found in config, check parent
        check_parent_enabled(feature, user_id, state)
    end
  end

  # Checks if parent feature is enabled
  defp check_parent_enabled(feature, user_id, state) do
    case find_parent(feature, state.hierarchy) do
      nil -> false
      parent -> check_enabled(parent, user_id, state)
    end
  end

  # Finds the parent feature in hierarchy
  defp find_parent(feature, hierarchy) do
    Enum.find_value(hierarchy, fn {parent, children} ->
      if feature in children, do: parent, else: nil
    end)
  end

  # Checks if user is in rollout percentage
  defp check_rollout(nil, percentage), do: percentage == 100

  defp check_rollout(user_id, percentage) when is_binary(user_id) do
    # Hash user_id to get consistent rollout
    hash = :erlang.phash2(user_id, 100)
    hash < percentage
  end

  # Updates a feature configuration
  defp update_feature(feature, update_fn, state) do
    config =
      case :ets.lookup(state.ets_table, feature) do
        [{^feature, existing_config}] ->
          update_fn.(existing_config)

        [] ->
          default_config = %{
            enabled: false,
            rollout_percentage: 0,
            user_overrides: %{}
          }

          update_fn.(default_config)
      end

    :ets.insert(state.ets_table, {feature, config})
  end
end
