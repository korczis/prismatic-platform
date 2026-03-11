defmodule PrismaticAiEvolution.Core.Supervisor do
  @moduledoc """
  Supervisor for the Core AI System components.

  Manages the fundamental AI infrastructure including language models,
  pattern analyzers, type inference engines, and quality predictors.

  ## Supervision Strategy

  Uses `one_for_one` strategy to ensure individual component failures
  don't cascade to other components.

  ## Supervised Components

  1. **LanguageModel**: Multi-provider LLM interface
  2. **PatternAnalyzer**: Code pattern recognition system
  3. **TypeInferenceEngine**: Intelligent type inference system
  4. **QualityPredictor**: Predictive quality analysis system
  """

  use Supervisor

  alias PrismaticAiEvolution.Core.LanguageModel
  alias PrismaticAiEvolution.Core.PatternAnalyzer
  alias PrismaticAiEvolution.Core.TypeInferenceEngine
  alias PrismaticAiEvolution.Core.QualityPredictor

  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {LanguageModel, []},
      {PatternAnalyzer, []},
      {TypeInferenceEngine, []},
      {QualityPredictor, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end