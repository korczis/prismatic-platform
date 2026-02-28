defmodule PrismaticAiRouter.Application do
  @moduledoc """
  OTP Application for PrismaticAiRouter.

  Sets up a comprehensive supervision tree for intelligent AI routing with:
  - Core routing coordination (AIRouter)
  - Performance tracking and analytics
  - Adaptive machine learning selection
  - Provider health monitoring
  - Circuit breaker pattern for fault tolerance

  ## Supervision Strategy

  Uses `:one_for_one` supervision strategy where each child process is
  independent and failures don't cascade to other components.

  ## Supervision Tree

  ```
  PrismaticAiRouter.Application (Supervisor)
  ├── PerformanceTracker (GenServer) - Metrics collection and analysis
  ├── AdaptiveSelector (GenServer) - ML-based model selection
  ├── ProviderManager (GenServer) - Health monitoring and configuration
  ├── Analytics (GenServer) - Advanced analytics and reporting
  ├── AIRouter (GenServer) - Central routing coordination
  └── Task.Supervisor - For async tasks and background processing
  ```

  ## Process Dependencies

  While the supervision strategy is `:one_for_one`, there are logical dependencies:
  - AIRouter depends on PerformanceTracker, AdaptiveSelector, ProviderManager
  - These dependencies are managed through process monitoring and automatic restart
  - Failed subsystems are automatically restarted by the AIRouter

  ## Configuration

  Application configuration is loaded from:
  - Application environment (:prismatic_ai_router)
  - System environment variables
  - Runtime configuration updates

  Example configuration:
  ```elixir
  config :prismatic_ai_router,
    providers: [
      ollama: [base_url: "http://localhost:11434"],
      anthropic: [api_key: {:system, "ANTHROPIC_API_KEY"}]
    ],
    default_strategy: :cost_optimized,
    adaptive_learning: true
  ```
  """

  use Application
  require Logger

  alias PrismaticAiRouter.{
    AIRouter,
    PerformanceTracker,
    AdaptiveSelector,
    ProviderManager,
    Analytics
  }

  @impl true
  def start(_type, _args) do
    # Log application startup
    Logger.info(
      "[PrismaticAiRouter.Application] Starting AI router with intelligent model selection"
    )

    # Load configuration
    config = load_configuration()

    # Define child specifications
    children = [
      # Core subsystem GenServers (started in dependency order)
      {PerformanceTracker, [name: PerformanceTracker]},
      {AdaptiveSelector, adaptive_selector_opts(config)},
      {ProviderManager, provider_manager_opts(config)},
      {Analytics, analytics_opts(config)},

      # Task supervisor for background processing
      {Task.Supervisor, name: PrismaticAiRouter.TaskSupervisor},

      # Main AI router (depends on subsystems above)
      {AIRouter, ai_router_opts(config)}
    ]

    # Supervision options
    opts = [
      strategy: :one_for_one,
      name: PrismaticAiRouter.Supervisor,
      max_restarts: 10,
      max_seconds: 60
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        # Emit startup telemetry
        :telemetry.execute(
          [:prismatic_ai_router, :application, :started],
          %{timestamp: System.system_time()},
          %{
            providers_configured: count_configured_providers(config),
            adaptive_learning_enabled: Map.get(config, :adaptive_learning, true),
            performance_tracking_enabled: Map.get(config, :performance_tracking, true)
          }
        )

        Logger.info(
          "[PrismaticAiRouter.Application] Successfully started with PID #{inspect(pid)}"
        )

        {:ok, pid}

      {:error, reason} ->
        Logger.error("[PrismaticAiRouter.Application] Failed to start: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[PrismaticAiRouter.Application] Stopping AI router")

    # Emit shutdown telemetry
    :telemetry.execute(
      [:prismatic_ai_router, :application, :stopped],
      %{timestamp: System.system_time()},
      %{}
    )

    :ok
  end

  # Private Configuration Functions

  defp load_configuration do
    # Load from application environment
    app_config = Application.get_all_env(:prismatic_ai_router)

    # Merge with defaults
    default_config = %{
      providers: [],
      default_strategy: :cost_optimized,
      adaptive_learning: true,
      performance_tracking: true,
      cost_monitoring: true,
      health_check_interval_ms: 30_000,
      metrics_aggregation_interval_ms: 60_000,
      learning_update_interval_ms: 300_000,
      analytics_report_interval_ms: 3_600_000
    }

    # Load provider configurations
    providers = load_provider_configurations(Keyword.get(app_config, :providers, []))

    # Build final configuration
    final_config =
      Enum.into(app_config, default_config)
      |> Map.put(:providers, providers)

    Logger.debug(
      "[PrismaticAiRouter.Application] Loaded configuration: #{inspect(Map.keys(final_config))}"
    )

    final_config
  end

  defp load_provider_configurations(provider_configs) do
    Enum.map(provider_configs, fn {provider, config} ->
      # Resolve environment variables in configuration
      resolved_config = resolve_env_vars(config)
      {provider, resolved_config}
    end)
  end

  defp resolve_env_vars(config) when is_list(config) do
    Enum.map(config, fn
      {:api_key, {:system, env_var}} ->
        {:api_key, System.get_env(env_var)}

      {:api_key, {:system, env_var, default}} ->
        {:api_key, System.get_env(env_var, default)}

      other ->
        other
    end)
  end

  defp resolve_env_vars(config), do: config

  defp ai_router_opts(config) do
    [
      name: AIRouter,
      default_strategy: Map.get(config, :default_strategy, :cost_optimized),
      strategies:
        Map.get(config, :strategies, [:cost_optimized, :performance, :balanced, :quality_first]),
      adaptive_learning: Map.get(config, :adaptive_learning, true),
      performance_tracking: Map.get(config, :performance_tracking, true),
      providers: Map.get(config, :providers, [])
    ]
  end

  defp adaptive_selector_opts(config) do
    [
      name: AdaptiveSelector,
      learning_algorithms:
        Map.get(config, :learning_algorithms, [:multi_armed_bandit, :contextual_bandit]),
      exploration_rate: Map.get(config, :exploration_rate, 0.1),
      update_interval_ms: Map.get(config, :learning_update_interval_ms, 300_000)
    ]
  end

  defp provider_manager_opts(config) do
    [
      name: ProviderManager,
      providers: Map.get(config, :providers, []),
      health_check_interval_ms: Map.get(config, :health_check_interval_ms, 30_000)
    ]
  end

  defp analytics_opts(config) do
    [
      name: Analytics,
      report_generation_interval_ms: Map.get(config, :analytics_report_interval_ms, 3_600_000),
      trend_analysis_enabled: Map.get(config, :trend_analysis_enabled, true),
      predictive_modeling_enabled: Map.get(config, :predictive_modeling_enabled, false)
    ]
  end

  defp count_configured_providers(config) do
    Map.get(config, :providers, [])
    |> length()
  end
end
