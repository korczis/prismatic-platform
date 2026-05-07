defmodule Sparkline.FeatureFlags do
  @moduledoc """
  Feature flag management for gradual rollout of vision processing features.

  Supports percentage-based rollout, user-specific flags, and emergency kill switches.
  """

  use GenServer
  require Logger

  # Use unique table name to avoid conflicts with PrismaticCore.FeatureFlags
  @table_name :sparkline_feature_flags
  @default_flags %{
    vision_processing: %{
      enabled: false,
      rollout_percentage: 0,
      allowed_users: [],
      allowed_workspaces: [],
      description: "Vision processing with Vix/libvips backend"
    },
    image_preflight: %{
      enabled: false,
      rollout_percentage: 0,
      allowed_users: [],
      allowed_workspaces: [],
      description: "Image preflight validation"
    },
    anthropic_vision: %{
      enabled: true,
      rollout_percentage: 100,
      allowed_users: [],
      allowed_workspaces: [],
      description: "Anthropic Claude vision API"
    }
  }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if a feature is enabled for a given context.

  ## Examples

      iex> FeatureFlags.enabled?(:vision_processing)
      false

      iex> FeatureFlags.enabled?(:vision_processing, user_id: "user_123")
      true # if user is in rollout percentage or allowed list

      iex> FeatureFlags.enabled?(:vision_processing, workspace_id: "ws_456")
      true # if workspace is in allowed list
  """
  @spec enabled?(atom(), keyword()) :: boolean()
  def enabled?(flag_name, context \\ []) do
    GenServer.call(__MODULE__, {:check_flag, flag_name, context}, 5_000)
  rescue
    _ ->
      # Default to safe state if feature flag service is down
      Logger.error("Feature flag service unavailable, defaulting to disabled")
      false
  end

  @doc """
  Update a feature flag configuration.

  ## Examples

      iex> FeatureFlags.update(:vision_processing, enabled: true, rollout_percentage: 5)
      :ok
  """
  @spec update(atom(), keyword()) :: :ok | {:error, term()}
  def update(flag_name, attrs) do
    GenServer.call(__MODULE__, {:update_flag, flag_name, attrs}, 5_000)
  end

  @doc """
  Emergency kill switch - disable all feature flags immediately.
  """
  @spec emergency_disable_all() :: :ok
  def emergency_disable_all do
    GenServer.call(__MODULE__, :emergency_disable_all, 5_000)
  end

  @doc """
  Get current configuration for all flags.
  """
  @spec get_all() :: map()
  def get_all do
    GenServer.call(__MODULE__, :get_all, 5_000)
  end

  @doc """
  Set rollout percentage for canary deployment.

  ## Examples

      # Gradual rollout
      iex> FeatureFlags.set_rollout(:vision_processing, 5)   # 5% of users
      iex> FeatureFlags.set_rollout(:vision_processing, 25)  # 25% of users
      iex> FeatureFlags.set_rollout(:vision_processing, 50)  # 50% of users
      iex> FeatureFlags.set_rollout(:vision_processing, 100) # Full rollout
  """
  @spec set_rollout(atom(), integer()) :: :ok | {:error, term()}
  def set_rollout(flag_name, percentage) when percentage >= 0 and percentage <= 100 do
    update(flag_name, rollout_percentage: percentage, enabled: percentage > 0)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create or get ETS table for fast lookups
    ensure_table_exists()

    # Load initial flags from config or database
    flags = load_flags()

    # Store in ETS for fast access
    Enum.each(flags, fn {name, config} ->
      :ets.insert(@table_name, {name, config})
    end)

    # Schedule periodic reload from database
    schedule_reload()

    {:ok, %{flags: flags}}
  end

  @impl true
  def handle_call({:check_flag, flag_name, context}, _from, state) do
    result =
      case :ets.lookup(@table_name, flag_name) do
        [{^flag_name, config}] ->
          check_flag_enabled?(config, context)

        [] ->
          false
      end

    # Emit telemetry event
    :telemetry.execute(
      [:sparkline, :feature_flag, :checked],
      %{flag: flag_name, enabled: result},
      %{context: context}
    )

    {:reply, result, state}
  end

  @impl true
  def handle_call({:update_flag, flag_name, attrs}, _from, state) do
    case Map.get(state.flags, flag_name) do
      nil ->
        {:reply, {:error, :unknown_flag}, state}

      current_config ->
        new_config = Map.merge(current_config, Map.new(attrs))

        # Update ETS
        :ets.insert(@table_name, {flag_name, new_config})

        # Update state
        new_flags = Map.put(state.flags, flag_name, new_config)

        # Persist to database (async)
        persist_flags_async(new_flags)

        # Log the change
        Logger.info("Feature flag updated: #{flag_name} - #{inspect(attrs)}")

        # Emit telemetry
        :telemetry.execute(
          [:sparkline, :feature_flag, :updated],
          %{flag: flag_name},
          %{config: new_config}
        )

        {:reply, :ok, %{state | flags: new_flags}}
    end
  end

  @impl true
  def handle_call(:emergency_disable_all, _from, state) do
    Logger.error("EMERGENCY: Disabling all feature flags")

    disabled_flags =
      state.flags
      |> Enum.map(fn {name, config} ->
        disabled = Map.put(config, :enabled, false)
        :ets.insert(@table_name, {name, disabled})
        {name, disabled}
      end)
      |> Map.new()

    # Persist immediately
    persist_flags_async(disabled_flags)

    # Emit telemetry
    :telemetry.execute(
      [:sparkline, :feature_flag, :emergency_disabled],
      %{count: map_size(disabled_flags)},
      %{}
    )

    {:reply, :ok, %{state | flags: disabled_flags}}
  end

  @impl true
  def handle_call(:get_all, _from, state) do
    {:reply, state.flags, state}
  end

  @impl true
  def handle_info(:reload_flags, state) do
    # Reload flags from database
    new_flags = load_flags()

    # Update ETS
    Enum.each(new_flags, fn {name, config} ->
      :ets.insert(@table_name, {name, config})
    end)

    # Schedule next reload
    schedule_reload()

    {:noreply, %{state | flags: new_flags}}
  end

  ## Private Functions

  defp ensure_table_exists do
    case :ets.whereis(@table_name) do
      :undefined ->
        # Table doesn't exist, try to create it
        try do
          # Check if table already exists first to avoid race conditions
          existing_table = :ets.whereis(@table_name)

          if existing_table == :undefined do
            # Use :public to allow any process to write to the table
            # This prevents "insufficient access rights" errors
            :ets.new(@table_name, [:set, :public, :named_table, {:write_concurrency, false}])
            Logger.debug("Created new ETS table: #{@table_name}")
          else
            Logger.debug("ETS table #{@table_name} already exists")
          end
        rescue
          ArgumentError ->
            # Another process created it between our check and creation attempt
            # This is fine, just use the existing table
            Logger.debug("ETS table #{@table_name} already exists (race condition handled)")
        end

      tid ->
        # Table already exists, reuse it
        Logger.debug("Reusing existing ETS table: #{@table_name} (tid: #{inspect(tid)})")
        tid
    end
  end

  defp check_flag_enabled?(%{enabled: false}, _context), do: false

  defp check_flag_enabled?(%{enabled: true} = config, context) do
    cond do
      # Check if user is in allowed list
      user_allowed?(config, Map.get(context, :user_id)) -> true
      # Check if workspace is in allowed list
      workspace_allowed?(config, Map.get(context, :workspace_id)) -> true
      # Check rollout percentage
      in_rollout_percentage?(config, context) -> true
      # Default to disabled
      true -> false
    end
  end

  defp user_allowed?(%{allowed_users: users}, user_id) when is_binary(user_id) do
    user_id in users
  end

  defp user_allowed?(_, _), do: false

  defp workspace_allowed?(%{allowed_workspaces: workspaces}, workspace_id)
       when is_binary(workspace_id) do
    workspace_id in workspaces
  end

  defp workspace_allowed?(_, _), do: false

  defp in_rollout_percentage?(%{rollout_percentage: 100}, _context), do: true
  defp in_rollout_percentage?(%{rollout_percentage: 0}, _context), do: false

  defp in_rollout_percentage?(%{rollout_percentage: percentage}, context) do
    # Use consistent hashing based on user or workspace ID
    identifier = context[:user_id] || Map.get(context, :workspace_id, :rand).uniform()

    hash = :erlang.phash2(identifier, 100)
    hash < percentage
  end

  defp load_flags do
    # In production, load from database or configuration service
    # For now, return defaults merged with environment config
    env_flags = Application.get_env(:sparkline, :feature_flags, %{})
    Map.merge(@default_flags, env_flags)
  end

  defp persist_flags_async(flags) do
    # In production, persist to database
    Task.start(fn ->
      # Simulate database write with non-blocking delay
      receive do
      after
        10 -> :ok
      end

      Logger.debug("Feature flags persisted: #{inspect(Map.keys(flags))}")
    end)
  end

  defp schedule_reload do
    # Reload every 30 seconds in production
    Process.send_after(self(), :reload_flags, :timer.seconds(30))
  end
end
