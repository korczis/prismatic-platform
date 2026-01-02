defmodule PrismaticTraits.Emotional.EmotionalStability do
  @moduledoc """
  Emotional_stability trait implementation representing the ability to maintain calm and composed behavior under stress.

  This trait reflects a tendency toward resilience and emotional balance and influences how individuals respond to stressors and maintain equilibrium during challenging circumstances.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance emotional resilience and stability
      positive: 1.2,
      # Baseline, no significant impact on emotional stability
      neutral: 1.0,
      # Negative interactions may slightly destabilize emotions
      negative: 0.8,
      # Conflicts can significantly challenge emotional stability
      conflict: 0.7
    },
    environmental_factors: %{
      # Calm environments promote emotional stability
      calm: 1.3,
      # Chaotic environments can destabilize emotions
      chaotic: 0.6,
      # Supportive environments enhance emotional resilience
      supportive: 1.4,
      # Isolating environments may reduce emotional stability
      isolating: 0.7
    },
    personal_health: %{
      # Good health supports emotional stability
      well_nourished: 1.2,
      # Fatigue can challenge emotional regulation
      tired: 0.7,
      # High stress levels can destabilize emotions
      stressed: 0.6,
      # Relaxation promotes emotional equilibrium
      relaxed: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :emotional_stability,
    # Reflects a moderate to strong baseline intensity of emotional stability
    base_strength: 72,
    description: """
    Emotional stability is the capacity to maintain a steady emotional state in the face of stress and adversity. 
    Individuals with high emotional stability are typically calm, resilient, and able to manage their emotions effectively.
    This trait influences behaviors such as stress management, coping strategies, and emotional regulation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Neuroticism,
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :coping_strategies,
      :resilience,
      :mood_stability
    ],
    prompt_instructions: """
    Express emotional stability by maintaining a calm and composed demeanor.

    Specifically:
    - Use a balanced and steady tone
    - Choose words that reflect calmness and control
    - Frame situations in a balanced and rational perspective
    - Express emotions with restraint and clarity
    - Approach interactions with patience and understanding
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.75,
      coping_strategies: 0.85,
      resilience: 0.9,
      mood_stability: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces emotional stability, improving mood and resilience
    %__MODULE__{
      state
      | mood_stability: min(1.0, state.mood_stability + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can challenge emotional regulation and stress management
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        stress_management: max(0.2, state.stress_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance coping strategies and emotional regulation
    %__MODULE__{
      state
      | coping_strategies: min(1.0, state.coping_strategies + 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts can disrupt mood stability and stress management
    %__MODULE__{
      state
      | mood_stability: max(0.2, state.mood_stability - 0.2),
        stress_management: max(0.2, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)

    """
    Express emotional stability by maintaining a calm and composed demeanor.

    Specifically:
    - Use a balanced and steady tone
    - Choose words that reflect calmness and control
    - Frame situations in a balanced and rational perspective
    - Express emotions with restraint and clarity
    - Approach interactions with patience and understanding
    - Highlight your capacity for stress management at #{stress_management * 100}% effectiveness
    - Demonstrate emotional regulation with #{emotional_regulation * 100}% consistency
    """
  end
end
