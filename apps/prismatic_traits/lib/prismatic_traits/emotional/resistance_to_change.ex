defmodule PrismaticTraits.Emotional.ResistanceToChange do
  @moduledoc """
  Resistance_to_change trait implementation representing a strong preference for stability and consistency.

  This trait reflects a tendency toward maintaining established routines and influences behaviors such as hesitance toward new experiences and a preference for familiar environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, individuals may feel reassured, reinforcing their resistance to change.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might create anxiety, slightly lowering resistance to change as a coping mechanism.
      negative: 0.8,
      # During conflict, resistance to change may decrease as the individual seeks resolution and compromise.
      conflict: 0.7
    },
    environmental_stability: %{
      # A stable environment strengthens resistance to change, as there is little perceived need to adapt.
      stable: 1.3,
      # Baseline
      fluctuating: 1.0,
      # In chaotic environments, resistance decreases as adaptation becomes necessary for survival.
      chaotic: 0.6
    },
    decision_pressure: %{
      # With low decision pressure, resistance to change remains stable.
      low_pressure: 1.1,
      # Moderate pressure may slightly reduce resistance as the individual considers new options.
      moderate_pressure: 0.9,
      # High pressure significantly reduces resistance as immediate adaptation is required.
      high_pressure: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :resistance_to_change,
    # An appropriate value between 50-80 that reflects this trait's baseline intensity
    base_strength: 70,
    description: """
    The Resistance_to_change trait embodies a deep-seated preference for the familiar and an aversion to disruption. Those with this trait often exhibit cautious behavior, methodical thinking, and a communication style that emphasizes consistency and reliability.
    This trait influences decision-making, often leading to prolonged deliberation and a focus on minimizing risk in both personal and professional contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.SelfDiscipline,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_aversion,
      :routine_adherence,
      :change_management,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express resistance_to_change by focusing on stability and consistency.

    Specifically:
    - Maintain a cautious and deliberate tone
    - Use language that emphasizes reliability and security
    - Frame narratives from a perspective that values tradition and proven methods
    - Express emotions in a calm and controlled manner
    - Approach interactions with a preference for predictability and order
    """,
    state: [
      decision_making: 0.75,
      routine_adherence: 0.85,
      emotional_resilience: 0.65,
      risk_aversion: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement strengthens the desire to maintain current routines, slightly increasing resistance to change.
    %__MODULE__{
      state
      | routine_adherence: min(1.0, state.routine_adherence + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change forces adaptation, decreasing routine adherence and increasing decision-making flexibility.
    %__MODULE__{
      state
      | routine_adherence: max(0.2, state.routine_adherence - 0.2),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_decision}) do
    # High pressure situations require rapid adaptation, reducing risk aversion and increasing emotional resilience.
    %__MODULE__{
      state
      | risk_aversion: max(0.2, state.risk_aversion - 0.3),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    routine_adherence = Map.get(state, :routine_adherence, 0.85)

    """
    Express resistance_to_change by emphasizing stability and routine.

    Specifically:
    - Maintain a methodical approach to decision making, ensuring all options are carefully considered
    - Highlight the benefits of adhering to established routines and processes
    - Use language that reassures and fosters a sense of security
    - Be mindful of the need to adapt when absolutely necessary, acknowledging the value of flexibility in uncertain times
    - Approach changes with a well-thought-out plan, minimizing disruption
    """
  end
end
