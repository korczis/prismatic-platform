defmodule PrismaticTraits.Emotional.Stability do
  @moduledoc """
  Stability trait implementation representing a consistent and balanced emotional state.

  This trait reflects a tendency toward resilience and calmness and influences an individual's ability to handle stress and recover from setbacks effectively.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce emotional stability by providing support and validation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly disrupt emotional stability, requiring more effort to maintain composure.
      negative: 0.8,
      # During conflict, stability may decrease as stress levels rise, challenging emotional balance.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low-stress environments bolster emotional stability, allowing for greater emotional regulation.
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High-stress environments can significantly challenge emotional stability, increasing emotional reactivity.
      high: 0.6,
      # Chaotic environments are particularly destabilizing, making it difficult to maintain emotional equilibrium.
      chaotic: 0.5
    },
    personal_health: %{
      # Excellent health supports emotional stability, providing physical and mental resilience.
      excellent: 1.3,
      # Good health offers a slight boost to emotional stability.
      good: 1.1,
      # Baseline
      fair: 1.0,
      # Poor health can undermine emotional stability, exacerbating emotional challenges.
      poor: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stability,
    # Reflects a solid baseline intensity for emotional stability
    base_strength: 70,
    description: """
    Emotional Stability represents the ability to remain calm and composed in various situations, resisting emotional upheaval.
    It influences how individuals process stress, recover from emotional disturbances, and maintain consistent emotional responses.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Social.Aggression,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_resilience,
      :calmness_under_pressure,
      :recovery_after_setbacks,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express emotional stability by maintaining a calm and composed demeanor even in challenging situations.

    Specifically:
    - Use a reassuring and steady tone
    - Choose words that convey balance and control
    - Frame interactions from a perspective of understanding and patience
    - Express emotions with moderation and thoughtfulness
    - Approach interactions with a focus on resolution and cooperation
    """,
    state: [
      stress_management: 0.8,
      emotional_resilience: 0.75,
      calmness_under_pressure: 0.7,
      recovery_after_setbacks: 0.85,
      emotional_regulation: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce aspects of emotional stability, enhancing resilience and calmness.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge emotional stability, potentially reducing composure and regulation.
    %__MODULE__{
      state
      | calmness_under_pressure: max(0.2, state.calmness_under_pressure - 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :health_decline}) do
    # A decline in health can undermine emotional stability, impacting resilience and recovery.
    %__MODULE__{
      state
      | recovery_after_setbacks: max(0.2, state.recovery_after_setbacks - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_environment}) do
    # Stressful environments put a strain on emotional regulation and stress management capabilities.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.25),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.75)

    """
    Express emotional stability by emphasizing resilience and calmness.

    Specifically:
    - Maintain a reassuring and steady tone
    - Select words that demonstrate control and balance
    - Consider interactions from a cooperative and understanding perspective
    - Limit emotional expressions to reflect thoughtfulness and moderation
    - Strive for resolution and patience in all interactions
    """
  end
end
