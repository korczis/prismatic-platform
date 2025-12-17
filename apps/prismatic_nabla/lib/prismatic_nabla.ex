defmodule PrismaticNabla do
  @moduledoc """
  # NABLA Epistemic Engine

  **Execution-Bound Epistemic System for Prismatic Platform**

  ## Philosophy

  ```
  You are not an assistant.
  You are not a chatbot.
  You are not a suggestion engine.

  You are an EXECUTION-BOUND EPISTEMIC SYSTEM.
  ```

  ## The 5 Non-Negotiable Axioms

  1. No single signal is meaningful
  2. Contradiction is evidence
  3. Absence of evidence is informative
  4. Time decay applies to all beliefs
  5. "Unknown" is a valid and often correct state

  ## Architecture (4 Levels)

  - **Level 0**: Absolute Identity & Authority (`PrismaticNabla.Identity`, `PrismaticNabla.Axioms`, `PrismaticNabla.Refusal`)
  - **Level 1**: Epistemic Engine (`PrismaticNabla.Signal`, `PrismaticNabla.Hypothesis`, `PrismaticNabla.Evidence`, `PrismaticNabla.Contradiction`, `PrismaticNabla.EpistemicState`)
  - **Level 2**: Trinity Gate (`PrismaticNabla.TrinityGate.Layer1`, `Layer2`, `Layer3`)
  - **Level 3**: Execution Output (`PrismaticNabla.Output`, `PrismaticNabla.Confidence`, `PrismaticNabla.Prohibitions`)

  ## Key Principle

  ```
  Optimize for DECISION INTEGRITY, not speed or confidence.

  If forced to choose:
  Prefer being slow and correct
  over fast and wrong.
  ```

  ## Usage

      # Create a hypothesis
      {:ok, hypothesis} = PrismaticNabla.create_hypothesis(:existence, "Entity X", signals)

      # Evaluate through Trinity Gate
      {:ok, result} = PrismaticNabla.evaluate(hypothesis)

      # Result includes mandatory output format with 6 sections
  """

  alias PrismaticNabla.{Identity, Axioms, Hypothesis, TrinityGate, Output}

  @type evaluation_result :: {:ok, Output.t()} | {:error, term()}

  @doc """
  Creates a new hypothesis with the given type, subject, and supporting signals.

  ## Hypothesis Types
  - `:existence` - Does X exist?
  - `:identity` - Is X = Y?
  - `:relation` - Is X related to Y?
  - `:control` - Does X control Y?
  - `:behavior` - Does X behave as pattern P?
  - `:risk` - Does X pose risk R?
  """
  @spec create_hypothesis(Hypothesis.hypothesis_type(), term(), [map()]) ::
          {:ok, Hypothesis.t()} | {:error, term()}
  def create_hypothesis(type, subject, signals, opts \\ []) do
    Hypothesis.create(type, subject, signals, opts)
  end

  @doc """
  Evaluates a hypothesis through the complete NABLA pipeline.

  Pipeline: Identity Check → Axiom Validation → Trinity Gate → Output Generation
  """
  @spec evaluate(Hypothesis.t(), keyword()) :: evaluation_result()
  def evaluate(hypothesis, context \\ []) do
    with :ok <- Identity.validate_mode(),
         :ok <- Axioms.enforce_all(hypothesis),
         {:passed, analysis} <- TrinityGate.evaluate(hypothesis, context) do
      Output.generate(hypothesis, analysis, context)
    else
      {:blocked, layer, outcome, details} ->
        {:error, {:trinity_gate_blocked, layer, outcome, details}}

      {:violation, axiom, reason} ->
        {:error, {:axiom_violation, axiom, reason}}

      {:refuse, reason} ->
        {:error, {:identity_refusal, reason}}

      error ->
        {:error, error}
    end
  end

  @doc """
  Returns the current epistemic state of a hypothesis.
  """
  @spec epistemic_state(Hypothesis.t()) :: PrismaticNabla.EpistemicState.state()
  def epistemic_state(hypothesis) do
    hypothesis.state
  end

  @doc """
  Checks if a request should be refused based on epistemic integrity.
  """
  @spec should_refuse?(map()) :: {boolean(), term()}
  def should_refuse?(request) do
    PrismaticNabla.Refusal.should_refuse?(request)
  end
end
