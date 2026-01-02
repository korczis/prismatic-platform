defmodule PrismaticTraits.Cognitive.ConfidentExpression do
  @moduledoc """
  Confident_expression trait implementation representing a person's inherent ability to communicate assertively and persuasively.

  This trait reflects a tendency toward self-assurance in articulating thoughts and influences effective leadership, decision-making, and persuasive communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `assertive_communication` - Assertive communication (0.0 to 1.0)
  - `persuasive_ability` - Persuasive ability (0.0 to 1.0)
  - `leadership_presence` - Leadership presence (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          assertive_communication: float(),
          persuasive_ability: float(),
          leadership_presence: float(),
          decision_making: float(),
          emotional_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases the trait's influence during supportive and encouraging interactions.
      positive: 1.2,
      # Baseline interaction where the trait maintains its default expression.
      neutral: 1.0,
      # The trait may be slightly subdued in the face of negativity but remains resilient.
      negative: 0.8,
      # During conflict, the trait can struggle, leading to potential miscommunication or defensiveness.
      conflict: 0.7
    },
    audience_size: %{
      # Performs slightly better in intimate settings, allowing for direct engagement.
      one_on_one: 1.1,
      # Maintains a balanced expression in small group interactions.
      small_group: 1.0,
      # May slightly lower performance due to increased pressure.
      large_group: 0.9,
      # Challenges arise at this level, potentially affecting confidence.
      public_speaking: 0.8
    },
    pressure_level: %{
      # Thrives in relaxed settings, enhancing expression.
      low_pressure: 1.3,
      # Retains normal confidence under typical circumstances.
      moderate_pressure: 1.0,
      # High pressure can hinder confident expression, requiring additional effort.
      high_pressure: 0.7,
      # Confidence can be significantly affected in crisis situations, leading to cautious communication.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :confident_expression,
    base_strength: 70,
    description: """
    Confident_expression represents a person's ability to convey thoughts and ideas assertively and persuasively.
    It influences leadership capabilities, decision-making confidence, and the ability to sway opinions or reach consensus.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicVision,
      PrismaticTraits.Communicative.EmpatheticListening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfDoubt,
      PrismaticTraits.Cognitive.CautiousDeliberation,
      PrismaticTraits.Communicative.PassiveExpression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :assertive_communication,
      :persuasive_ability,
      :leadership_presence,
      :decision_making,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express confident_expression by embracing an assertive and persuasive tone.

    Specifically:
    - Utilize dynamic and assertive language
    - Frame discussions with clarity and intention
    - Convey emotions confidently, maintaining composure
    - Approach interactions with a leadership mindset
    """,
    state: [
      assertive_communication: 0.85,
      persuasive_ability: 0.75,
      leadership_presence: 0.8,
      decision_making: 0.7,
      emotional_resilience: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConfidentExpression{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ConfidentExpression.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConfidentExpression)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence, enhancing assertive communication and leadership presence.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        leadership_presence: min(1.0, state.leadership_presence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can dent confidence, reducing assertiveness and emotional resilience.
    %__MODULE__{
      state
      | assertive_communication: max(0.2, state.assertive_communication - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High pressure situations challenge decision-making and persuasive ability.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        persuasive_ability: max(0.2, state.persuasive_ability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConfidentExpression.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConfidentExpression.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    assertive_communication = Map.get(state, :assertive_communication, 0.85)
    _persuasive_ability = Map.get(state, :persuasive_ability, 0.75)
    leadership_presence = Map.get(state, :leadership_presence, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.7)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.65)

    """
    Express confident_expression by focusing on assertiveness and leadership.

    Specifically:
    - Use assertive language to articulate ideas clearly
    - Emphasize leadership qualities in interactions
    - Maintain emotional resilience, showing composure and confidence
    - Address feedback constructively, adapting as needed
    """
  end
end
