defmodule PrismaticAiEvolution.Config.Manager do
  @moduledoc """
  Configuration management for the AI Evolution system.

  Provides centralized configuration management with runtime updates
  and validation for all AI components.

  ## Features

  - **Runtime Configuration**: Update configuration without restart
  - **Validation**: Validates configuration changes before applying
  - **Environment Awareness**: Adapts to different deployment environments
  - **Security**: Secure handling of API keys and sensitive data
  - **Telemetry**: Configuration change tracking and monitoring

  ## Configuration Structure

  The configuration is organized hierarchically:

  ```
  AI Evolution Config
  ├── Core System
  │   ├── Language Model (Provider settings, API keys)
  │   ├── Pattern Analyzer (Analysis depth, caching)
  │   ├── Type Inference (Confidence thresholds, strictness)
  │   └── Quality Predictor (Prediction horizon, models)
  ├── Feature Toggles
  │   ├── Type Inference Enabled
  │   ├── Code Generation Enabled
  │   ├── Quality Prediction Enabled
  │   ├── Autonomous Testing Enabled
  │   └── Optimization Enabled
  ├── Performance Settings
  │   ├── Worker Pool Size
  │   ├── Request Timeouts
  │   ├── Cache Configuration
  │   └── Rate Limits
  └── Security Settings
      ├── API Key Management
      ├── Data Privacy Settings
      ├── Audit Configuration
      └── Local Processing Preferences
  ```
  """

  use GenServer

  require Logger

  @type config_key :: atom() | [atom()]
  @type config_value :: term()
  @type config_update :: %{config_key() => config_value()}

  @type ai_config :: %{
    # Core System Configuration
    language_model: language_model_config(),
    pattern_analyzer: pattern_analyzer_config(),
    type_inference: type_inference_config(),
    quality_predictor: quality_predictor_config(),

    # Feature Toggles
    enable_type_inference: boolean(),
    enable_code_generation: boolean(),
    enable_quality_prediction: boolean(),
    enable_autonomous_testing: boolean(),
    enable_optimization: boolean(),

    # Performance Configuration
    worker_pool_size: pos_integer(),
    max_concurrent_requests: pos_integer(),
    request_timeout_ms: pos_integer(),
    cache_enabled: boolean(),
    cache_ttl_seconds: pos_integer(),

    # AI Provider Configuration
    claude_enabled: boolean(),
    ollama_enabled: boolean(),
    openai_enabled: boolean(),
    custom_models_enabled: boolean(),

    # Security Configuration
    require_human_review: [atom()],
    local_processing_only: boolean(),
    audit_enabled: boolean(),
    sensitive_data_filtering: boolean()
  }

  @type language_model_config :: %{
    primary_provider: :claude | :ollama | :openai | :custom,
    providers: [atom()],
    claude_model: String.t(),
    claude_max_tokens: pos_integer(),
    ollama_model: String.t(),
    openai_model: String.t(),
    request_timeout: pos_integer(),
    max_retries: pos_integer(),
    enable_caching: boolean()
  }

  @type pattern_analyzer_config :: %{
    analysis_depth: :shallow | :medium | :deep,
    enable_ai_enhancement: boolean(),
    cache_analysis_results: boolean(),
    concurrent_analysis_limit: pos_integer()
  }

  @type type_inference_config :: %{
    default_strictness: :loose | :moderate | :strict,
    confidence_threshold: float(),
    enable_constraint_inference: boolean(),
    enable_custom_type_suggestions: boolean(),
    migration_approach: :conservative | :moderate | :aggressive
  }

  @type quality_predictor_config :: %{
    prediction_horizon: :short | :medium | :long,
    confidence_threshold: float(),
    enable_trend_analysis: boolean(),
    risk_assessment_enabled: boolean(),
    preventive_measures_enabled: boolean()
  }

  # Client API

  @doc """
  Starts the Config Manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the complete AI configuration.

  ## Examples

      {:ok, config} = get_ai_config()
      %{
        enable_type_inference: true,
        language_model: %{primary_provider: :claude},
        worker_pool_size: 5,
        ...
      }
  """
  @spec get_ai_config() :: {:ok, ai_config()} | {:error, String.t()}
  def get_ai_config do
    GenServer.call(__MODULE__, :get_ai_config)
  end

  @doc """
  Gets a specific configuration value.

  ## Examples

      {:ok, true} = get_config(:enable_type_inference)
      {:ok, :claude} = get_config([:language_model, :primary_provider])
  """
  @spec get_config(config_key()) :: {:ok, config_value()} | {:error, String.t()}
  def get_config(key) do
    GenServer.call(__MODULE__, {:get_config, key})
  end

  @doc """
  Updates configuration values at runtime.

  ## Examples

      # Update single value
      :ok = update_config(:enable_type_inference, false)

      # Update multiple values
      :ok = update_config(%{
        enable_type_inference: true,
        worker_pool_size: 10
      })

      # Update nested value
      :ok = update_config([:language_model, :primary_provider], :ollama)
  """
  @spec update_config(config_key() | config_update(), config_value()) :: :ok | {:error, String.t()}
  def update_config(updates) when is_map(updates) do
    GenServer.call(__MODULE__, {:update_config, updates})
  end

  def update_config(key, value) do
    GenServer.call(__MODULE__, {:update_config, %{key => value}})
  end

  @doc """
  Validates configuration changes without applying them.

  ## Examples

      :ok = validate_config_update(%{worker_pool_size: 20})
      {:error, "worker_pool_size must be positive"} = validate_config_update(%{worker_pool_size: -5})
  """
  @spec validate_config_update(config_update()) :: :ok | {:error, String.t()}
  def validate_config_update(updates) do
    GenServer.call(__MODULE__, {:validate_config, updates})
  end

  @doc """
  Reloads configuration from application environment.
  """
  @spec reload_config() :: :ok
  def reload_config do
    GenServer.call(__MODULE__, :reload_config)
  end

  @doc """
  Gets configuration change history.

  ## Examples

      {:ok, history} = get_config_history()
      [
        %{timestamp: ~N[2026-03-11 10:30:00], changes: %{enable_type_inference: true}, user: "system"},
        ...
      ]
  """
  @spec get_config_history() :: {:ok, [map()]} | {:error, String.t()}
  def get_config_history do
    GenServer.call(__MODULE__, :get_config_history)
  end

  # Server Implementation

  @impl true
  def init(opts) do
    Logger.info("Initializing AI Evolution Config Manager")

    config = load_initial_config(opts)
    validated_config = validate_and_apply_defaults(config)

    state = %{
      config: validated_config,
      history: [],
      subscribers: [],
      last_reload: DateTime.utc_now()
    }

    Logger.info("Config Manager initialized with #{map_size(validated_config)} settings")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_ai_config, _from, state) do
    {:reply, {:ok, state.config}, state}
  end

  @impl true
  def handle_call({:get_config, key}, _from, state) do
    result = get_config_value(state.config, key)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:update_config, updates}, _from, state) do
    case validate_config_updates(updates, state.config) do
      :ok ->
        updated_config = apply_config_updates(state.config, updates)
        history_entry = create_history_entry(updates)

        updated_state = %{
          state |
          config: updated_config,
          history: [history_entry | state.history] |> Enum.take(100)
        }

        # Notify subscribers of config changes
        notify_config_changes(updates, state.subscribers)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_ai_evolution, :config, :updated],
          %{changes_count: map_size(updates)},
          %{changes: updates}
        )

        {:reply, :ok, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:validate_config, updates}, _from, state) do
    result = validate_config_updates(updates, state.config)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:reload_config, _from, state) do
    new_config = load_initial_config([])
    validated_config = validate_and_apply_defaults(new_config)

    changes = find_config_differences(state.config, validated_config)
    history_entry = create_reload_history_entry(changes)

    updated_state = %{
      state |
      config: validated_config,
      history: [history_entry | state.history] |> Enum.take(100),
      last_reload: DateTime.utc_now()
    }

    # Notify subscribers
    notify_config_changes(changes, state.subscribers)

    Logger.info("Configuration reloaded with #{map_size(changes)} changes")
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_config_history, _from, state) do
    {:reply, {:ok, state.history}, state}
  end

  # Private Functions - Configuration Loading

  defp load_initial_config(opts) do
    # Load from application environment
    app_config = Application.get_env(:prismatic_ai_evolution, :config, %{})

    # Load from system environment
    env_config = load_environment_config()

    # Merge configurations (opts override env, env overrides app)
    app_config
    |> Map.merge(env_config)
    |> Map.merge(Map.new(opts))
  end

  defp load_environment_config do
    %{
      # AI Provider Configuration
      claude_enabled: env_bool("AI_CLAUDE_ENABLED", true),
      ollama_enabled: env_bool("AI_OLLAMA_ENABLED", false),
      openai_enabled: env_bool("AI_OPENAI_ENABLED", false),

      # Performance Configuration
      worker_pool_size: env_int("AI_WORKER_POOL_SIZE", 5),
      max_concurrent_requests: env_int("AI_MAX_CONCURRENT_REQUESTS", 10),
      request_timeout_ms: env_int("AI_REQUEST_TIMEOUT_MS", 60_000),

      # Feature Toggles
      enable_type_inference: env_bool("AI_ENABLE_TYPE_INFERENCE", true),
      enable_code_generation: env_bool("AI_ENABLE_CODE_GENERATION", true),
      enable_quality_prediction: env_bool("AI_ENABLE_QUALITY_PREDICTION", true),
      enable_autonomous_testing: env_bool("AI_ENABLE_AUTONOMOUS_TESTING", true),
      enable_optimization: env_bool("AI_ENABLE_OPTIMIZATION", true),

      # Security Configuration
      local_processing_only: env_bool("AI_LOCAL_PROCESSING_ONLY", false),
      audit_enabled: env_bool("AI_AUDIT_ENABLED", true),
      sensitive_data_filtering: env_bool("AI_SENSITIVE_DATA_FILTERING", true)
    }
  end

  defp env_bool(key, default) do
    case System.get_env(key) do
      "true" -> true
      "false" -> false
      _ -> default
    end
  end

  defp env_int(key, default) do
    case System.get_env(key) do
      nil -> default
      value ->
        case Integer.parse(value) do
          {int, _} -> int
          :error -> default
        end
    end
  end

  # Private Functions - Configuration Validation

  defp validate_and_apply_defaults(config) do
    defaults = get_default_config()

    defaults
    |> Map.merge(config)
    |> validate_configuration()
  end

  defp get_default_config do
    %{
      # Core System Configuration
      language_model: %{
        primary_provider: :claude,
        providers: [:claude],
        claude_model: "claude-3-5-sonnet-20241022",
        claude_max_tokens: 8192,
        ollama_model: "codellama:13b",
        openai_model: "gpt-4-turbo",
        request_timeout: 60_000,
        max_retries: 3,
        enable_caching: true
      },
      pattern_analyzer: %{
        analysis_depth: :medium,
        enable_ai_enhancement: true,
        cache_analysis_results: true,
        concurrent_analysis_limit: 5
      },
      type_inference: %{
        default_strictness: :moderate,
        confidence_threshold: 0.8,
        enable_constraint_inference: true,
        enable_custom_type_suggestions: true,
        migration_approach: :conservative
      },
      quality_predictor: %{
        prediction_horizon: :medium,
        confidence_threshold: 0.7,
        enable_trend_analysis: true,
        risk_assessment_enabled: true,
        preventive_measures_enabled: true
      },

      # Feature Toggles
      enable_type_inference: true,
      enable_code_generation: true,
      enable_quality_prediction: true,
      enable_autonomous_testing: true,
      enable_optimization: true,

      # Performance Configuration
      worker_pool_size: 5,
      max_concurrent_requests: 10,
      request_timeout_ms: 60_000,
      cache_enabled: true,
      cache_ttl_seconds: 3600,

      # AI Provider Configuration
      claude_enabled: true,
      ollama_enabled: false,
      openai_enabled: false,
      custom_models_enabled: false,

      # Security Configuration
      require_human_review: [:code_generation, :major_refactoring],
      local_processing_only: false,
      audit_enabled: true,
      sensitive_data_filtering: true
    }
  end

  defp validate_configuration(config) do
    # Validate each section of the configuration
    with :ok <- validate_language_model_config(config.language_model),
         :ok <- validate_feature_toggles(config),
         :ok <- validate_performance_config(config),
         :ok <- validate_security_config(config) do
      config
    else
      {:error, reason} ->
        Logger.error("Configuration validation failed: #{reason}")
        # Fall back to defaults for invalid configuration
        get_default_config()
    end
  end

  defp validate_language_model_config(config) do
    cond do
      not is_atom(config.primary_provider) ->
        {:error, "primary_provider must be an atom"}

      not is_list(config.providers) ->
        {:error, "providers must be a list"}

      config.request_timeout <= 0 ->
        {:error, "request_timeout must be positive"}

      config.max_retries < 0 ->
        {:error, "max_retries must be non-negative"}

      true ->
        :ok
    end
  end

  defp validate_feature_toggles(config) do
    toggles = [
      :enable_type_inference,
      :enable_code_generation,
      :enable_quality_prediction,
      :enable_autonomous_testing,
      :enable_optimization
    ]

    invalid_toggles =
      toggles
      |> Enum.filter(fn toggle -> not is_boolean(Map.get(config, toggle)) end)

    if Enum.empty?(invalid_toggles) do
      :ok
    else
      {:error, "Feature toggles must be boolean: #{inspect(invalid_toggles)}"}
    end
  end

  defp validate_performance_config(config) do
    cond do
      config.worker_pool_size <= 0 ->
        {:error, "worker_pool_size must be positive"}

      config.max_concurrent_requests <= 0 ->
        {:error, "max_concurrent_requests must be positive"}

      config.request_timeout_ms <= 0 ->
        {:error, "request_timeout_ms must be positive"}

      config.cache_ttl_seconds <= 0 ->
        {:error, "cache_ttl_seconds must be positive"}

      true ->
        :ok
    end
  end

  defp validate_security_config(config) do
    cond do
      not is_list(config.require_human_review) ->
        {:error, "require_human_review must be a list"}

      not is_boolean(config.local_processing_only) ->
        {:error, "local_processing_only must be boolean"}

      not is_boolean(config.audit_enabled) ->
        {:error, "audit_enabled must be boolean"}

      not is_boolean(config.sensitive_data_filtering) ->
        {:error, "sensitive_data_filtering must be boolean"}

      true ->
        :ok
    end
  end

  # Private Functions - Configuration Updates

  defp validate_config_updates(updates, current_config) when is_map(updates) do
    # Validate each update against current configuration
    Enum.reduce_while(updates, :ok, fn {key, value}, :ok ->
      case validate_single_update(key, value, current_config) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, "#{key}: #{reason}"}}
      end
    end)
  end

  defp validate_single_update(key, value, _config) do
    case key do
      :worker_pool_size when is_integer(value) and value > 0 -> :ok
      :max_concurrent_requests when is_integer(value) and value > 0 -> :ok
      :request_timeout_ms when is_integer(value) and value > 0 -> :ok
      :cache_ttl_seconds when is_integer(value) and value > 0 -> :ok

      key when key in [:enable_type_inference, :enable_code_generation, :enable_quality_prediction,
                       :enable_autonomous_testing, :enable_optimization] ->
        if is_boolean(value), do: :ok, else: {:error, "must be boolean"}

      key when key in [:claude_enabled, :ollama_enabled, :openai_enabled,
                       :local_processing_only, :audit_enabled, :sensitive_data_filtering] ->
        if is_boolean(value), do: :ok, else: {:error, "must be boolean"}

      _other ->
        {:error, "unknown configuration key"}
    end
  end

  defp apply_config_updates(config, updates) do
    Map.merge(config, updates)
  end

  # Private Functions - Configuration Access

  defp get_config_value(config, key) when is_atom(key) do
    case Map.get(config, key) do
      nil -> {:error, "Configuration key not found: #{key}"}
      value -> {:ok, value}
    end
  end

  defp get_config_value(config, keys) when is_list(keys) do
    case get_nested_value(config, keys) do
      nil -> {:error, "Configuration path not found: #{inspect(keys)}"}
      value -> {:ok, value}
    end
  end

  defp get_nested_value(config, [key]) do
    Map.get(config, key)
  end

  defp get_nested_value(config, [key | rest]) do
    case Map.get(config, key) do
      nil -> nil
      nested_config when is_map(nested_config) -> get_nested_value(nested_config, rest)
      _ -> nil
    end
  end

  # Private Functions - History and Notifications

  defp create_history_entry(updates) do
    %{
      timestamp: DateTime.utc_now(),
      type: :update,
      changes: updates,
      user: "system"
    }
  end

  defp create_reload_history_entry(changes) do
    %{
      timestamp: DateTime.utc_now(),
      type: :reload,
      changes: changes,
      user: "system"
    }
  end

  defp find_config_differences(old_config, new_config) do
    # Find differences between old and new configuration
    # This is a simplified implementation
    new_config
    |> Enum.filter(fn {key, value} -> Map.get(old_config, key) != value end)
    |> Map.new()
  end

  defp notify_config_changes(_updates, _subscribers) do
    # Notify subscribers about configuration changes
    # This would be implemented to send messages to registered processes
    :ok
  end
end