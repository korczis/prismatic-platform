defmodule PrismaticTraits.Cognitive.Stability do
  @moduledoc """
  Stability trait implementation representing a consistent and balanced cognitive demeanor.

  This trait reflects a tendency toward maintaining equilibrium in thought processes and influences decision-making, emotional regulation, and stress management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `focus_and_attention` - Focus and attention (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          emotional_regulation: float(),
          stress_management: float(),
          problem_solving: float(),
          focus_and_attention: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases stability as positive interactions reinforce a sense of balance
      positive: 1.2,
      # Baseline for stability, maintaining current levels
      neutral: 1.0,
      # Reduces stability as negative interactions challenge equilibrium
      negative: 0.8,
      # Further reduces stability, as conflicts disrupt cognitive balance
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress enhances stability by allowing for calm and composed thinking
      low: 1.1,
      # Baseline, moderate stress maintains current stability levels
      moderate: 1.0,
      # High stress diminishes stability, increasing cognitive tension
      high: 0.7,
      # Extreme stress significantly disrupts stability
      extreme: 0.5
    },
    routine_disruption: %{
      # Minimal disruption supports stability by maintaining predictability
      minimal: 1.2,
      # Baseline, some disruption is manageable
      some: 1.0,
      # Considerable disruption challenges stability as it breaks routine
      considerable: 0.8,
      # Total disruption heavily impacts stability, requiring adaptation
      total: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :stability,
    base_strength: 70,
    description: """
    Cognitive stability represents a steadfast and resilient mental state that supports consistent decision-making and emotional regulation.
    It influences how individuals approach problems calmly, manage stress effectively, and maintain composure in fluctuating situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Emotional.Composure
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Cognitive.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_regulation,
      :stress_management,
      :problem_solving,
      :focus_and_attention
    ],
    prompt_instructions: """
    Express cognitive stability with a calm and deliberate tone.

    Specifically:
    - Use measured and precise language
    - Frame situations with a balanced and objective perspective
    - Express emotions with restraint and control
    - Approach interactions with a steady and composed demeanor
    """,
    state: [
      decision_making: 0.8,
      emotional_regulation: 0.75,
      stress_management: 0.7,
      problem_solving: 0.85,
      focus_and_attention: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Stability{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Stability.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Stability)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces stability, enhancing decision-making and emotional regulation
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress challenges stability, reducing problem-solving and stress management abilities
    %__MODULE__{
      state
      | problem_solving: max(0.5, state.problem_solving - 0.2),
        stress_management: max(0.5, state.stress_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_change}) do
    # Routine changes can disrupt stability, particularly affecting focus and attention
    %__MODULE__{
      state
      | focus_and_attention: max(0.6, state.focus_and_attention - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can significantly challenge stability, affecting emotional regulation and decision-making
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.2),
        decision_making: max(0.6, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Stability.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Stability.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)

    """
    Express cognitive stability by maintaining a balanced approach in communication and interactions.

    Specifically:
    - Make decisions with confidence and clarity, reflecting an ability to weigh options effectively
    - Regulate emotions by staying composed even in challenging circumstances
    - Approach discussions with a calm and objective tone
    - Use language that reflects precision and thoughtfulness
    - Engage with others in a manner that promotes harmony and understanding
    """
  end
end
