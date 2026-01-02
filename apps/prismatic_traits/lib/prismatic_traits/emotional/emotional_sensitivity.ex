defmodule PrismaticTraits.Emotional.EmotionalSensitivity do
  @moduledoc """
  Emotional_sensitivity trait implementation representing heightened awareness and responsiveness to emotional stimuli.

  This trait reflects a tendency toward high empathy, perceptiveness, and emotional resonance, influencing behaviors such as compassion, deep emotional connections, and sensitivity to others' needs.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathy and emotional connection.
      positive: 1.3,
      # Baseline response to emotionally neutral situations.
      neutral: 1.0,
      # Tendency to absorb negative emotions, leading to a slight decrease.
      negative: 0.9,
      # In conflict, may become overwhelmed by the emotional intensity.
      conflict: 0.7
    },
    social_environment: %{
      # Flourishes in environments that encourage emotional expression.
      supportive: 1.25,
      # Slight decrease in sensitivity due to lack of engagement.
      indifferent: 0.95,
      # Significantly affected by hostile environments, leading to withdrawal.
      hostile: 0.75,
      # Boosts sensitivity due to enhanced group harmony.
      cooperative: 1.1
    },
    emotional_context: %{
      # Joyful contexts amplify emotional sensitivity and empathy.
      joyful: 1.4,
      # Stressful situations may dampen sensitivity to avoid overwhelm.
      stressful: 0.85,
      # Calm environments promote increased emotional receptivity.
      serene: 1.2,
      # Chaotic contexts can lead to emotional dissonance.
      chaotic: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :emotional_sensitivity,
    # Reflects a prominent baseline intensity for emotional sensitivity
    base_strength: 70,
    description: """
    Emotional_sensitivity embodies a profound awareness and understanding of one's own and others' emotions. It is characterized by heightened empathy, perceptiveness, and a strong emotional resonance.

    This trait influences behaviors such as active listening, nurturing communication styles, and a tendency to prioritize emotional well-being in interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Communication,
      PrismaticTraits.Emotional.Introspection
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy,
      :emotional_resonance,
      :perceptiveness,
      :compassionate_communication,
      :emotional_regulation,
      :social_bonding
    ],
    prompt_instructions: """
    Express emotional_sensitivity by showcasing a deep understanding of emotional nuances and fostering connections.

    Specifically:
    - Adopt a compassionate tone that reflects empathy and understanding
    - Use language that validates emotions and encourages open expression
    - Frame interactions to prioritize emotional well-being
    - Express emotions vividly, allowing for vulnerability and authenticity
    - Approach interactions with sensitivity, aiming to build trust and rapport
    """,
    state: [
      empathy: 0.85,
      emotional_resonance: 0.8,
      perceptiveness: 0.75,
      emotional_regulation: 0.7,
      social_bonding: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the trait's empathy and emotional resonance.
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may overwhelm emotional sensitivity, decreasing empathy and bonding.
    %__MODULE__{
      state
      | empathy: max(0.5, state.empathy - 0.15),
        social_bonding: max(0.5, state.social_bonding - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments increase emotional sensitivity and social bonding.
    %__MODULE__{
      state
      | social_bonding: min(1.0, state.social_bonding + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_event}) do
    # Stressful events require emotional regulation, slightly decreasing sensitivity.
    %__MODULE__{
      state
      | emotional_regulation: max(0.6, state.emotional_regulation - 0.1),
        perceptiveness: max(0.6, state.perceptiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathy = Map.get(state, :empathy, 0.85)
    _emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    social_bonding = Map.get(state, :social_bonding, 0.9)

    """
    Express emotional_sensitivity by creating an environment where emotions are respected and valued.

    Specifically:
    - With empathy at #{empathy}, focus on understanding others' perspectives deeply
    - Maintain emotional balance with an emotional_regulation level of #{emotional_regulation}
    - Foster strong connections as indicated by your social_bonding of #{social_bonding}
    - Encourage open communication and validate emotional experiences
    - Be mindful of emotional dynamics and adapt to create a supportive atmosphere
    """
  end
end
