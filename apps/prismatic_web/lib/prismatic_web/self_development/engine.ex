defmodule PrismaticWeb.SelfDevelopment.Engine do
  @moduledoc """
  Self-Development Engine for the Prismatic Platform.

  Enables introspection, self-analysis, and feedback-driven improvement.
  Integrates with self-healing and ADRS subsystems for continuous evolution.

  ## Key Concepts

    - Analyzer: Pluggable module that inspects a specific aspect of the system.
    - ImprovementStrategy: Pluggable module that proposes or enacts improvements.
    - Feedback Loop: Monitors the effect of improvements and adapts future actions.

  ## Usage

      # Run all analyzers and enact improvements
      PrismaticWeb.SelfDevelopment.Engine.run_self_development_cycle()

      # Register a custom analyzer or strategy
      PrismaticWeb.SelfDevelopment.Engine.register_analyzer(MyAnalyzer)
      PrismaticWeb.SelfDevelopment.Engine.register_strategy(MyStrategy)
  """

  require Logger

  @type analyzer :: module()
  @type strategy :: module()
  @type analysis_result :: %{aspect: atom(), findings: any()}
  @type improvement_proposal :: %{aspect: atom(), proposal: any(), strategy: module()}

  @analyzers_key :prismatic_self_development_analyzers
  @strategies_key :prismatic_self_development_strategies

  @doc """
  Registers a new analyzer module.
  """
  @spec register_analyzer(term()) :: term()
  def register_analyzer(mod) when is_atom(mod) do
    analyzers = Process.get(@analyzers_key, [])
    Process.put(@analyzers_key, Enum.uniq([mod | analyzers]))
    :ok
  end

  @doc """
  Registers a new improvement strategy module.
  """
  @spec register_strategy(term()) :: term()
  def register_strategy(mod) when is_atom(mod) do
    strategies = Process.get(@strategies_key, [])
    Process.put(@strategies_key, Enum.uniq([mod | strategies]))
    :ok
  end

  @doc """
  Returns the list of registered analyzers.
  """
  @spec analyzers() :: term()
  def analyzers do
    Process.get(@analyzers_key, default_analyzers())
  end

  @doc """
  Returns the list of registered improvement strategies.
  """
  @spec strategies() :: term()
  def strategies do
    Process.get(@strategies_key, default_strategies())
  end

  @doc """
  Runs the self-development cycle:
    1. Runs all analyzers to introspect system state.
    2. Aggregates findings and generates improvement proposals.
    3. Applies improvement strategies.
    4. Monitors and logs feedback for future cycles.
  """
  @spec run_self_development_cycle(term()) :: term()
  def run_self_development_cycle(opts \\ []) do
    Logger.info("[SelfDevelopment] Starting self-development cycle")

    analysis_results =
      Enum.flat_map(analyzers(), fn analyzer ->
        try do
          analyzer.analyze(opts)
        rescue
          e ->
            Logger.error("[SelfDevelopment] Analyzer #{inspect(analyzer)} failed: #{inspect(e)}")
            []
        end
      end)

    proposals =
      Enum.flat_map(analysis_results, fn result ->
        Enum.flat_map(strategies(), fn strategy ->
          try do
            strategy.propose_improvement(result)
          rescue
            e ->
              Logger.error("[SelfDevelopment] Strategy #{inspect(strategy)} failed: #{inspect(e)}")
              []
          end
        end)
      end)

    applied =
      Enum.map(proposals, fn %{strategy: strategy, proposal: proposal, aspect: aspect} = p ->
        try do
          case strategy.enact_improvement(proposal) do
            :ok ->
              Logger.info("[SelfDevelopment] Applied improvement for #{aspect} via #{inspect(strategy)}")
              Map.put(p, :applied, true)

            {:error, reason} ->
              Logger.warning(
                "[SelfDevelopment] Failed to apply improvement for #{aspect} via #{inspect(strategy)}: #{inspect(reason)}"
              )

              Map.put(p, :applied, false)
          end
        rescue
          e ->
            Logger.error("[SelfDevelopment] Error applying improvement: #{inspect(e)}")
            Map.put(p, :applied, false)
        end
      end)

    # Feedback loop: monitor effects (stub, to be extended)
    feedback = monitor_improvement_effects(applied)
    Logger.info("[SelfDevelopment] Cycle complete. Feedback: #{inspect(feedback)}")
    {:ok, %{analysis: analysis_results, proposals: proposals, applied: applied, feedback: feedback}}
  end

  @doc """
  Monitors the effects of applied improvements (stub for extension).
  """
  @spec monitor_improvement_effects(term()) :: term()
  def monitor_improvement_effects(_applied) do
    # Integrate with Telemetry, DiagnosticEngine, ADRS, etc.
    :ok
  end

  @doc """
  Suggests an improvement via ADRS subsystem.
  """
  @spec suggest_improvement(term()) :: term()
  def suggest_improvement(pattern) do
    event = %{type: :self_development_suggestion, pattern: pattern}
    PrismaticWeb.SelfHealing.ADRSEngine.process_event(event)
  end

  # Default analyzers (can be extended)
  defp default_analyzers do
    [
      PrismaticWeb.SelfDevelopment.Analyzers.PerformanceAnalyzer,
      PrismaticWeb.SelfDevelopment.Analyzers.ErrorPatternAnalyzer
    ]
  end

  # Default improvement strategies (can be extended)
  defp default_strategies do
    [
      PrismaticWeb.SelfDevelopment.Strategies.DynamicConfigTuning,
      PrismaticWeb.SelfDevelopment.Strategies.ModuleReloading,
      PrismaticWeb.SelfDevelopment.Strategies.ADRSImprovement
    ]
  end
