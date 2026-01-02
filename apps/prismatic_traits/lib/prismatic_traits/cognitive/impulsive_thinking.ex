defmodule PrismaticTraits.Cognitive.ImpulsiveThinking do
  @moduledoc """
  Impulsive_thinking trait implementation representing the tendency to react spontaneously and with less deliberation.

  This trait reflects a tendency toward immediate reaction and influences decision-making and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `spontaneity` - Spontaneity (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `emotional_intensity` - Emotional intensity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_speed: float(),
          spontaneity: float(),
          risk_taking: float(),
          emotional_intensity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, impulsive thinkers may feel validated, increasing their natural tendency.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen impulsiveness as they might lead to hesitation.
      negative: 0.8,
      # During conflict, impulsive thinking can manifest in hasty, unconsidered reactions.
      conflict: 0.7
    },
    decision_context: %{
      # When the stakes are low, impulsiveness often increases due to perceived lower risks.
      low_stakes: 1.3,
      # In high-stakes situations, there might be a slight reduction in impulsiveness as caution increases.
      high_stakes: 0.9,
      # Routine decisions are the baseline for impulsive thinking.
      routine: 1.0,
      # New situations can spike impulsiveness due to excitement or lack of information.
      novel_situation: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impulsive_thinking,
    # Reflects a moderate to high baseline intensity for impulsive thinking
    base_strength: 70,
    description: """
    Impulsive Thinking represents a cognitive style where decisions are made rapidly, often prioritizing speed over thorough analysis.
    It influences behaviors such as quick decision-making, spontaneous communication, and at times, a lack of consideration for long-term consequences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.IntuitiveUnderstanding
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DeliberativeThinking,
      PrismaticTraits.Cognitive.MethodicalPlanning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :communication_style,
      :problem_solving,
      :emotional_reaction
    ],
    prompt_instructions: """
    Express impulsive thinking by focusing on immediate reactions and spontaneous ideas.

    Specifically:
    - Use a casual and energetic tone
    - Employ vivid and dynamic language
    - Frame thoughts from a first-person perspective to enhance immediacy
    - Emphasize emotion-driven responses
    - Approach interactions with openness and readiness for change
    """,
    state: [
      decision_making_speed: 0.75,
      spontaneity: 0.8,
      risk_taking: 0.7,
      emotional_intensity: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImpulsiveThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ImpulsiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImpulsiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces impulsive behavior, encouraging more spontaneous decisions.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        spontaneity: min(1.0, state.spontaneity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a reduction in impulsiveness as caution increases.
    %__MODULE__{
      state
      | decision_making_speed: max(0.5, state.decision_making_speed - 0.1),
        spontaneity: max(0.5, state.spontaneity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes situations promote caution and reduce impulsive reactions.
    %__MODULE__{
      state
      | risk_taking: max(0.5, state.risk_taking - 0.15),
        decision_making_speed: max(0.5, state.decision_making_speed - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :novel_situation}) do
    # New and novel situations often increase impulsiveness due to excitement or novelty.
    %__MODULE__{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.2),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImpulsiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImpulsiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_speed = Map.get(state, :decision_making_speed, 0.7)
    spontaneity = Map.get(state, :spontaneity, 0.7)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    _emotional_intensity = Map.get(state, :emotional_intensity, 0.8)

    """
    Express impulsive thinking by showcasing quick decisions and embracing spontaneity.

    Specifically:
    - Highlight rapid decision-making processes
    - Use animated and expressive language to convey spontaneity
    - Focus on the present and immediate opportunities
    - Emphasize emotional engagement and passion
    - Approach interactions with enthusiasm and adaptability
    """
  end
end
