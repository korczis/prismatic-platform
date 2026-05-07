defmodule AiDrift.Production.ConfigurationManager do
  @moduledoc """
  Hot-Swappable Configuration Management for AI Drift Production System.

  Provides zero-downtime parameter updates with:
  - ETS-backed configuration storage for sub-ms access
  - Policy versioning with instant rollback capability
  - Configuration validation before activation
  - Gradual rollout with canary deployment patterns
  - Rollback safety with configuration history

  ## Performance Targets

  - Parameter update deployment: <10ms
  - Configuration lookup: <1ms
  - Rollback execution: <5ms
  - Validation time: <50ms

  ## Hot Configuration Architecture

  ```
  [Configuration Request] → [Validator] → [ETS Update] → [Version Control]
                                               ↓
  [Production Requests] → [ETS Lookup] → [Active Config] → [Response]
  ```
  """

  use GenServer
  require Logger

  alias AiDrift.Policy

  @enforce_keys [:current_version, :configuration_history]
  defstruct [
    :current_version,
    :configuration_history,
    validation_enabled: true,
    max_history_size: 100,
    rollback_enabled: true
  ]

  @type t :: %__MODULE__{
    current_version: String.t(),
    configuration_history: list(),
    validation_enabled: boolean(),
    max_history_size: pos_integer(),
    rollback_enabled: boolean()
  }

  @config_table :ai_drift_hot_config
  @version_table :ai_drift_config_versions

  # GenServer API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Update configuration with hot-swapping and validation.

  ## Options

  - `:validate` - Validate configuration before applying (default: true)
  - `:create_backup` - Create rollback point (default: true)
  - `:gradual_rollout` - Enable gradual rollout (default: false)
  - `:rollout_steps` - Steps for gradual rollout (default: [25, 50, 75, 100])

  ## Returns

  `{:ok, version}` with new configuration version, or `{:error, reason}`.
  """
  @spec update_hot_config(map(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def update_hot_config(new_config, opts \\ []) do
    GenServer.call(__MODULE__, {:update_hot_config, new_config, opts}, 5_000)
  end

  @doc """
  Get current active configuration.

  Optimized for sub-millisecond ETS lookup performance.
  """
  @spec get_active_config() :: {:ok, map()} | {:error, String.t()}
  def get_active_config do
    case :ets.lookup(@config_table, :active) do
      [{:active, config}] -> {:ok, config}
      [] -> {:error, "No active configuration"}
    end
  end

  @doc """
  Get configuration by version.
  """
  @spec get_config_version(String.t()) :: {:ok, map()} | {:error, String.t()}
  def get_config_version(version) do
    case :ets.lookup(@version_table, version) do
      [{^version, config}] -> {:ok, config}
      [] -> {:error, "Version not found: #{version}"}
    end
  end

  @doc """
  Rollback to previous configuration version.
  """
  @spec rollback_to_version(String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def rollback_to_version(version) do
    GenServer.call(__MODULE__, {:rollback_to_version, version}, 5_000)
  end

  @doc """
  Rollback configuration for specific policy.
  """
  @spec rollback_configuration(Policy.t()) :: :ok
  def rollback_configuration(policy) do
    GenServer.cast(__MODULE__, {:rollback_configuration, policy})
  end

  @doc """
  List all configuration versions.
  """
  @spec list_versions() :: {:ok, list()}
  def list_versions do
    GenServer.call(__MODULE__, :list_versions, 5_000)
  end

  @doc """
  Validate configuration without applying.
  """
  @spec validate_config(map()) :: :ok | {:error, String.t()}
  def validate_config(config) do
    GenServer.call(__MODULE__, {:validate_config, config}, 5_000)
  end

  @doc """
  Get configuration update statistics.
  """
  @spec get_update_stats() :: {:ok, map()}
  def get_update_stats do
    GenServer.call(__MODULE__, :get_update_stats, 5_000)
  end

  @doc """
  Enable or disable gradual rollout mode.
  """
  @spec set_gradual_rollout(boolean()) :: :ok
  def set_gradual_rollout(enabled) do
    GenServer.cast(__MODULE__, {:set_gradual_rollout, enabled})
  end

  # GenServer Implementation

  @impl true
  def init(opts) do
    # Create ETS tables for hot configuration
    :ets.new(@config_table, [:named_table, :set, :public, {:read_concurrency, true}])
    :ets.new(@version_table, [:named_table, :set, :public, {:read_concurrency, true}])

    # Initialize with default configuration
    default_config = create_default_config()
    initial_version = generate_version()

    :ets.insert(@config_table, {:active, default_config})
    :ets.insert(@version_table, {initial_version, default_config})

    state = %__MODULE__{
      current_version: initial_version,
      configuration_history: [{initial_version, default_config, System.monotonic_time(:millisecond)}],
      validation_enabled: Keyword.get(opts, :validation_enabled, true),
      max_history_size: Keyword.get(opts, :max_history_size, 100),
      rollback_enabled: Keyword.get(opts, :rollback_enabled, true)
    }

    Logger.info("Configuration Manager started with version: #{initial_version}")

    {:ok, state}
  end

  @impl true
  def handle_call({:update_hot_config, new_config, opts}, _from, state) do
    validate = Keyword.get(opts, :validate, true)
    create_backup = Keyword.get(opts, :create_backup, true)
    gradual_rollout = Keyword.get(opts, :gradual_rollout, false)

    start_time = System.monotonic_time(:microsecond)

    try do
      # Step 1: Validate configuration if enabled
      if validate and state.validation_enabled do
        case validate_configuration(new_config) do
          :ok -> :ok
          {:error, reason} -> throw({:validation_error, reason})
        end
      end

      # Step 2: Create backup if requested
      backup_version = if create_backup do
        create_configuration_backup(state.current_version)
      else
        nil
      end

      # Step 3: Generate new version
      new_version = generate_version()

      # Step 4: Apply configuration update
      if gradual_rollout do
        rollout_steps = Keyword.get(opts, :rollout_steps, [25, 50, 75, 100])
        apply_gradual_rollout(new_config, new_version, rollout_steps)
      else
        apply_immediate_update(new_config, new_version)
      end

      # Step 5: Update configuration history
      new_history_entry = {new_version, new_config, System.monotonic_time(:millisecond)}
      updated_history = add_to_history(state.configuration_history, new_history_entry, state.max_history_size)

      # Step 6: Update state
      new_state = %{state |
        current_version: new_version,
        configuration_history: updated_history
      }

      # Step 7: Emit telemetry
      update_time_microseconds = System.monotonic_time(:microsecond) - start_time

      :telemetry.execute([:ai_drift, :production, :configuration_update], %{
        update_time_microseconds: update_time_microseconds
      }, %{
        version: new_version,
        backup_created: not is_nil(backup_version),
        gradual_rollout: gradual_rollout
      })

      Logger.info("Configuration updated to version #{new_version} in #{div(update_time_microseconds, 1000)}ms")

      {:reply, {:ok, new_version}, new_state}

    catch
      {:validation_error, reason} ->
        Logger.error("Configuration validation failed: #{reason}")
        {:reply, {:error, reason}, state}

      {:update_error, reason} ->
        Logger.error("Configuration update failed: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:rollback_to_version, version}, _from, state) do
    if not state.rollback_enabled do
      {:reply, {:error, "Rollback is disabled"}, state}
    else
      case :ets.lookup(@version_table, version) do
        [{^version, config}] ->
          # Execute rollback
          :ets.insert(@config_table, {:active, config})

          # Add rollback entry to history
          rollback_entry = {"rollback_to_#{version}", config, System.monotonic_time(:millisecond)}
          updated_history = add_to_history(state.configuration_history, rollback_entry, state.max_history_size)

          new_state = %{state |
            current_version: version,
            configuration_history: updated_history
          }

          Logger.info("Configuration rolled back to version: #{version}")

          {:reply, {:ok, version}, new_state}

        [] ->
          {:reply, {:error, "Version not found: #{version}"}, state}
      end
    end
  end

  @impl true
  def handle_call(:list_versions, _from, state) do
    versions = Enum.map(state.configuration_history, fn {version, _config, timestamp} ->
      %{
        version: version,
        timestamp: timestamp,
        human_readable: format_timestamp(timestamp)
      }
    end)

    {:reply, {:ok, versions}, state}
  end

  @impl true
  def handle_call({:validate_config, config}, _from, state) do
    result = validate_configuration(config)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_update_stats, _from, state) do
    stats = %{
      current_version: state.current_version,
      total_updates: length(state.configuration_history),
      validation_enabled: state.validation_enabled,
      rollback_enabled: state.rollback_enabled,
      history_size: length(state.configuration_history),
      max_history_size: state.max_history_size,
      latest_updates: Enum.take(state.configuration_history, 5)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:rollback_configuration, policy}, state) do
    # Find previous version that didn't include this policy
    case find_rollback_target(policy, state.configuration_history) do
      {:ok, target_version} ->
        # Perform rollback
        handle_call({:rollback_to_version, target_version}, nil, state)

      {:error, _reason} ->
        Logger.warning("Cannot find suitable rollback target for policy: #{policy.version}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:set_gradual_rollout, enabled}, state) do
    Logger.info("Gradual rollout #{if enabled, do: "enabled", else: "disabled"}")

    # Store rollout preference in ETS for fast access
    :ets.insert(@config_table, {:gradual_rollout_enabled, enabled})

    {:noreply, state}
  end

  @impl true
  def handle_info({:continue_rollout, {config, version, remaining_steps, step_index}}, state) do
    # Continue with remaining rollout steps
    execute_rollout_steps(config, version, remaining_steps, step_index)

    {:noreply, state}
  end

  # Private Functions

  defp create_default_config do
    %{
      decision_timeout: 100,
      parameter_update_timeout: 10,
      monitoring_refresh_rate: 5_000,
      ab_evaluation_timeout: 1_000,
      max_concurrent_decisions: 1_000,
      cache_ttl: 60_000,
      telemetry_buffer_size: 1_000,
      performance_targets: %{
        decision_latency_p95: 100,
        parameter_update_time: 10,
        monitoring_refresh: 5_000,
        ab_evaluation: 1_000
      },
      policy_defaults: %{
        confidence_level: 0.95,
        bootstrap_samples: 200,
        stability_scale: 0.1,
        recalibration_psi_threshold: 0.1
      }
    }
  end

  defp generate_version do
    timestamp = System.monotonic_time(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "v#{timestamp}_#{random}"
  end

  defp validate_configuration(config) do
    required_fields = [
      :decision_timeout,
      :parameter_update_timeout,
      :monitoring_refresh_rate,
      :performance_targets
    ]

    # Check required fields
    case Enum.find(required_fields, fn field -> not Map.has_key?(config, field) end) do
      nil -> validate_field_values(config)
      missing_field -> {:error, "Missing required field: #{missing_field}"}
    end
  end

  defp validate_field_values(config) do
    validations = [
      {:decision_timeout, config.decision_timeout, &is_positive_integer/1, "Must be positive integer"},
      {:parameter_update_timeout, config.parameter_update_timeout, &is_positive_integer/1, "Must be positive integer"},
      {:monitoring_refresh_rate, config.monitoring_refresh_rate, &is_positive_integer/1, "Must be positive integer"}
    ]

    case Enum.find(validations, fn {_field, value, validator, _msg} -> not validator.(value) end) do
      nil -> :ok
      {field, _value, _validator, message} -> {:error, "#{field}: #{message}"}
    end
  end

  defp is_positive_integer(value) when is_integer(value) and value > 0, do: true
  defp is_positive_integer(_), do: false

  defp create_configuration_backup(current_version) do
    case :ets.lookup(@config_table, :active) do
      [{:active, config}] ->
        backup_version = "backup_#{current_version}_#{System.unique_integer([:positive])}"
        :ets.insert(@version_table, {backup_version, config})
        backup_version

      [] ->
        nil
    end
  end

  defp apply_immediate_update(config, version) do
    # Atomic ETS update for immediate configuration switch
    :ets.insert(@config_table, {:active, config})
    :ets.insert(@version_table, {version, config})

    :ok
  end

  defp apply_gradual_rollout(config, version, steps) do
    Logger.info("Starting gradual rollout for version #{version} with steps: #{inspect(steps)}")

    # For configuration updates, gradual rollout means staged feature enabling
    # This is a simplified implementation - in practice would involve feature flags

    execute_rollout_steps(config, version, steps, 0)
  end

  defp execute_rollout_steps(config, version, [], _step_index) do
    # Final update with complete configuration
    :ets.insert(@config_table, {:active, config})
    :ets.insert(@version_table, {version, config})

    Logger.info("Gradual rollout complete for version #{version}")
    :ok
  end

  defp execute_rollout_steps(config, version, [step_percent | remaining_steps], step_index) do
    # Create partial configuration for this step
    partial_config = apply_rollout_step(config, step_percent)

    # Update ETS with partial configuration
    :ets.insert(@config_table, {:active, partial_config})

    Logger.info("Gradual rollout step: #{step_percent}% configuration active")

    # Schedule next step after 2 seconds without blocking
    Process.send_after(self(), {:continue_rollout, {config, version, remaining_steps, step_index + 1}}, 2_000)

    # Return immediately - the continuation will be handled by handle_info
    :ok
  end

  defp apply_rollout_step(full_config, step_percent) do
    # Gradually enable configuration features based on rollout percentage
    # This is a simplified approach - production would use feature flags

    base_config = create_default_config()

    case step_percent do
      25 ->
        # Enable performance optimizations first
        Map.merge(base_config, %{
          performance_targets: full_config.performance_targets
        })

      50 ->
        # Add monitoring improvements
        Map.merge(base_config, %{
          performance_targets: full_config.performance_targets,
          monitoring_refresh_rate: full_config.monitoring_refresh_rate
        })

      75 ->
        # Add policy defaults
        Map.merge(base_config, %{
          performance_targets: full_config.performance_targets,
          monitoring_refresh_rate: full_config.monitoring_refresh_rate,
          policy_defaults: full_config.policy_defaults
        })

      100 ->
        # Full configuration
        full_config

      _ ->
        base_config
    end
  end

  defp add_to_history(history, new_entry, max_size) do
    updated_history = [new_entry | history]

    if length(updated_history) > max_size do
      Enum.take(updated_history, max_size)
    else
      updated_history
    end
  end

  defp find_rollback_target(_policy, history) do
    # Find a previous configuration version to rollback to
    # This is a simplified implementation

    case history do
      [_current | [previous | _rest]] ->
        {version, _config, _timestamp} = previous
        {:ok, version}

      _insufficient_history ->
        {:error, "No suitable rollback target found"}
    end
  end

  defp format_timestamp(timestamp) do
    datetime = DateTime.from_unix!(div(timestamp, 1000))
    DateTime.to_string(datetime)
  end
end