end

# --- Example Analyzer: PerformanceAnalyzer ---
defmodule PrismaticWeb.SelfDevelopment.Analyzers.PerformanceAnalyzer do
  @moduledoc """
  Analyzer for system performance metrics.
  """
  @spec analyze(term()) :: term()
  def analyze(_opts) do
    # Example: Fetch slow modules from Telemetry or DiagnosticEngine
    slow_modules = PrismaticWeb.SelfHealing.DiagnosticEngine.get_slow_modules()
    [%{aspect: :performance, findings: %{slow_modules: slow_modules}}]
  end
end

# --- Example Analyzer: ErrorPatternAnalyzer ---
defmodule PrismaticWeb.SelfDevelopment.Analyzers.ErrorPatternAnalyzer do
  @moduledoc """
  Analyzer for recurring error patterns.
  """
  require Logger

  @spec analyze(term()) :: term()
  def analyze(_opts) do
    # Example: Fetch frequent errors from DiagnosticEngine
    error_patterns = PrismaticWeb.SelfHealing.DiagnosticEngine.get_frequent_errors()
    [%{aspect: :errors, findings: %{patterns: error_patterns}}]
  end
end

# --- Example Strategy: DynamicConfigTuning ---
defmodule PrismaticWeb.SelfDevelopment.Strategies.DynamicConfigTuning do
  @moduledoc """
  Strategy for adaptive configuration tuning.
  """
  require Logger

  def propose_improvement(%{aspect: :performance, findings: %{slow_modules: modules}})
      when is_list(modules) and modules != [] do
    # Propose config changes for slow modules
    Enum.map(modules, fn mod ->
      %{aspect: :performance, proposal: {:tune_config, mod}, strategy: __MODULE__}
    end)
  end

  def propose_improvement(_), do: []

  @spec enact_improvement(tuple()) :: :ok | {:error, atom()}
  def enact_improvement({:tune_config, mod}) do
    # Example: Call into config system to tune
    Logger.info("[SelfDevelopment] Tuning config for #{inspect(mod)}")
    :ok
  end

  def enact_improvement(_), do: {:error, :unknown_proposal}
end

# --- Example Strategy: ModuleReloading ---
defmodule PrismaticWeb.SelfDevelopment.Strategies.ModuleReloading do
  @moduledoc """
  Strategy for dynamic module reloading.
  """
  require Logger

  def propose_improvement(%{aspect: :performance, findings: %{slow_modules: modules}})
      when is_list(modules) and modules != [] do
    # Propose reload for slow modules
    Enum.map(modules, fn mod ->
      %{aspect: :performance, proposal: {:reload_module, mod}, strategy: __MODULE__}
    end)
  end

  def propose_improvement(_), do: []

  @spec enact_improvement(tuple()) :: :ok | {:error, atom()}
  def enact_improvement({:reload_module, mod}) do
    # Example: Reload module (stub)
    Logger.info("[SelfDevelopment] Reloading module #{inspect(mod)}")
    :ok
  end

  def enact_improvement(_), do: {:error, :unknown_proposal}
end

# --- Example Strategy: ADRSImprovement ---
defmodule PrismaticWeb.SelfDevelopment.Strategies.ADRSImprovement do
  @moduledoc """
  Strategy for proposing improvements via ADRS subsystem.
  """

  require Logger

  def propose_improvement(%{aspect: :errors, findings: %{patterns: patterns}})
      when is_list(patterns) and patterns != [] do
    # Propose ADRS suggestions for error patterns
    Enum.map(patterns, fn pattern ->
      %{aspect: :errors, proposal: {:adrs_suggestion, pattern}, strategy: __MODULE__}
    end)
  end

  def propose_improvement(_), do: []

  @spec enact_improvement(tuple()) :: :ok | {:error, atom()}
  def enact_improvement({:adrs_suggestion, pattern}) do
    # Example: Call ADRS engine to suggest improvement
    Logger.info("[SelfDevelopment] Proposing ADRS improvement for pattern #{inspect(pattern)}")
    PrismaticWeb.SelfHealing.ADRSEngine.suggest_improvement(pattern)
    :ok
  end

  def enact_improvement(_), do: {:error, :unknown_proposal}
end
