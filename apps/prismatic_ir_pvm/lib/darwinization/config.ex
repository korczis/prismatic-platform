defmodule Darwinization.Config do
  @moduledoc """
  Configuration management for the Darwinization system.

  Provides centralized configuration with validation, documentation,
  and safe defaults for all Darwinization components.

  ## Configuration Structure

  All configuration is organized under the `:darwinization` application key:

  ```elixir
  config :darwinization,
    # Core engine settings
    darwin_engine: [
      experimental_traffic_pct: 0.1,    # 10% traffic to experimental lineages
      min_samples_for_promotion: 50,    # Minimum samples before promotion eligibility
      selection_strategy: :fitness_weighted,
      min_samples_for_reliable_selection: 10
    ],

    # Storage configuration
    storage: [
      mode: :hybrid,                    # :ets | :ecto | :hybrid
      persistence_interval_ms: 60_000,  # ETS -> Ecto sync interval
      cache_size: 10_000                # Max ETS entries before eviction
    ],

    # Safety and fallback settings
    safety: [
      enable_fallback_lineages: true,
      fallback_lineage_config: %{
        name: "default-fallback",
        task_type: "general",
        ir_case_ref: "fallback_ir_case",
        pvm_strategy: :conservative
      },
      max_selection_time_ms: 5_000,    # Timeout for lineage selection
      max_derivation_time_ms: 10_000   # Timeout for lineage derivation
    ],

    # Telemetry and observability
    telemetry: [
      enable_telemetry: true,
      attach_default_handlers: true,
      log_level: :info                  # :debug | :info | :warn | :error
    ],

    # Evolution controls
    evolution: [
      max_experimental_lineages_per_task: 5,
      auto_promotion_enabled: true,
      experimental_traffic_cap: 0.15,   # Never exceed 15% experimental traffic
      lineage_retention_days: 90        # Keep deprecated lineages for 90 days
    ]
  ```

  ## Environment-Specific Overrides

  ### Development
  ```elixir
  config :darwinization,
    darwin_engine: [experimental_traffic_pct: 0.2],  # More experimental traffic
    storage: [mode: :ets],                           # Fast in-memory only
    telemetry: [log_level: :debug]                   # Verbose logging
  ```

  ### Testing
  ```elixir
  config :darwinization,
    storage: [mode: :ets],              # Isolated test data
    safety: [enable_fallback_lineages: false],  # Test actual error paths
    evolution: [auto_promotion_enabled: false]  # Manual promotion only
  ```

  ### Production
  ```elixir
  config :darwinization,
    storage: [
      mode: :hybrid,
      persistence_interval_ms: 30_000  # More frequent persistence
    ],
    safety: [
      max_selection_time_ms: 2_000,   # Stricter timeouts
      max_derivation_time_ms: 5_000
    ],
    telemetry: [log_level: :warn]     # Reduced noise
  ```

  ## Safety Defaults

  The system ships with conservative defaults prioritizing reliability:

  - **Experimental Traffic**: 10% maximum (configurable down to 5%, up to 15%)
  - **Promotion Criteria**: 50 samples minimum, 70% fitness score
  - **Fallback Behavior**: Always enabled with conservative IR cases
  - **Timeouts**: 5 second selection, 10 second derivation
  - **Auto-promotion**: Enabled for qualifying experimental lineages

  ## Configuration Knobs

  ### Traffic Distribution

  **`experimental_traffic_pct`** (float, 0.05-0.15, default: 0.1)
  - Percentage of requests routed to experimental lineages
  - Lower values = more conservative, higher reliability
  - Higher values = faster learning, more risk

  **`experimental_traffic_cap`** (float, 0.1-0.2, default: 0.15)
  - Hard upper limit on experimental traffic
  - Safety mechanism preventing runaway experiments

  ### Promotion Criteria

  **`min_samples_for_promotion`** (integer, 25-100, default: 50)
  - Minimum execution samples before experimental -> active promotion
  - Lower values = faster promotion, less confidence
  - Higher values = slower promotion, higher confidence

  **`auto_promotion_enabled`** (boolean, default: true)
  - Whether to automatically promote qualifying experimental lineages
  - Disable for manual oversight of all promotions

  ### Performance Tuning

  **`min_samples_for_reliable_selection`** (integer, 5-50, default: 10)
  - Minimum samples before fitness scores considered reliable
  - Lineages below this threshold get random selection boost

  **`max_experimental_lineages_per_task`** (integer, 3-10, default: 5)
  - Maximum concurrent experimental lineages per task type
  - Prevents experimental explosion

  ### Storage Optimization

  **`storage.mode`** (:ets | :ecto | :hybrid, default: :hybrid)
  - `:ets` = In-memory only (fast, not persistent)
  - `:ecto` = Database only (persistent, slower)
  - `:hybrid` = ETS cache + database (best of both)

  **`storage.persistence_interval_ms`** (integer, 10_000-300_000, default: 60_000)
  - How often ETS data syncs to database in hybrid mode
  - Lower = more durability, higher = better performance

  ### Safety Configuration

  **`safety.enable_fallback_lineages`** (boolean, default: true)
  - Whether to create fallback lineages when none available
  - Disable only for testing error conditions

  **`safety.max_selection_time_ms`** (integer, 1_000-10_000, default: 5_000)
  - Timeout for lineage selection operations
  - Selection fails if exceeded, triggers fallback

  **`safety.max_derivation_time_ms`** (integer, 5_000-30_000, default: 10_000)
  - Timeout for lineage derivation operations
  - Includes IR validation time

  ## Runtime Configuration

  Most settings can be changed at runtime through the Config module:

  ```elixir
  # Get current configuration
  Darwinization.Config.get()

  # Update specific setting
  Darwinization.Config.put(:experimental_traffic_pct, 0.05)

  # Update nested setting
  Darwinization.Config.put([:safety, :enable_fallback_lineages], false)

  # Validate configuration
  {:ok, config} = Darwinization.Config.validate()
  ```

  ## Recommended Settings by Use Case

  ### High-Reliability Production
  ```elixir
  experimental_traffic_pct: 0.05      # Conservative 5%
  min_samples_for_promotion: 100      # High confidence threshold
  max_selection_time_ms: 2_000        # Strict timeout
  auto_promotion_enabled: false       # Manual oversight
  ```

  ### Development/Experimentation
  ```elixir
  experimental_traffic_pct: 0.2       # Aggressive 20%
  min_samples_for_promotion: 25       # Fast iteration
  auto_promotion_enabled: true        # Automated workflow
  storage: [mode: :ets]               # Fast testing
  ```

  ### Learning Phase (New System)
  ```elixir
  experimental_traffic_pct: 0.15      # Balanced learning
  min_samples_for_promotion: 30       # Moderate confidence
  max_experimental_lineages_per_task: 8  # More exploration
  ```
  """

  @default_config %{
    darwin_engine: %{
      experimental_traffic_pct: 0.1,
      min_samples_for_promotion: 50,
      selection_strategy: :fitness_weighted,
      min_samples_for_reliable_selection: 10
    },
    storage: %{
      mode: :hybrid,
      persistence_interval_ms: 60_000,
      cache_size: 10_000
    },
    safety: %{
      enable_fallback_lineages: true,
      fallback_lineage_config: %{
        name: "default-fallback",
        task_type: "general",
        ir_case_ref: "fallback_ir_case",
        pvm_strategy: :conservative
      },
      max_selection_time_ms: 5_000,
      max_derivation_time_ms: 10_000
    },
    telemetry: %{
      enable_telemetry: true,
      attach_default_handlers: true,
      log_level: :info
    },
    evolution: %{
      max_experimental_lineages_per_task: 5,
      auto_promotion_enabled: true,
      experimental_traffic_cap: 0.15,
      lineage_retention_days: 90
    }
  }

  @doc """
  Returns the current Darwinization configuration.

  Merges application environment with defaults.
  """
  @spec get() :: map()
  def get do
    app_config = Application.get_env(:darwinization, :config, %{})
    deep_merge(@default_config, app_config)
  end

  @doc """
  Updates configuration at runtime.

  ## Examples

      # Update top-level setting
      Darwinization.Config.put(:experimental_traffic_pct, 0.05)

      # Update nested setting
      Darwinization.Config.put([:safety, :max_selection_time_ms], 3_000)
  """
  @spec put(atom() | [atom()], term()) :: :ok
  @doc """
  Executes put.

    iex> Darwinization.Config.put(arg_1, arg_1)
    result

    iex> Darwinization.Config.put(arg_2, arg_2)
    result

    iex> Darwinization.Config.put(arg_3, arg_3)
    result
  """
  def put(key, value) when is_atom(key) do
    current = get()
    updated = Map.put(current, key, value)
    Application.put_env(:darwinization, :config, updated)
    :ok
  end

  def put(keys, value) when is_list(keys) do
    current = get()
    updated = put_in(current, keys, value)
    Application.put_env(:darwinization, :config, updated)
    :ok
  end

  @doc """
  Validates the current configuration.

  Returns `{:ok, config}` if valid, `{:error, reasons}` if invalid.
  """
  @spec validate() :: {:ok, map()} | {:error, [String.t()]}
  def validate do
    config = get()
    validate_config(config)
  end

  @doc """
  Validates a configuration map.

  ## Examples

      {:ok, config} = Darwinization.Config.validate_config(%{
        darwin_engine: %{experimental_traffic_pct: 0.1}
      })

      {:error, ["experimental_traffic_pct must be between 0.05 and 0.15"]} =
        Darwinization.Config.validate_config(%{
          darwin_engine: %{experimental_traffic_pct: 0.5}
        })
  """
  @spec validate_config(map()) :: {:ok, map()} | {:error, [String.t()]}
  @doc """
  Validates config given config.

    iex> Darwinization.Config.validate_config(%{})
    {:ok, validated}

    iex> Darwinization.Config.validate_config(%{})
    {:ok, validated}

    iex> Darwinization.Config.validate_config(%{})
    {:ok, validated}
  """
  def validate_config(config) do
    errors = []

    errors = validate_darwin_engine_config(Map.get(config, :darwin_engine, %{}), errors)
    errors = validate_storage_config(Map.get(config, :storage, %{}), errors)
    errors = validate_safety_config(Map.get(config, :safety, %{}), errors)
    errors = validate_evolution_config(Map.get(config, :evolution, %{}), errors)

    case errors do
      [] -> {:ok, config}
      _ -> {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Returns the default configuration.
  """
  @spec defaults() :: map()
  def defaults, do: @default_config

  @doc """
  Resets configuration to defaults.
  """
  @spec reset() :: :ok
  def reset do
    Application.put_env(:darwinization, :config, %{})
    :ok
  end

  # Private validation functions

  defp validate_darwin_engine_config(config, errors) do
    errors = validate_range(Map.get(config, :experimental_traffic_pct), 0.05, 0.15, "experimental_traffic_pct", errors)
    errors = validate_positive_integer(Map.get(config, :min_samples_for_promotion), "min_samples_for_promotion", errors)
    errors = validate_positive_integer(Map.get(config, :min_samples_for_reliable_selection), "min_samples_for_reliable_selection", errors)

    if Map.get(config, :selection_strategy) && Map.get(config, :selection_strategy) not in [:fitness_weighted, :random, :round_robin] do
      ["selection_strategy must be one of: :fitness_weighted, :random, :round_robin" | errors]
    else
      errors
    end
  end

  defp validate_storage_config(config, errors) do
    errors = validate_enum(Map.get(config, :mode), [:ets, :ecto, :hybrid], "storage.mode", errors)
    errors = validate_positive_integer(Map.get(config, :persistence_interval_ms), "storage.persistence_interval_ms", errors)
    validate_positive_integer(Map.get(config, :cache_size), "storage.cache_size", errors)
  end

  defp validate_safety_config(config, errors) do
    errors = validate_positive_integer(Map.get(config, :max_selection_time_ms), "safety.max_selection_time_ms", errors)
    validate_positive_integer(Map.get(config, :max_derivation_time_ms), "safety.max_derivation_time_ms", errors)
  end

  defp validate_evolution_config(config, errors) do
    errors = validate_positive_integer(Map.get(config, :max_experimental_lineages_per_task), "evolution.max_experimental_lineages_per_task", errors)
    errors = validate_range(Map.get(config, :experimental_traffic_cap), 0.1, 0.2, "evolution.experimental_traffic_cap", errors)
    validate_positive_integer(Map.get(config, :lineage_retention_days), "evolution.lineage_retention_days", errors)
  end

  defp validate_range(value, min, max, field, errors) when is_number(value) do
    if value >= min and value <= max do
      errors
    else
      ["#{field} must be between #{min} and #{max}, got #{value}" | errors]
    end
  end
  defp validate_range(nil, _min, _max, _field, errors), do: errors
  defp validate_range(value, min, max, field, errors) do
    ["#{field} must be a number between #{min} and #{max}, got #{inspect(value)}" | errors]
  end

  defp validate_positive_integer(value, _field, errors) when is_integer(value) and value > 0 do
    errors
  end
  defp validate_positive_integer(nil, _field, errors), do: errors
  defp validate_positive_integer(value, field, errors) do
    ["#{field} must be a positive integer, got #{inspect(value)}" | errors]
  end

  defp validate_enum(nil, _allowed, _field, errors), do: errors
  defp validate_enum(value, allowed, field, errors) do
    if value in allowed do
      errors
    else
      ["#{field} must be one of #{inspect(allowed)}, got #{inspect(value)}" | errors]
    end
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, &deep_resolve/3)
  end
  defp deep_merge(_left, right), do: right

  defp deep_resolve(_key, left, right) when is_map(left) and is_map(right) do
    deep_merge(left, right)
  end
  defp deep_resolve(_key, _left, right), do: right
end
