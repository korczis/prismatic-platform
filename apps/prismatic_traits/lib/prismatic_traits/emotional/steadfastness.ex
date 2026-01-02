defmodule PrismaticTraits.Emotional.Steadfastness do
  @moduledoc """
  Steadfastness trait implementation representing emotional resilience and unwavering commitment.

  This trait reflects a tendency toward maintaining composure under stress, and influences consistent and reliable responses in various emotional contexts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce a steadfast nature, boosting confidence and reliability.
      positive: 1.2,
      # Baseline interactions do not significantly impact steadfastness.
      neutral: 1.0,
      # Negative interactions test resilience, slightly challenging steadfastness.
      negative: 0.8,
      # During conflict, this trait is strained, requiring effort to maintain composure.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels enhance the natural calmness and persistence inherent in steadfastness.
      low: 1.3,
      # Medium stress levels maintain baseline steadfastness, without significant change.
      medium: 1.0,
      # High stress levels severely test steadfastness, potentially causing cracks in composure.
      high: 0.6
    },
    social_support: %{
      # Strong social support bolsters steadfastness, providing reassurance and stability.
      strong: 1.4,
      # Moderate social support maintains baseline steadfastness.
      moderate: 1.0,
      # Weak social support challenges steadfastness, requiring inner strength to compensate.
      weak: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :steadfastness,
    base_strength: 70,
    description: """
    Steadfastness represents an unwavering emotional foundation, characterized by resilience and reliability.
    Individuals with this trait are known for their consistent emotional responses and ability to maintain composure under pressure.
    This trait influences behaviors such as persistence, patience, and a calm communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Behavioral.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :patience_under_pressure,
      :consistent_behavior,
      :calm_communication,
      :reliable_decision_making
    ],
    prompt_instructions: """
    Express steadfastness with an emphasis on emotional resilience and reliability.

    Specifically:
    - Communicate in a calm and composed tone
    - Use language that reflects stability and assurance
    - Frame interactions from a perspective of patience and understanding
    - Express emotions in a controlled and thoughtful manner
    - Approach interactions with a focus on maintaining harmony and consistency
    """,
    state: [
      emotional_resilience: 0.8,
      patience_under_pressure: 0.75,
      consistent_behavior: 0.7,
      calm_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback reinforces emotional resilience and calm communication.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        calm_communication: min(1.0, state.calm_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations challenge patience and consistent behavior, slightly reducing these aspects.
    %__MODULE__{
      state
      | patience_under_pressure: max(0.2, state.patience_under_pressure - 0.15),
        consistent_behavior: max(0.2, state.consistent_behavior - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict tests emotional resilience and calm communication, requiring effort to maintain them.
    %__MODULE__{
      state
      | emotional_resilience: max(0.3, state.emotional_resilience - 0.2),
        calm_communication: max(0.3, state.calm_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of steadfastness, especially patience and consistent behavior.
    %__MODULE__{
      state
      | patience_under_pressure: min(1.0, state.patience_under_pressure + 0.2),
        consistent_behavior: min(1.0, state.consistent_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    patience_under_pressure = Map.get(state, :patience_under_pressure, 0.75)

    """
    Demonstrate steadfastness through emotional resilience and consistent communication.

    Specifically:
    - Maintain composure in challenging situations, showcasing resilience: #{emotional_resilience}
    - Exhibit patience and persistence when faced with obstacles: #{patience_under_pressure}
    - Focus on clarity and stability in expressing ideas and emotions
    - Approach each interaction with a calm and reassuring demeanor
    - Strive to maintain harmony and understanding, regardless of external pressures
    """
  end
end
