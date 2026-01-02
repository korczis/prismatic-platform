defmodule PrismaticTraits.Cognitive.ImpulsiveAction do
  @moduledoc """
  Impulsive_action trait implementation representing an innate tendency to act on spontaneous urges and desires.

  This trait reflects a tendency toward rapid decision-making without extensive deliberation and influences behaviors such as risk-taking, quick emotional responses, and a preference for immediate gratification.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `quick_decision_making` - Quick decision making (0.0 to 1.0)
  - `emotional_intensity` - Emotional intensity (0.0 to 1.0)
  - `spontaneity` - Spontaneity (0.0 to 1.0)
  - `risk_tolerance` - Risk tolerance (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          quick_decision_making: float(),
          emotional_intensity: float(),
          spontaneity: float(),
          risk_tolerance: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and spur impulsive decisions.
      positive: 1.2,
      # Baseline where impulsivity is stable.
      neutral: 1.0,
      # Negative interactions may slightly dampen impulsive actions.
      negative: 0.8,
      # Conflict situations can suppress impulsivity as caution increases.
      conflict: 0.7
    },
    decision_environment: %{
      # High-pressure situations heighten impulsive responses.
      high_pressure: 1.3,
      # Standard response rate.
      low_pressure: 1.0,
      # Ambiguity can enhance impulsive actions due to lack of clarity.
      ambiguous: 1.1,
      # Structured environments may reduce impulsiveness by providing clarity.
      structured: 0.9
    },
    emotional_state: %{
      # Excitement significantly boosts impulsive action.
      excited: 1.4,
      # Calmness maintains baseline impulsivity.
      calm: 1.0,
      # Anxiety slightly reduces impulsivity due to heightened caution.
      anxious: 0.9,
      # Frustration can reduce impulsivity as individuals become more deliberate.
      frustrated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impulsive_action,
    # Represents a strong inclination toward impulsivity.
    base_strength: 70,
    description: """
    Impulsive_action embodies a cognitive style characterized by rapid decision-making and a preference for immediate outcomes. This trait influences behaviors such as spontaneous risk-taking, quick emotional reactions, and a tendency to prioritize short-term rewards over long-term planning. Individuals with this trait often exhibit a dynamic and energetic communication style, favoring direct and unfiltered expression.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Adaptability,
      PrismaticTraits.Cognitive.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :emotional_response,
      :communication_style,
      :goal_orientation
    ],
    prompt_instructions: """
    Express the impulsive_action trait with vibrancy and immediacy.

    Specifically:
    - Use an energetic and spontaneous tone.
    - Choose words that convey urgency and directness.
    - Frame perspectives as immediate and action-oriented.
    - Display emotional intensity and rawness.
    - Approach interactions with boldness and a sense of curiosity.
    """,
    state: [
      quick_decision_making: 0.75,
      emotional_intensity: 0.8,
      spontaneity: 0.85,
      risk_tolerance: 0.7
    ]

  @impl true
@doc """
Handles the surprise_scenario event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImpulsiveAction{}
    iex> event = %{type: :surprise_scenario}
    iex> updated_state = PrismaticTraits.Cognitive.ImpulsiveAction.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImpulsiveAction)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :surprise_scenario}) do

    # A surprise scenario heightens impulsivity, leading to quicker decisions and heightened emotional response.
    %__MODULE__{
      state
      | quick_decision_making: min(1.0, state.quick_decision_making + 0.1),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks lower impulsivity as predictability allows for more deliberate actions.
    %__MODULE__{
      state
      | quick_decision_making: max(0.2, state.quick_decision_making - 0.15),
        spontaneity: max(0.2, state.spontaneity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions increase impulsivity due to the perceived need for quick action.
    %__MODULE__{
      state
      | risk_tolerance: min(1.0, state.risk_tolerance + 0.2),
        spontaneity: min(1.0, state.spontaneity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_trigger}) do
    # Emotional triggers amplify impulsive actions, especially if tied to excitement or anger.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.25),
        risk_tolerance: min(1.0, state.risk_tolerance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImpulsiveAction.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImpulsiveAction.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    quick_decision_making = Map.get(state, :quick_decision_making, 0.75)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    _spontaneity = Map.get(state, :spontaneity, 0.85)
    _risk_tolerance = Map.get(state, :risk_tolerance, 0.7)

    """
    Impulsive_action should be expressed with an emphasis on dynamic and immediate responses.

    Specifically:
    - Emphasize quick decision-making processes, reflecting the current state value of #{quick_decision_making}.
    - Convey emotional intensity vividly, highlighting the state level of #{emotional_intensity}.
    - Focus on expressing thoughts and actions in a direct and unfiltered manner.
    - Encourage bold and adventurous language that captures the essence of impulsivity.
    - Approach discussions with a lively and enthusiastic demeanor.
    """
  end
end
