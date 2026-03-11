defmodule PrismaticAiEvolution.Application do
  @moduledoc """
  OTP Application for AI-Enhanced Platform Evolution.

  Supervises the AI infrastructure components including language models,
  pattern analyzers, type inference engines, quality predictors, and
  optimization engines.

  ## Supervision Strategy

  The application uses a robust supervision tree with fault tolerance
  and automatic recovery for all AI components:

  ```
  PrismaticAiEvolution.Application (one_for_one)
  ├── Core.Supervisor (one_for_one)
  │   ├── Core.LanguageModel (GenServer)
  │   ├── Core.PatternAnalyzer (GenServer)
  │   ├── Core.TypeInferenceEngine (GenServer)
  │   └── Core.QualityPredictor (GenServer)
  ├── CodeGeneration.Supervisor (one_for_one)
  │   ├── CodeGeneration.TemplateEngine (GenServer)
  │   ├── CodeGeneration.NaturalLanguageProcessor (GenServer)
  │   └── CodeGeneration.RefactoringEngine (GenServer)
  ├── Testing.Supervisor (one_for_one)
  │   ├── Testing.TestGenerator (GenServer)
  │   ├── Testing.PropertyTester (GenServer)
  │   └── Testing.CoverageOptimizer (GenServer)
  ├── Optimization.Supervisor (one_for_one)
  │   ├── Optimization.PerformanceAnalyzer (GenServer)
  │   ├── Optimization.ArchitectureOptimizer (GenServer)
  │   └── Optimization.ResourceOptimizer (GenServer)
  ├── AI.ModelPool (DynamicSupervisor)
  │   └── [Dynamic AI Model Workers]
  ├── Telemetry.Server (GenServer)
  └── Config.Manager (GenServer)
  ```

  ## Features

  - **Fault Tolerance**: All AI components are supervised with automatic restart
  - **Performance Monitoring**: Comprehensive telemetry for all AI operations
  - **Dynamic Scaling**: AI model workers scale based on demand
  - **Configuration Management**: Runtime configuration updates without restart
  - **Health Monitoring**: Continuous health checks for all AI components

  ## Startup Sequence

  1. **Core AI System**: Language models and pattern analyzers initialize first
  2. **Specialized Components**: Code generation, testing, and optimization engines
  3. **Model Pool**: Dynamic supervisor for scaling AI model workers
  4. **Monitoring Systems**: Telemetry and health monitoring come online last

  ## Environment Variables

  - `AI_EVOLUTION_ENABLED` - Enable AI Evolution system (default: true)
  - `CLAUDE_API_KEY` - Anthropic Claude API key for LLM operations
  - `OLLAMA_BASE_URL` - Local Ollama instance URL
  - `AI_WORKER_POOL_SIZE` - Initial AI worker pool size (default: 5)
  - `AI_MAX_CONCURRENT_REQUESTS` - Maximum concurrent AI requests (default: 10)
  """

  use Application

  alias PrismaticAiEvolution.Core
  alias PrismaticAiEvolution.CodeGeneration
  alias PrismaticAiEvolution.Testing
  alias PrismaticAiEvolution.Optimization
  alias PrismaticAiEvolution.AI.ModelPool
  alias PrismaticAiEvolution.Telemetry
  alias PrismaticAiEvolution.Config

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting AI-Enhanced Platform Evolution System")

    # Initialize telemetry events
    Telemetry.attach_handlers()

    children = [
      # Core AI infrastructure
      {Core.Supervisor, name: Core.Supervisor},

      # Code generation subsystem
      {CodeGeneration.Supervisor, name: CodeGeneration.Supervisor},

      # Testing subsystem
      {Testing.Supervisor, name: Testing.Supervisor},

      # Optimization subsystem
      {Optimization.Supervisor, name: Optimization.Supervisor},

      # Dynamic AI model pool
      {ModelPool, name: ModelPool},

      # Telemetry and monitoring
      {Telemetry.Server, name: Telemetry.Server},

      # Configuration management
      {Config.Manager, name: Config.Manager}
    ]

    # Configure supervision strategy for fault tolerance
    opts = [
      strategy: :one_for_one,
      name: PrismaticAiEvolution.Supervisor,
      max_restarts: 5,
      max_seconds: 60
    ]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("AI-Enhanced Platform Evolution System started successfully")
        post_startup_tasks()
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start AI Evolution System: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping AI-Enhanced Platform Evolution System")
    Telemetry.detach_handlers()
    :ok
  end

  # Private Functions

  defp post_startup_tasks do
    # Perform post-startup initialization tasks
    Task.start_link(fn ->
      # Wait for all systems to stabilize
      Process.sleep(1000)

      # Initialize AI model connections
      initialize_ai_models()

      # Perform system health check
      perform_health_check()

      # Log system readiness
      log_system_status()
    end)
  end

  defp initialize_ai_models do
    # Initialize connections to AI providers
    case Config.Manager.get_ai_config() do
      {:ok, config} ->
        if config.claude_enabled do
          Core.LanguageModel.initialize_claude()
        end

        if config.ollama_enabled do
          Core.LanguageModel.initialize_ollama()
        end

        Logger.info("AI models initialized successfully")

      {:error, reason} ->
        Logger.warning("Failed to initialize AI models: #{inspect(reason)}")
    end
  end

  defp perform_health_check do
    # Perform comprehensive health check of all AI components
    components = [
      Core.LanguageModel,
      Core.PatternAnalyzer,
      Core.TypeInferenceEngine,
      Core.QualityPredictor,
      CodeGeneration.TemplateEngine,
      CodeGeneration.NaturalLanguageProcessor,
      CodeGeneration.RefactoringEngine,
      Testing.TestGenerator,
      Testing.PropertyTester,
      Testing.CoverageOptimizer,
      Optimization.PerformanceAnalyzer,
      Optimization.ArchitectureOptimizer,
      Optimization.ResourceOptimizer
    ]

    health_results =
      components
      |> Enum.map(fn component ->
        case component.health_check() do
          :ok -> {component, :healthy}
          {:error, reason} -> {component, {:unhealthy, reason}}
        end
      end)

    unhealthy_components =
      health_results
      |> Enum.filter(fn {_component, status} -> match?({:unhealthy, _}, status) end)

    if Enum.empty?(unhealthy_components) do
      Logger.info("All AI components are healthy")
    else
      Logger.warning("Unhealthy AI components detected: #{inspect(unhealthy_components)}")
    end

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_ai_evolution, :health_check],
      %{healthy_count: length(components) - length(unhealthy_components),
        unhealthy_count: length(unhealthy_components)},
      %{components: components, results: health_results}
    )
  end

  defp log_system_status do
    # Log comprehensive system status
    {:ok, config} = Config.Manager.get_ai_config()

    Logger.info("""
    AI-Enhanced Platform Evolution System Status:

    🧠 Core AI System:
      - Language Model: #{if config.claude_enabled, do: "Claude API", else: "Disabled"}#{if config.ollama_enabled, do: " + Ollama", else: ""}
      - Pattern Analyzer: Active
      - Type Inference Engine: Active
      - Quality Predictor: Active

    🔧 Code Generation:
      - Template Engine: Active
      - Natural Language Processor: Active
      - Refactoring Engine: Active

    🧪 Testing Framework:
      - Test Generator: Active
      - Property Tester: Active
      - Coverage Optimizer: Active

    ⚡ Optimization Engine:
      - Performance Analyzer: Active
      - Architecture Optimizer: Active
      - Resource Optimizer: Active

    🏊 Model Pool:
      - Initial Workers: #{config.worker_pool_size}
      - Max Concurrent: #{config.max_concurrent_requests}

    📊 Features Enabled:
      - Type Inference: #{config.enable_type_inference}
      - Code Generation: #{config.enable_code_generation}
      - Quality Prediction: #{config.enable_quality_prediction}
      - Autonomous Testing: #{config.enable_autonomous_testing}
      - Optimization: #{config.enable_optimization}

    System ready for AI-enhanced platform evolution! 🚀
    """)
  end
end