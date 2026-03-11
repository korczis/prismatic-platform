defmodule PrismaticDisasterRecovery.Config do
  @moduledoc """
  Configuration management for disaster recovery system.

  Provides runtime configuration, environment-specific settings,
  and configuration validation for all DR components.
  """

  use GenServer
  require Logger

  @type backup_target :: %{
    id: String.t(),
    type: :database | :file_system | :configuration | :application_state,
    priority: :critical | :high | :medium | :low,
    source: String.t(),
    retention_days: pos_integer(),
    backup_frequency: String.t(),  # cron expression
    encryption_enabled: boolean(),
    compression_enabled: boolean(),
    cross_region_replication: boolean(),
    rto_minutes: pos_integer(),  # Recovery Time Objective
    rpo_minutes: pos_integer()   # Recovery Point Objective
  }

  @type region_config :: %{
    name: String.t(),
    primary: boolean(),
    storage_backend: :s3 | :gcs | :azure_blob | :local,
    credentials: map(),
    endpoints: map(),
    health_check_url: String.t()
  }

  @default_config %{
    backup_targets: [],
    regions: [],
    global_retention_days: 365,
    max_concurrent_backups: 5,
    encryption_key_rotation_days: 90,
    health_check_interval_seconds: 30,
    alert_channels: [:email, :slack, :pagerduty],
    business_hours: %{
      timezone: "UTC",
      start_hour: 9,
      end_hour: 17,
      weekdays_only: true
    },
    maintenance_windows: []
  }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get_config() :: map()
  def get_config do
    GenServer.call(__MODULE__, :get_config)
  end

  @spec get_backup_targets() :: [backup_target()]
  def get_backup_targets do
    GenServer.call(__MODULE__, :get_backup_targets)
  end

  @spec get_regions() :: [region_config()]
  def get_regions do
    GenServer.call(__MODULE__, :get_regions)
  end

  @spec get_primary_region() :: region_config() | nil
  def get_primary_region do
    GenServer.call(__MODULE__, :get_primary_region)
  end

  @spec get_secondary_regions() :: [region_config()]
  def get_secondary_regions do
    GenServer.call(__MODULE__, :get_secondary_regions)
  end

  @spec validate_config(map()) :: {:ok, map()} | {:error, [String.t()]}
  def validate_config(config) do
    GenServer.call(__MODULE__, {:validate_config, config})
  end

  @spec reload_config() :: :ok
  def reload_config do
    GenServer.cast(__MODULE__, :reload_config)
  end

  @doc """
  Gets a configuration value with a default fallback.
  """
  @spec get(atom(), any()) :: any()
  def get(key, default \\ nil) do
    try do
      config = GenServer.call(__MODULE__, :get_config)
      Map.get(config, key, default)
    catch
      :exit, _ -> default
    end
  end

  @doc """
  Returns the names of all configured regions.
  """
  @spec get_region_names() :: [String.t()]
  def get_region_names do
    try do
      regions = GenServer.call(__MODULE__, :get_regions)
      Enum.map(regions, & &1.name)
    catch
      :exit, _ -> ["local"]
    end
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    config = load_config()

    case validate_config_internal(config) do
      {:ok, validated_config} ->
        schedule_config_refresh()
        Logger.info("Disaster Recovery configuration loaded successfully")
        {:ok, validated_config}

      {:error, errors} ->
        Logger.error("Invalid disaster recovery configuration: #{inspect(errors)}")
        {:stop, {:config_error, errors}}
    end
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:get_backup_targets, _from, %{backup_targets: targets} = state) do
    {:reply, targets, state}
  end

  @impl true
  def handle_call(:get_regions, _from, %{regions: regions} = state) do
    {:reply, regions, state}
  end

  @impl true
  def handle_call(:get_primary_region, _from, %{regions: regions} = state) do
    primary = Enum.find(regions, & &1.primary)
    {:reply, primary, state}
  end

  @impl true
  def handle_call(:get_secondary_regions, _from, %{regions: regions} = state) do
    secondaries = Enum.reject(regions, & &1.primary)
    {:reply, secondaries, state}
  end

  @impl true
  def handle_call({:validate_config, config}, _from, state) do
    result = validate_config_internal(config)
    {:reply, result, state}
  end

  @impl true
  def handle_cast(:reload_config, _state) do
    config = load_config()

    case validate_config_internal(config) do
      {:ok, validated_config} ->
        Logger.info("Configuration reloaded successfully")
        {:noreply, validated_config}

      {:error, errors} ->
        Logger.error("Failed to reload configuration: #{inspect(errors)}")
        {:noreply, @default_config}
    end
  end

  @impl true
  def handle_info(:refresh_config, state) do
    GenServer.cast(__MODULE__, :reload_config)
    schedule_config_refresh()
    {:noreply, state}
  end

  ## Private Functions

  defp load_config do
    env_config = Application.get_env(:prismatic_disaster_recovery, :config, %{})
    config = Map.merge(@default_config, env_config)

    # Ensure at least one region is configured (default to local for dev/test)
    if Enum.empty?(config[:regions] || []) do
      Map.put(config, :regions, [default_local_region()])
    else
      config
    end
  end

  defp default_local_region do
    %{
      name: "local",
      primary: true,
      storage_backend: :local,
      credentials: %{},
      endpoints: %{},
      health_check_url: "http://localhost:4000/api/health"
    }
  end

  defp validate_config_internal(config) do
    errors = []

    errors = validate_backup_targets(config[:backup_targets] || [], errors)
    errors = validate_regions(config[:regions] || [], errors)
    errors = validate_global_settings(config, errors)

    if Enum.empty?(errors) do
      {:ok, config}
    else
      {:error, errors}
    end
  end

  defp validate_backup_targets(targets, errors) do
    Enum.reduce(targets, errors, fn target, acc ->
      case validate_backup_target(target) do
        :ok -> acc
        {:error, target_errors} -> acc ++ target_errors
      end
    end)
  end

  defp validate_backup_target(%{id: id} = target) when is_binary(id) do
    required_fields = [:type, :priority, :source, :retention_days, :backup_frequency]

    missing_fields =
      required_fields
      |> Enum.reject(&Map.has_key?(target, &1))

    if Enum.empty?(missing_fields) do
      validate_target_values(target)
    else
      {:error, ["Target #{id}: missing required fields: #{inspect(missing_fields)}"]}
    end
  end

  defp validate_backup_target(_target) do
    {:error, ["Backup target must have an 'id' field"]}
  end

  defp validate_target_values(target) do
    errors = []

    # Validate type
    errors = if target.type in [:database, :file_system, :configuration, :application_state] do
      errors
    else
      ["Invalid backup type: #{target.type}" | errors]
    end

    # Validate priority
    errors = if target.priority in [:critical, :high, :medium, :low] do
      errors
    else
      ["Invalid priority: #{target.priority}" | errors]
    end

    # Validate cron expression
    errors = case Crontab.CronExpression.Parser.parse(target.backup_frequency) do
      {:ok, _} -> errors
      {:error, _} -> ["Invalid cron expression: #{target.backup_frequency}" | errors]
    end

    if Enum.empty?(errors) do
      :ok
    else
      {:error, errors}
    end
  end

  defp validate_regions(regions, errors) do
    primary_count = Enum.count(regions, & &1[:primary] == true)

    cond do
      Enum.empty?(regions) ->
        ["At least one region must be configured" | errors]

      primary_count == 0 ->
        ["Exactly one primary region must be configured" | errors]

      primary_count > 1 ->
        ["Only one primary region allowed, found #{primary_count}" | errors]

      true ->
        validate_each_region(regions, errors)
    end
  end

  defp validate_each_region(regions, errors) do
    Enum.reduce(regions, errors, fn region, acc ->
      required_fields = [:name, :storage_backend, :credentials, :endpoints]
      missing_fields =
        required_fields
        |> Enum.reject(&Map.has_key?(region, &1))

      if Enum.empty?(missing_fields) do
        acc
      else
        ["Region #{region[:name]}: missing fields: #{inspect(missing_fields)}" | acc]
      end
    end)
  end

  defp validate_global_settings(config, errors) do
    errors = if is_integer(Map.get(config, :max_concurrent_backups)) and Map.get(config, :max_concurrent_backups) > 0 do
      errors
    else
      ["max_concurrent_backups must be a positive integer" | errors]
    end

    errors = if is_integer(Map.get(config, :global_retention_days)) and Map.get(config, :global_retention_days) > 0 do
      errors
    else
      ["global_retention_days must be a positive integer" | errors]
    end

    errors
  end

  defp schedule_config_refresh do
    # Refresh configuration every 5 minutes
    Process.send_after(self(), :refresh_config, :timer.minutes(5))
  end
end