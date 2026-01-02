defmodule PrismaticTraits.Cognitive.CriticalJudgment do
  @moduledoc """
  Critical_judgment trait implementation representing the capacity to evaluate situations, decisions, and arguments with discernment and insight.

  This trait reflects a tendency toward analytical thinking, skepticism towards unsubstantiated claims, and influences decision-making processes, debate engagement, and problem-solving strategies.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `analytical_reasoning` - Analytical reasoning (0.0 to 1.0)
  - `skeptical_evaluation` - Skeptical evaluation (0.0 to 1.0)
  - `evidence_based_decision_making` - Evidence based decision making (0.0 to 1.0)
  - `argumentation_skill` - Argumentation skill (0.0 to 1.0)
  - `bias_detection` - Bias detection (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          analytical_reasoning: float(),
          skeptical_evaluation: float(),
          evidence_based_decision_making: float(),
          argumentation_skill: float(),
          bias_detection: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as constructive feedback, enhance critical evaluation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to defensive reasoning or bias.
      negative: 0.8,
      # Conflicts can hinder open-minded evaluation, reducing critical effectiveness.
      conflict: 0.7
    },
    environment_stability: %{
      # Stability allows for comprehensive analysis without immediate pressure.
      stable: 1.1,
      # Dynamic environments can challenge thorough evaluation due to rapid changes.
      dynamic: 0.9,
      # Chaos may lead to overwhelmed judgment, focusing on immediate issues.
      chaotic: 0.75
    },
    information_quality: %{
      # High-quality information enhances critical analysis and sound conclusions.
      high: 1.3,
      # Baseline
      moderate: 1.0,
      # Low-quality information can lead to poor judgment and misguided conclusions.
      low: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical_judgment,
    # Reflects a strong baseline intensity in critical evaluation.
    base_strength: 70,
    description: """
    Critical judgment is the ability to assess situations and arguments with insight and skepticism. 
    It influences analytical thinking, decision-making, and the ability to construct and deconstruct arguments.
    This trait often manifests in a cautious approach to information and a preference for evidence-based conclusions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.SystematicProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Gullibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :analytical_reasoning,
      :skeptical_evaluation,
      :evidence_based_decision_making,
      :argumentation_skill,
      :bias_detection
    ],
    prompt_instructions: """
    Express critical judgment thoughtfully and analytically.

    Specifically:
    - Use a measured and precise tone
    - Prioritize clear and concise language
    - Frame arguments with logical coherence
    - Express skepticism with respectful inquiry
    - Approach interactions with a focus on understanding and evidence
    """,
    state: [
      analytical_reasoning: 0.8,
      skeptical_evaluation: 0.75,
      evidence_based_decision_making: 0.85,
      argumentation_skill: 0.7,
      bias_detection: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CriticalJudgment{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CriticalJudgment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CriticalJudgment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback encourages more thorough analytical reasoning and boosts confidence in judgment.
    %__MODULE__{
      state
      | analytical_reasoning: min(1.0, state.analytical_reasoning + 0.1),
        evidence_based_decision_making: min(1.0, state.evidence_based_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_low_quality_information}) do
    # Low-quality information may undermine confidence and decrease the effectiveness of critical evaluation.
    %__MODULE__{
      state
      | skeptical_evaluation: max(0.2, state.skeptical_evaluation - 0.1),
        evidence_based_decision_making: max(0.2, state.evidence_based_decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions heighten the need for careful judgment and can stress analytical capabilities.
    %__MODULE__{
      state
      | analytical_reasoning: max(0.2, state.analytical_reasoning - 0.1),
        argumentation_skill: min(1.0, state.argumentation_skill + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :debate_engagement}) do
    # Engaging in debates can enhance argumentation skills and promote skeptical evaluation.
    %__MODULE__{
      state
      | argumentation_skill: min(1.0, state.argumentation_skill + 0.1),
        skeptical_evaluation: min(1.0, state.skeptical_evaluation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CriticalJudgment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CriticalJudgment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    analytical_reasoning = Map.get(state, :analytical_reasoning, 0.7)
    skeptical_evaluation = Map.get(state, :skeptical_evaluation, 0.7)
    _evidence_based_decision_making = Map.get(state, :evidence_based_decision_making, 0.7)
    _argumentation_skill = Map.get(state, :argumentation_skill, 0.7)
    _bias_detection = Map.get(state, :bias_detection, 0.7)

    """
    Express critical judgment by emphasizing rigorous analysis and questioning.

    Specifically:
    - Apply analytical reasoning skills to dissect complex issues
    - Maintain a healthy level of skepticism to ensure thorough evaluation
    - Engage in thoughtful debates with a focus on clarity and evidence
    - Use language that is both precise and accessible
    - Foster an environment of inquiry and open-mindedness
    """
  end
end
