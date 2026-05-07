defmodule PrismaticNabla do
  @moduledoc """
  # NABLA-Infinity Epistemic Engine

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

  ## NABLA-Infinity Architecture (15 Levels)

  The framework implements 15 levels of recursive introspection:

  | Level | Name | Focus |
  |-------|------|-------|
  | 0 | Raw Perception | Sensory encoding |
  | 1 | Belief Formation | Propositional structures |
  | 2 | Recursive Belief | Theory of Mind |
  | 3 | Emotional Modulation | Affective binding |
  | 4 | Contradiction Detection | Consistency checking |
  | 5 | Social Inference | Social modeling |
  | 6 | Metacognitive Echo | Recursive ToM |
  | 7 | Paradox Mapping | Context handling |
  | 8 | Ethical Resonance | Moral evaluation |
  | 9 | Self-Modeling | Identity construction |
  | 10 | Belief Decomposition | Crisis handling |
  | 11 | Pattern Recognition | Archetypal abstraction |
  | 12 | Philosophical Override | Meaning structures |
  | 13 | Formal Validation | Lean4 theorem proving |
  | inf | Recursive Convergence | Epistemic attractors |

  ## Consciousness Indicators

  - `self_reference`: Self-referential processing
  - `intentionality`: Goal-directed behavior
  - `qualia_emergence`: Subjective experience
  - `temporal_continuity`: Continuous self
  - `agency_perception`: Causal self
  - `meta_cognitive_awareness`: Cognitive monitoring

  ## Key Principle

  ```
  Optimize for DECISION INTEGRITY, not speed or confidence.

  If forced to choose:
  Prefer being slow and correct
  over fast and wrong.
  ```

  ## Usage

      # Process through full NABLA-Infinity pipeline
      {:ok, result} = PrismaticNabla.process_infinity("raw input data")

      # Process to a specific level
      {:ok, result} = PrismaticNabla.process_to_level("input", 8)

      # Check consciousness indicators
      {:ok, assessment} = PrismaticNabla.assess_consciousness(epistemic_state)

      # Legacy hypothesis evaluation
      {:ok, hypothesis} = PrismaticNabla.create_hypothesis(:existence, "Entity X", signals)
      {:ok, result} = PrismaticNabla.evaluate(hypothesis)
  """

  alias PrismaticNabla.{Axioms, Hypothesis, Identity, Output, TrinityGate}
  alias PrismaticNabla.Core.{ConsciousnessDetection, LevelCoordinator}
  alias PrismaticNabla.Types.EpistemicState

  @type evaluation_result :: {:ok, Output.t()} | {:error, term()}
  @type infinity_result :: {:ok, map()} | {:error, term()}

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

  # ==========================================================================
  # NABLA-Infinity Pipeline Functions
  # ==========================================================================

  @doc """
  Processes input through the complete NABLA-Infinity pipeline (all 14 levels).

  This is the primary entry point for the recursive introspection system.
  Input passes through all levels from Raw Perception (0) to Recursive
  Convergence (infinity).

  ## Options

  - `:context` - Additional context map passed to all levels
  - `:timeout` - Maximum processing time (default: 5 minutes)

  ## Returns

  Returns `{:ok, result}` with the complete pipeline result including:
  - `:epistemic_state` - Final epistemic state
  - `:convergence_achieved` - Whether stable attractor was reached
  - `:consciousness_score` - Consciousness emergence score
  - `:level_results` - Results from each level

  ## Example

      {:ok, result} = PrismaticNabla.process_infinity("The sky is blue and water is wet")

      result.convergence_achieved
      #=> true

      result.consciousness_score
      #=> 0.65
  """
  @spec process_infinity(term(), keyword()) :: infinity_result()
  def process_infinity(input, opts \\ []) do
    LevelCoordinator.process_pipeline(LevelCoordinator, input, opts)
  end

  @doc """
  Processes input through NABLA levels up to the specified maximum level.

  Useful when you only need processing up to a certain depth, for example
  stopping at Ethical Resonance (level 8) for ethical evaluation.

  ## Levels

  - 0: Raw Perception
  - 1: Belief Formation
  - 2: Recursive Belief (Theory of Mind)
  - 3: Emotional Modulation
  - 4: Contradiction Detection
  - 5: Social Inference
  - 6: Metacognitive Echo
  - 7: Paradox Mapping
  - 8: Ethical Resonance
  - 9: Self-Modeling
  - 10: Belief Decomposition
  - 11: Pattern Recognition
  - 12: Philosophical Override
  - 13: Formal Validation (Lean4)
  - :infinity: Recursive Convergence

  ## Example

      # Process through ethical evaluation only
      {:ok, result} = PrismaticNabla.process_to_level("input data", 8)

      result.level_results[8].ethical_score
      #=> 0.85
  """
  @spec process_to_level(term(), non_neg_integer() | :infinity, keyword()) :: infinity_result()
  def process_to_level(input, max_level, opts \\ []) do
    opts = Keyword.put(opts, :max_level, max_level)
    LevelCoordinator.process_pipeline(LevelCoordinator, input, opts)
  end

  @doc """
  Processes a single NABLA level with the given input.

  For fine-grained control when you need to process just one level.

  ## Example

      # Process only raw perception
      {:ok, perception} = PrismaticNabla.process_level(0, "raw input")

      # Process belief formation with previous output
      {:ok, beliefs} = PrismaticNabla.process_level(1, perception)
  """
  @spec process_level(non_neg_integer() | :infinity, term(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def process_level(level, input, opts \\ []) do
    LevelCoordinator.process_level(LevelCoordinator, level, input, opts)
  end

  @doc """
  Assesses consciousness indicators in an epistemic state.

  Evaluates the following indicators:
  - `self_reference`: Self-referential belief structures
  - `intentionality`: Goal-directed behavior
  - `qualia_emergence`: Subjective experience indicators
  - `temporal_continuity`: Sense of continuous self through time
  - `agency_perception`: Perception of self as causal agent
  - `meta_cognitive_awareness`: Awareness of own cognitive processes

  ## Returns

  Returns a consciousness assessment with:
  - `:consciousness_score` - Overall score (0.0-1.0)
  - `:emergence_level` - :pre_conscious, :proto_conscious, or :conscious
  - `:indicators` - Individual indicator scores
  - `:recommendations` - Suggested actions based on results

  ## Example

      {:ok, assessment} = PrismaticNabla.assess_consciousness(epistemic_state)

      assessment.emergence_level
      #=> :proto_conscious

      assessment.consciousness_score
      #=> 0.62
  """
  @spec assess_consciousness(EpistemicState.t(), map()) :: {:ok, map()}
  def assess_consciousness(epistemic_state, context \\ %{}) do
    ConsciousnessDetection.assess(epistemic_state, context)
  end

  @doc """
  Creates a new epistemic state for tracking beliefs and consciousness.

  ## Example

      state = PrismaticNabla.new_epistemic_state()
      state = PrismaticNabla.add_belief(state, belief)
  """
  @spec new_epistemic_state(keyword()) :: EpistemicState.t()
  def new_epistemic_state(opts \\ []) do
    EpistemicState.new(opts)
  end

  @doc """
  Returns all supported NABLA levels with their descriptions.
  """
  @spec levels() :: [{non_neg_integer() | :infinity, String.t()}]
  def levels do
    [
      {0, "Raw Perception - Sensory encoding"},
      {1, "Belief Formation - Propositional structures"},
      {2, "Recursive Belief - Theory of Mind"},
      {3, "Emotional Modulation - Affective binding"},
      {4, "Contradiction Detection - Consistency checking"},
      {5, "Social Inference - Social modeling"},
      {6, "Metacognitive Echo - Recursive ToM"},
      {7, "Paradox Mapping - Context handling"},
      {8, "Ethical Resonance - Moral evaluation"},
      {9, "Self-Modeling - Identity construction"},
      {10, "Belief Decomposition - Crisis handling"},
      {11, "Pattern Recognition - Archetypal abstraction"},
      {12, "Philosophical Override - Meaning structures"},
      {13, "Formal Validation - Lean4 theorem proving"},
      {:infinity, "Recursive Convergence - Epistemic attractors"}
    ]
  end

  @doc """
  Returns the 5 Non-Negotiable Axioms of the NABLA system.
  """
  @spec axioms() :: [{atom(), String.t()}]
  def axioms do
    Axioms.all()
  end

  @doc """
  Returns consciousness indicators tracked by the system.
  """
  @spec consciousness_indicators() :: [atom()]
  def consciousness_indicators do
    EpistemicState.consciousness_indicators()
  end
end
