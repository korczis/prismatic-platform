defmodule PrismaticIntelligence do
  @moduledoc """
  Intelligence Engine for the Prismatic Platform.

  Provides a unified decision-making, evaluation, and learning pipeline
  that transforms isolated orchestration components into an adaptive
  intelligence system.

  ## Architecture

      Input → Decision Coordinator → Strategy Evaluation → Decision
                                                              ↓
      Feedback Loop ← Agent Profile ← Evaluation Pipeline ← Outcome

  ## Core Components

  - **Decision Coordinator** - Orchestrates decision-making with pluggable strategies
  - **Evaluation Pipeline** - Measures decision quality against actual outcomes
  - **Feedback Loop** - Learns from evaluations to improve future decisions
  - **Agent Profile Registry** - Tracks per-agent performance and calibration

  ## Strategies

  - `:bayesian` - Bayesian evidence weighting (best for probabilistic evidence)
  - `:competing_hypotheses` - ACH analysis (best for intelligence analysis)
  - `:monte_carlo` - Stochastic simulation (best for uncertainty quantification)

  ## Quick Start

      alias PrismaticIntelligence, as: Intel
      alias PrismaticIntelligence.Types.Hypothesis

      # 1. Create hypotheses
      h1 = Hypothesis.new("Entity is legitimate", confidence: 0.6)
      h2 = Hypothesis.new("Entity is shell company", confidence: 0.3)

      # 2. Gather evidence
      evidence = [
        %{id: "e1", type: :registry, content: "registered 2020",
          weight: 0.7, source: "ares", timestamp: DateTime.utc_now()}
      ]

      # 3. Make a decision
      {:ok, decision} = Intel.decide("Is entity legitimate?", [h1, h2], evidence, :bayesian)
      decision.selected.label  # => "Entity is legitimate"
      decision.confidence      # => 0.72

      # 4. Later, evaluate against actual outcome
      {:ok, evaluation} = Intel.evaluate(decision.id, %{risk: :low, confidence: 0.8})
      evaluation.pass          # => true

      # 5. Check agent performance
      {:ok, profile} = Intel.agent_profile("ares")
      profile.accuracy         # => 0.85

  """

  alias PrismaticIntelligence.AgentProfile.Registry, as: ProfileRegistry
  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Evaluation.Pipeline
  alias PrismaticIntelligence.Feedback.Loop
  alias PrismaticIntelligence.Types.Hypothesis

  # ──────────────────────────────────────────────
  # Decision API
  # ──────────────────────────────────────────────

  @doc """
  Makes a decision by evaluating hypotheses against evidence.

  This is the primary entry point for the intelligence system.

  ## Arguments

  - `question` - The question being decided
  - `hypotheses` - List of competing hypotheses
  - `evidence` - Evidence items to consider
  - `strategy` - Decision strategy (`:bayesian`, `:competing_hypotheses`, `:monte_carlo`)
  - `opts` - Strategy-specific options

  ## Returns

  `{:ok, decision}` with the complete decision including selected hypothesis,
  confidence score, and full reasoning trace.

  ## Examples

      iex> alias PrismaticIntelligence, as: Intel
      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h1 = Hypothesis.new("A", confidence: 0.7)
      iex> h2 = Hypothesis.new("B", confidence: 0.3)
      iex> {:ok, decision} = Intel.decide("Which?", [h1, h2], [], :bayesian)
      iex> decision.status
      :decided

  """
  @spec decide(String.t(), [Hypothesis.t()], list(), atom(), keyword()) ::
          {:ok, map()} | {:error, term()}
  defdelegate decide(question, hypotheses, evidence, strategy, opts \\ []),
    to: Coordinator

  @doc """
  Retrieves a stored decision by ID.
  """
  @spec get_decision(String.t()) :: {:ok, map()} | {:error, :not_found}
  defdelegate get_decision(decision_id), to: Coordinator

  @doc """
  Lists recent decisions.

  ## Options

  - `:limit` - Max results (default: 50)
  - `:status` - Filter by status
  """
  @spec list_decisions(keyword()) :: [map()]
  defdelegate list_decisions(opts \\ []), to: Coordinator

  @doc """
  Returns available decision strategies.
  """
  @spec available_strategies() :: [atom()]
  defdelegate available_strategies(), to: Coordinator

  # ──────────────────────────────────────────────
  # Evaluation API
  # ──────────────────────────────────────────────

  @doc """
  Evaluates a decision against its actual outcome.

  ## Arguments

  - `decision_id` - The decision to evaluate
  - `actual_outcome` - The observed result
  - `opts` - Options including `:tolerance` (default: 0.15)

  ## Returns

  `{:ok, evaluation}` with deviation, pass/fail, and confidence delta.

  ## Examples

      {:ok, eval} = Intel.evaluate("dec-123", %{risk: :medium})
      eval.pass       # => true
      eval.deviation  # => 0.08

  """
  @spec evaluate(String.t(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  defdelegate evaluate(decision_id, actual_outcome, opts \\ []), to: Pipeline

  @doc """
  Returns evaluation statistics.
  """
  @spec evaluation_statistics() :: map()
  defdelegate evaluation_statistics(), to: Pipeline, as: :statistics

  # ──────────────────────────────────────────────
  # Feedback API
  # ──────────────────────────────────────────────

  @doc """
  Submits a user correction for a decision.

  ## Examples

      :ok = Intel.correct("dec-123", "agent-1", 0.05, %{reason: "accurate"})

  """
  @spec correct(String.t(), String.t(), float(), map()) :: :ok
  defdelegate correct(decision_id, agent_id, adjustment, context \\ %{}),
    to: Loop,
    as: :submit_user_correction

  @doc """
  Returns feedback loop statistics and trends.
  """
  @spec feedback_statistics() :: map()
  defdelegate feedback_statistics(), to: Loop, as: :statistics

  @doc """
  Returns strategy performance summary.
  """
  @spec strategy_performance() :: map()
  defdelegate strategy_performance(), to: Loop

  # ──────────────────────────────────────────────
  # Agent Profile API
  # ──────────────────────────────────────────────

  @doc """
  Gets the performance profile for an agent.

  ## Examples

      {:ok, profile} = Intel.agent_profile("osint-agent-1")
      profile.accuracy  # => 0.85

  """
  @spec agent_profile(String.t()) :: {:ok, map()}
  defdelegate agent_profile(agent_id), to: ProfileRegistry, as: :get_profile

  @doc """
  Returns the top agents for a given domain.

  ## Examples

      top = Intel.top_agents(:osint, limit: 5)

  """
  @spec top_agents(atom(), keyword()) :: [map()]
  defdelegate top_agents(domain, opts \\ []), to: ProfileRegistry, as: :top_agents_for

  @doc """
  Returns all agent profiles.
  """
  @spec all_agent_profiles() :: [map()]
  defdelegate all_agent_profiles(), to: ProfileRegistry, as: :all_profiles

  @doc """
  Returns the confidence calibration error for an agent.

  Positive = overconfident, negative = underconfident, 0 = well-calibrated.
  """
  @spec calibration_error(String.t()) :: float()
  defdelegate calibration_error(agent_id), to: ProfileRegistry
end
