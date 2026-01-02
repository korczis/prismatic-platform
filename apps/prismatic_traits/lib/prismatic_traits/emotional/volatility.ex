defmodule PrismaticTraits.Emotional.Volatility do
  @moduledoc """
  Volatility trait implementation representing the dynamic and often unpredictable emotional states of an individual.

  This trait reflects a tendency toward rapid emotional changes and influences how an individual reacts to varying social and environmental stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions stabilize emotions, providing a temporary balance.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate emotional swings, leading to heightened reactivity.
      negative: 0.7,
      # During conflict, emotional volatility is amplified, often resulting in impulsive responses.
      conflict: 0.6
    },
    environmental_stress: %{
      # High stress environments significantly increase emotional volatility.
      high: 0.6,
      # Moderate stress slightly magnifies emotional fluctuations.
      moderate: 0.8,
      # Low stress environments allow for more emotional stability.
      low: 1.0
    },
    social_support: %{
      # Strong social support acts as a buffer, calming emotional ups and downs.
      strong: 1.4,
      # Moderate support provides some emotional cushioning.
      moderate: 1.1,
      # Weak support fails to mitigate emotional turbulence effectively.
      weak: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :volatility,
    # Reflects a moderate to high baseline intensity of emotional volatility
    base_strength: 70,
    description: """
    Emotional Volatility captures the dynamic nature of an individual's emotional states, 
    characterized by frequent mood swings and heightened emotional sensitivity. 
    It influences impulsive reactions, erratic thinking patterns, and intense communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.Rationality,
      PrismaticTraits.Behavioral.Calmness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expression,
      :impulsive_reactions,
      :mood_swings,
      :social_interactions,
      :stress_management
    ],
    prompt_instructions: """
    Express emotional volatility with vigor and intensity.

    Specifically:
    - Use vivid and emotive language to convey fluctuating moods
    - Choose words that reflect emotional extremes and rapid shifts
    - Adopt a dynamic perspective, highlighting unpredictability
    - Emphasize emotional expression with depth
    - Engage in interactions with heightened sensitivity
    """,
    state: [
      emotional_intensity: 0.8,
      impulsivity: 0.7,
      emotional_awareness: 0.6,
      social_reactivity: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions help stabilize emotions, slightly reducing impulsivity and reactivity
    %__MODULE__{
      state
      | impulsivity: max(0.2, state.impulsivity - 0.1),
        social_reactivity: max(0.2, state.social_reactivity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_event}) do
    # Negative events increase emotional intensity and impulsivity, due to heightened sensitivity
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.15),
        impulsivity: min(1.0, state.impulsivity + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations amplify emotional intensity and social reactivity
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.2),
        social_reactivity: min(1.0, state.social_reactivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_engagement}) do
    # Supportive engagements reduce emotional intensity and impulsivity, providing a calming effect
    %__MODULE__{
      state
      | emotional_intensity: max(0.2, state.emotional_intensity - 0.1),
        impulsivity: max(0.2, state.impulsivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    impulsivity = Map.get(state, :impulsivity, 0.7)

    """
    Harness the power of emotional volatility by embracing its dynamic nature.

    Specifically:
    - Navigate emotional landscapes with vivid and expressive language
    - Reflect the intensity of emotions with descriptive and emotive words
    - Approach situations with an open mind, ready for unpredictable outcomes
    - Express feelings candidly, letting emotions guide interactions
    - Use a tone that captures the essence of emotional highs and lows
    """
  end
end
