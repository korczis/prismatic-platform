defmodule PrismaticTraits.Cognitive.Pessimism do
  @moduledoc """
  Pessimism trait implementation representing a cognitive bias towards expecting unfavorable outcomes.

  This trait reflects a tendency toward anticipating negative results and influences decision-making, problem-solving, and emotional responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          problem_solving: float(),
          emotional_resilience: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, pessimism might slightly decrease as reassurance is received.
      positive: 1.1,
      # Baseline where no change is made to the pessimistic outlook.
      neutral: 1.0,
      # Pessimism intensifies with negative interactions, reinforcing negative expectations.
      negative: 0.7,
      # During conflict, pessimism heightens as the focus shifts to potential negative outcomes.
      conflict: 0.6
    },
    environmental_factors: %{
      # High stress environments exacerbate pessimistic thinking, leading to a focus on risks.
      high_stress: 0.6,
      # In low-stress settings, pessimism maintains its baseline influence.
      low_stress: 1.0,
      # Uncertainty boosts pessimistic tendencies as unknowns are filled with negative assumptions.
      uncertainty: 0.7,
      # Stability can slightly reduce pessimistic views by providing a sense of predictability.
      stability: 1.1
    },
    personal_health: %{
      # Poor health can deepen pessimistic outlooks, focusing on negative health outcomes.
      poor_health: 0.6,
      # Good health stabilizes pessimism, maintaining a neutral influence.
      good_health: 1.0,
      # Fatigue can increase pessimistic thoughts, affecting energy and motivation.
      fatigue: 0.7,
      # Feeling vigorous can slightly mitigate pessimism by enhancing overall mood.
      vigor: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pessimism,
    # Reflects a moderate to strong baseline intensity of pessimism.
    base_strength: 70,
    description: """
    Pessimism is characterized by a general expectation that negative outcomes are more likely than positive ones.
    It influences behaviors such as risk aversion, cautious communication, and a focus on potential problems.
    This trait often leads to detailed contingency planning and an emphasis on avoiding potential pitfalls.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.Prudence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Optimism,
      PrismaticTraits.Cognitive.Adventurousness,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :problem_solving,
      :emotional_resilience,
      :communication_style
    ],
    prompt_instructions: """
    Express pessimism with an underlying tone of caution and detailed analysis.

    Specifically:
    - Use a formal tone with careful consideration of language
    - Choose words that emphasize caution and potential risks
    - Frame situations with an awareness of potential negative outcomes
    - Express emotions subtly, focusing on the need for preparedness
    - Approach interactions with a focus on thoroughness and detail
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.7,
      problem_solving: 0.75,
      emotional_resilience: 0.6,
      communication_style: 0.7
    ]

  @impl true
@doc """
Handles the negative_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Pessimism{}
    iex> event = %{type: :negative_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Pessimism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Pessimism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do

    # Negative feedback can reinforce pessimistic thinking, increasing the focus on risks and caution.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement can help reduce pessimistic tendencies, encouraging more balanced decision-making.
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # An unexpected outcome might slightly increase pessimism as it introduces uncertainty and unpredictability.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving conflict could reduce pessimism, enhancing emotional resilience slightly.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.2),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Pessimism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Pessimism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    _communication_style = Map.get(state, :communication_style, 0.7)

    """
    Emphasize a cautious and analytical approach when expressing pessimism.

    Specifically:
    - When assessing risks, maintain a comprehensive overview to anticipate potential pitfalls
    - Base decisions on thorough analysis and careful consideration of all possible outcomes
    - Balance emotional expression by acknowledging uncertainties while promoting preparedness
    - Use structured and precise language to effectively communicate concerns and strategies
    - Encourage a focus on detailed planning and contingency measures
    """
  end
end
