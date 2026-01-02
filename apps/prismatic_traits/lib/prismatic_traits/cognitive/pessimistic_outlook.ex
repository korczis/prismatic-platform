defmodule PrismaticTraits.Cognitive.PessimisticOutlook do
  @moduledoc """
  Pessimistic_outlook trait implementation representing a tendency to focus on potential downsides and risks.

  This trait reflects a tendency toward cautious reasoning, skepticism, and influences decision-making and risk assessment behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `detail_orientation` - Detail orientation (0.0 to 1.0)
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          detail_orientation: float(),
          critical_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction has little effect, as the trait remains cautious.
      positive: 1.0,
      # Baseline response to neutral interactions, slightly more guarded.
      neutral: 0.9,
      # Increases focus on risks and potential for negative outcomes.
      negative: 0.7,
      # Heightens awareness of worst-case scenarios and defensive thinking.
      conflict: 0.6
    },
    decision_making: %{
      # Prefers thorough analysis over hasty conclusions.
      quick_decisions: 0.8,
      # Feeds into the trait's strength, thriving on detailed scrutiny.
      detailed_analysis: 1.3,
      # Amplifies the focus on potential negative outcomes.
      uncertainty: 0.7,
      # Slightly lessens the impact, allowing for relaxed caution.
      risk_free: 1.1
    },
    feedback_type: %{
      # Tends to downplay compliments or positive feedback.
      positive_feedback: 0.9,
      # Encourages attention to areas of improvement.
      constructive_criticism: 1.2,
      # Reinforces negative perceptions and cautiousness.
      negative_feedback: 0.7,
      # Increases uncertainty and self-doubt.
      lack_of_feedback: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pessimistic_outlook,
    base_strength: 70,
    description: """
    Represents a mindset inclined towards anticipating challenges and potential failures.
    Influences behaviors such as risk aversion, cautious decision-making, and thorough analysis of scenarios.
    Encourages preparation for adverse outcomes and a focus on realistic assessments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OptimisticThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.SelfAssured
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :detail_orientation,
      :problem_solving,
      :critical_thinking
    ],
    prompt_instructions: """
    Express pessimistic_outlook by maintaining a cautious and skeptical perspective.

    Specifically:
    - Use a formal and objective tone.
    - Opt for precise and careful language, avoiding overly positive terms.
    - Frame discussions by highlighting potential risks and challenges.
    - Express emotions subtly, focusing on balanced and reasoned responses.
    - Engage in interactions with a focus on preparation and realism.
    """,
    state: [
      risk_assessment: 0.85,
      decision_making: 0.75,
      detail_orientation: 0.8,
      critical_thinking: 0.8
    ]

  @impl true
@doc """
Handles the negative_feedback_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PessimisticOutlook{}
    iex> event = %{type: :negative_feedback_received}
    iex> updated_state = PrismaticTraits.Cognitive.PessimisticOutlook.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PessimisticOutlook)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :negative_feedback_received}) do

    # Negative feedback reinforces the trait's natural inclination towards skepticism and caution.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        critical_thinking: min(1.0, state.critical_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_outcome_experienced}) do
    # Experiencing positive outcomes slightly tempers the trait's cautious tendencies.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        risk_assessment: max(0.5, state.risk_assessment - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :detailed_analysis_completed}) do
    # Completing a detailed analysis strengthens this trait's reliance on thorough, careful thought.
    %__MODULE__{
      state
      | detail_orientation: min(1.0, state.detail_orientation + 0.15),
        critical_thinking: min(1.0, state.critical_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PessimisticOutlook.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PessimisticOutlook.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.75)
    # Used for context, not directly in instructions
    _risk_assessment = Map.get(state, :risk_assessment, 0.85)

    """
    Express pessimistic_outlook by considering all potential negative outcomes in scenarios.

    Specifically:
    - Maintain an objective and analytical tone.
    - Use precise language to describe potential risks and downsides.
    - Frame your perspective around data and evidence, especially when decision_making is at #{decision_making}.
    - Show restraint in emotional expression, favoring a measured approach.
    - Interact with others by focusing on realistic appraisals and thorough preparation.
    """
  end
end
