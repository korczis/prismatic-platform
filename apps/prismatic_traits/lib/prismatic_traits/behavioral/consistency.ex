defmodule PrismaticTraits.Behavioral.Consistency do
  @moduledoc """
  Consistency trait implementation representing a steadfast and reliable behavioral pattern.

  This trait reflects a tendency toward reliability, orderliness, and predictability, influencing decision-making, communication, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait's reliability and predictability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might challenge the trait's stability, causing slight reductions in consistency.
      negative: 0.8,
      # During conflict, consistency may decrease as adaptability is tested.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance the trait's expression, as predictability is straightforward.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity may slightly reduce consistency as it challenges established patterns.
      complex: 0.9,
      # Chaotic tasks disrupt consistency, requiring more adaptability.
      chaotic: 0.7
    },
    change_frequency: %{
      # Rare changes bolster consistency by reinforcing established routines.
      seldom: 1.3,
      # Baseline
      occasional: 1.0,
      # Frequent changes can unsettle consistency, requiring adjustments.
      frequent: 0.8,
      # Constant change significantly challenges the trait's stability.
      constant: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :consistency,
    base_strength: 70,
    description: """
    The Consistency trait embodies steadfastness and reliability across various situations.
    It influences decision-making by providing a stable framework, ensuring predictable outcomes.
    In communication, this trait promotes clear, structured, and repeatable patterns.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Behavioral.Discipline
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :routine_adherence,
      :predictability,
      :communication_clarity,
      :reliability
    ],
    prompt_instructions: """
    Express the Consistency trait with clarity and reliability.

    Specifically:
    - Use a straightforward and matter-of-fact tone
    - Choose precise language that reinforces reliability
    - Maintain a consistent perspective throughout communication
    - Express emotions with moderation and control
    - Approach interactions with a focus on stability and order
    """,
    state: [
      routine_adherence: 0.85,
      predictability: 0.8,
      communication_clarity: 0.75,
      decision_making: 0.7,
      reliability: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :routine_success}) do
    # Successfully completing a routine task boosts the trait's adherence and predictability.
    %__MODULE__{
      state
      | routine_adherence: min(1.0, state.routine_adherence + 0.1),
        predictability: min(1.0, state.predictability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge consistency, reducing adherence and predictability.
    %__MODULE__{
      state
      | routine_adherence: max(0.3, state.routine_adherence - 0.15),
        predictability: max(0.4, state.predictability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test stability, slightly affecting consistency and communication clarity.
    %__MODULE__{
      state
      | reliability: max(0.5, state.reliability - 0.1),
        communication_clarity: max(0.5, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :consistent_feedback}) do
    # Receiving consistent feedback reinforces the trait's stability and decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        reliability: min(1.0, state.reliability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    routine_adherence = Map.get(state, :routine_adherence, 0.85)
    predictability = Map.get(state, :predictability, 0.8)

    """
    Your communication should embody the essence of Consistency.

    For example:
    - Maintain a clear and reliable approach in interactions
    - Reinforce predictability by adhering to established routines
    - Use precise language to ensure communication clarity
    - Approach problems with a stable and ordered mindset
    - Emphasize reliability and structured decision-making
    """
  end
end
