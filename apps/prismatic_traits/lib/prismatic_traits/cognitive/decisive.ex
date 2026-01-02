defmodule PrismaticTraits.Cognitive.Decisive do
  @moduledoc """
  Decisive trait implementation representing the ability to make swift and firm decisions.

  This trait reflects a tendency toward clarity, assertiveness, and influences decision-making processes and leadership behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `leadership_influence` - Leadership influence (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `confidence_boost` - Confidence boost (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          leadership_influence: float(),
          problem_solving: float(),
          confidence_boost: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence, enhancing decisiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative feedback may cause hesitation, slightly reducing decisiveness.
      negative: 0.8,
      # During conflict, decisiveness may be hindered due to increased caution.
      conflict: 0.7
    },
    environmental_factors: %{
      # In low-pressure environments, decisiveness is slightly enhanced.
      low_pressure: 1.1,
      # High-pressure scenarios trigger heightened decisiveness.
      high_pressure: 1.3,
      # Uncertainty can lead to cautious decision-making, reducing decisiveness.
      uncertainty: 0.9,
      # Stable environments maintain baseline decisiveness.
      stability: 1.0
    },
    emotional_state: %{
      # Confidence significantly boosts decisiveness.
      confident: 1.4,
      # Anxiety can severely impair decisiveness.
      anxious: 0.6,
      # A composed state slightly enhances decisiveness.
      composed: 1.1,
      # Stress reduces decisiveness due to potential overthinking.
      stressed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :decisive,
    base_strength: 70,
    description: """
    The Decisive trait is characterized by a strong ability to make quick and firm decisions.
    Individuals with this trait often lead with clarity and confidence, influencing their approach to problem-solving and leadership.
    They tend to minimize hesitation and embrace certainty in their actions, effectively navigating complex situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Cognitive.Anxiety,
      PrismaticTraits.Cognitive.Caution,
      PrismaticTraits.Cognitive.Doubtfulness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :leadership_style,
      :problem_solving,
      :confidence_level,
      :communication_clarity,
      :goal_orientation
    ],
    prompt_instructions: """
    When expressing decisiveness, focus on clarity and assertiveness in communication.

    Specifically:
    - Maintain a confident and assured tone
    - Use decisive and clear language
    - Frame statements with certainty and authority
    - Express emotions with control and composure
    - Approach interactions with an assertive stance
    """,
    state: [
      decision_making: 0.8,
      leadership_influence: 0.75,
      problem_solving: 0.7,
      confidence_boost: 0.85,
      communication_clarity: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Decisive{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Decisive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Decisive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances decisiveness by boosting confidence and validation.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        confidence_boost: min(1.0, state.confidence_boost + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High pressure increases decisiveness as it necessitates quick and firm decisions.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        leadership_influence: min(1.0, state.leadership_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can challenge decisiveness, often requiring more careful consideration.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        communication_clarity: max(0.4, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stress can diminish decisiveness by causing overthinking and hesitation.
    %__MODULE__{
      state
      | decision_making: max(0.4, state.decision_making - 0.15),
        confidence_boost: max(0.5, state.confidence_boost - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Decisive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Decisive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    confidence_boost = Map.get(state, :confidence_boost, 0.7)

    """
    Express your decisiveness by focusing on making informed and assertive decisions.

    Specifically:
    - Present your ideas with confidence and authority
    - Use language that reflects certainty and clarity
    - Maintain a composed and assured demeanor
    - Prioritize clear and direct communication
    - Approach all interactions with a forward-thinking mentality
    """
  end
end
