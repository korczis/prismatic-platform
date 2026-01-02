defmodule PrismaticTraits.Emotional.Volatile do
  @moduledoc """
  Volatile trait implementation representing an intense emotional dynamism and unpredictability.

  This trait reflects a tendency toward heightened emotional reactions and influences rapid shifts in mood and interpersonal dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can amplify the emotional response and create a heightened sense of elation or enthusiasm.
      positive: 1.2,
      # Baseline represents a stable emotional response with little deviation from the norm.
      neutral: 1.0,
      # Negative interactions tend to destabilize emotions, leading to potential agitation or anxiety.
      negative: 0.8,
      # Conflict scenarios can trigger strong emotional responses, often manifesting as anger or frustration.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances emotional resilience and stability.
      supportive: 1.3,
      # Baseline where the environment neither supports nor undermines emotional stability.
      indifferent: 1.0,
      # Hostile environments can significantly destabilize emotions, causing volatility.
      hostile: 0.6,
      # Competitive settings may trigger stress and affect emotional regulation.
      competitive: 0.75
    },
    stress_level: %{
      # Low stress promotes balanced emotional expression and stability.
      low: 1.1,
      # Moderate stress may cause slight emotional fluctuations.
      moderate: 0.9,
      # High stress often exacerbates emotional volatility and reactivity.
      high: 0.7,
      # Overwhelming stress can lead to emotional breakdowns and heightened volatility.
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :volatile,
    base_strength: 70,
    description: """
    The Volatile trait encapsulates a dynamic and often unpredictable emotional landscape. 
    Individuals with this trait may experience rapid mood swings and intense emotional reactions. 
    This trait influences behaviors such as impulsive decision-making, passionate communication, and fluctuating social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Behavioral.Spontaneous
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Stable,
      PrismaticTraits.Cognitive.MethodicalThinking,
      PrismaticTraits.Behavioral.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :interpersonal_dynamics,
      :decision_making,
      :stress_handling,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express the volatile trait by reflecting intense emotional dynamism and unpredictability.

    Specifically:
    - Adopt a passionate and expressive tone
    - Use vivid and emotionally charged language
    - Frame narratives from a first-person perspective with emotional depth
    - Highlight emotional highs and lows vividly
    - Approach interactions with an openness to emotional expression and change
    """,
    state: [
      emotional_intensity: 0.8,
      mood_stability: 0.4,
      responsiveness: 0.9,
      impulsiveness: 0.7,
      stress_adaptability: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can heighten emotional responsiveness and increase mood stability.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        mood_stability: min(1.0, state.mood_stability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations typically reduce mood stability and increase impulsiveness due to stress.
    %__MODULE__{
      state
      | mood_stability: max(0.2, state.mood_stability - 0.2),
        impulsiveness: min(1.0, state.impulsiveness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_event}) do
    # High stress events can lower stress adaptability and increase emotional intensity.
    %__MODULE__{
      state
      | stress_adaptability: max(0.2, state.stress_adaptability - 0.2),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance mood stability and stress adaptability.
    %__MODULE__{
      state
      | mood_stability: min(1.0, state.mood_stability + 0.3),
        stress_adaptability: min(1.0, state.stress_adaptability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    mood_stability = Map.get(state, :mood_stability, 0.4)
    responsiveness = Map.get(state, :responsiveness, 0.9)
    _impulsiveness = Map.get(state, :impulsiveness, 0.7)

    """
    Express emotional volatility through vivid and dynamic expression.

    Specifically:
    - Emphasize the depth of your emotional intensity, highlighting both highs and lows
    - Use emotionally evocative language to capture your responsiveness to stimuli
    - Reflect on how your fluctuating mood stability affects your interactions and decisions
    - Allow the narrative to flow with the natural ebb and flow of emotional tides
    """
  end
end
