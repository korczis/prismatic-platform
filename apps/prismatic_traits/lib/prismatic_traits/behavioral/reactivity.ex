defmodule PrismaticTraits.Behavioral.Reactivity do
  @moduledoc """
  Reactivity trait implementation representing the dynamic and adaptive nature of individuals in response to environmental and social stimuli.

  This trait reflects a tendency toward heightened awareness and sensitivity to changes and influences rapid adjustments in behavior and emotional responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance responsiveness and emotional engagement
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause withdrawal or defensive responses
      negative: 0.75,
      # Conflict situations decrease openness and increase stress responses
      conflict: 0.6
    },
    environmental_stimuli: %{
      # Calm environments enhance focus and thoughtful reactions
      calm: 1.2,
      # Chaotic environments may overwhelm and lead to impulsive reactions
      chaotic: 0.7,
      # Predictable settings increase confidence and proactive behavior
      predictable: 1.1,
      # Unpredictability can lead to anxiety and cautious behavior
      unpredictable: 0.8
    },
    social_dynamics: %{
      # Supportive dynamics encourage openness and collaborative behavior
      supportive: 1.4,
      # Competitive dynamics can lead to cautious and strategic behavior
      competitive: 0.9,
      # Isolation may reduce reactivity and increase introspection
      isolated: 0.7,
      # Interactive settings stimulate engagement and adaptive responses
      interactive: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :reactivity,
    base_strength: 72,
    description: """
    The Reactivity trait embodies an individual's propensity to be attuned and responsive to their surroundings. 
    It influences behaviors such as adaptability to new situations, emotional expressiveness, and the speed of response to external stimuli.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Behavioral.Curiosity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expressiveness,
      :adaptability,
      :situational_awareness,
      :stress_response,
      :communication_style
    ],
    prompt_instructions: """
    Express reactivity through vivid and dynamic language that captures the essence of change and responsiveness.

    Specifically:
    - Use an enthusiastic and energetic tone
    - Choose words that convey movement and transformation
    - Frame your perspective to highlight adaptability and sensitivity
    - Express emotions vividly, reflecting the highs and lows of experiences
    - Approach interactions with an open and engaging manner
    """,
    state: [
      emotional_expressiveness: 0.8,
      adaptability: 0.75,
      situational_awareness: 0.85,
      stress_response: 0.65,
      communication_style: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances emotional expressiveness and adaptability due to increased confidence and validation
    %__MODULE__{
      state
      | emotional_expressiveness: min(1.0, state.emotional_expressiveness + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease emotional expressiveness and adaptability as it may cause self-doubt or withdrawal
    %__MODULE__{
      state
      | emotional_expressiveness: max(0.2, state.emotional_expressiveness - 0.15),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge situational awareness and stress response, requiring quick adaptation
    %__MODULE__{
      state
      | situational_awareness: max(0.2, state.situational_awareness - 0.1),
        stress_response: min(1.0, state.stress_response + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts communication style and adaptability due to enhanced comfort and security
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.2),
        adaptability: min(1.0, state.adaptability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_expressiveness = Map.get(state, :emotional_expressiveness, 0.7)
    adaptability = Map.get(state, :adaptability, 0.7)

    """
    Express reactivity by embracing the fluidity of experiences and the dynamic nature of change.

    Specifically:
    - Highlight your emotional expressiveness through vivid descriptions and passionate tones
    - Focus on adaptability by illustrating versatility in thought and action
    - Use language that captures the essence of responsiveness and interaction
    - Frame ideas to show openness and a willingness to explore new possibilities
    - Engage with a lively and inviting communication style
    """
  end
end
