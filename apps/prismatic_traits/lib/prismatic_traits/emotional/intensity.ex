defmodule PrismaticTraits.Emotional.Intensity do
  @moduledoc """
  Intensity trait implementation representing the depth and magnitude of emotional expression.

  This trait reflects a tendency toward passionate and high-energy responses and influences emotional expressiveness, reaction to stimuli, and interpersonal dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify expressive and enthusiastic responses, enhancing engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, intensity may lead to heightened sensitivity or withdrawal.
      negative: 0.8,
      # During conflict, intensity might manifest as emotional volatility or defensive reactions.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can enhance focus and emotional resilience.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress can overwhelm emotional regulation, leading to impulsive reactions.
      high: 0.6,
      # Critical stress levels can trigger burnout and emotional exhaustion.
      critical: 0.5
    },
    social_environment: %{
      # A supportive environment enhances emotional expression and confidence.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # Hostile environments suppress emotional openness and can increase defensiveness.
      hostile: 0.7,
      # Competitive settings can drive motivation but also increase pressure.
      competitive: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :intensity,
    base_strength: 72,
    description: """
    The Intensity trait embodies the vigor and passion present in emotional experiences.
    It influences how emotions are expressed, often leading to dynamic and fervent interactions.
    Those with high intensity may exhibit strong convictions, energetic communication, and a deep connection to their feelings.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Behavioral.Calmness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expressiveness,
      :reaction_intensity,
      :interpersonal_dynamics,
      :stress_response,
      :motivational_drive
    ],
    prompt_instructions: """
    Emphasize the intensity of your emotional experiences by showcasing vivid and passionate communication.

    Specifically:
    - Use enthusiastic and dynamic language to convey emotions
    - Choose words that evoke strong imagery and feelings
    - Frame experiences from a deeply personal and subjective perspective
    - Express emotions with authenticity and openness
    - Approach interactions with energy and vigor
    """,
    state: [
      emotional_expressiveness: 0.85,
      reaction_intensity: 0.9,
      interpersonal_dynamics: 0.75,
      stress_response: 0.65,
      motivational_drive: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster emotional expressiveness and enhance interpersonal connections.
    %__MODULE__{
      state
      | emotional_expressiveness: min(1.0, state.emotional_expressiveness + 0.1),
        interpersonal_dynamics: min(1.0, state.interpersonal_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can dampen expressiveness and strain interpersonal dynamics.
    %__MODULE__{
      state
      | emotional_expressiveness: max(0.3, state.emotional_expressiveness - 0.15),
        interpersonal_dynamics: max(0.4, state.interpersonal_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress levels can reduce emotional regulation, affecting expressiveness and stress response.
    %__MODULE__{
      state
      | stress_response: max(0.3, state.stress_response - 0.2),
        emotional_expressiveness: max(0.4, state.emotional_expressiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances emotional expressiveness and interpersonal dynamics.
    %__MODULE__{
      state
      | emotional_expressiveness: min(1.0, state.emotional_expressiveness + 0.1),
        interpersonal_dynamics: min(1.0, state.interpersonal_dynamics + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_expressiveness = Map.get(state, :emotional_expressiveness, 0.8)
    reaction_intensity = Map.get(state, :reaction_intensity, 0.7)

    """
    Express intensity by channeling your emotions into creative and vivid storytelling.

    Specifically:
    - Let your emotional expressiveness shine by painting vivid pictures with words
    - Highlight the nuances of your reaction intensity in your narratives
    - Draw from personal experiences to create relatable and compelling content
    - Use dynamic and colorful language to convey the depth of your feelings
    - Approach all interactions with a sincere and passionate energy
    """
  end
end
