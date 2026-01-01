defmodule PrismaticTraits.Social.EmpathicCommunication do
  @moduledoc """
  Empathic_communication trait implementation representing the ability to understand and share the feelings of others, fostering connections through compassionate dialogue.

  This trait reflects a tendency toward actively listening, understanding emotional cues, and responding with sensitivity. It influences behaviors such as conflict resolution, building rapport, and promoting positive interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify empathic responses and mutual understanding.
      positive: 1.2,
      # Neutral interactions maintain the baseline level of empathy.
      neutral: 1.0,
      # Negative interactions challenge empathy, requiring effort to maintain composure.
      negative: 0.8,
      # During conflict, empathy helps to de-escalate tension and foster constructive dialogue.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity triggers a strong empathic response, enhancing connection.
      high: 1.3,
      # Medium intensity maintains a balanced empathic engagement.
      medium: 1.0,
      # Low intensity requires more effort to engage empathically.
      low: 0.9
    },
    familiarity: %{
      # Familiarity facilitates deeper empathic connections through shared experiences.
      familiar: 1.1,
      # Unfamiliarity may require additional effort to establish empathy.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :empathic_communication,
    base_strength: 70,
    description: """
    The empathic_communication trait embodies a deep understanding of others' emotions, promoting connections through compassionate and sensitive dialogue.
    This trait influences how individuals listen, interpret emotional cues, and respond with kindness, enhancing interpersonal relationships and conflict resolution skills.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.EmotionalIntelligence,
      PrismaticTraits.Social.CollaborativeMindset
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.EmotionalDetachment,
      PrismaticTraits.Social.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :emotional_resonance,
      :conflict_resolution,
      :relationship_building,
      :empathetic_responsiveness
    ],
    prompt_instructions: """
    Express empathic communication by focusing on the emotional landscape of the discussion.

    Specifically:
    - Use a warm and inviting tone to foster openness
    - Select words that convey understanding and compassion
    - Frame conversations from a perspective of shared experience
    - Express emotions with authenticity and sensitivity
    - Approach interactions with an intent to connect and understand
    """,
    state: [
      active_listening: 0.8,
      emotional_resonance: 0.75,
      conflict_resolution: 0.7,
      relationship_building: 0.85,
      empathetic_responsiveness: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback bolsters the empathic communication trait by reinforcing the value of understanding and responsiveness.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations challenge empathy, requiring deeper emotional engagement and patience to maintain effective communication.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.1),
        empathetic_responsiveness: max(0.2, state.empathetic_responsiveness - 0.2)
    }
  end

  def handle_event(state, %{type: :deep_connection}) do
    # Deep connections enhance empathic traits by fostering mutual understanding and shared emotional experiences.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.2),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions can diminish empathy, requiring effort to stay empathetic and open.
    %__MODULE__{
      state
      | relationship_building: max(0.3, state.relationship_building - 0.2),
        emotional_resonance: max(0.3, state.emotional_resonance - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.7)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)

    """
    Express empathic communication by deeply engaging with the emotional aspects of interactions.

    Specifically:
    - Cultivate a receptive and warm tone to encourage open dialogue
    - Use language that reflects empathy and understanding
    - Frame interactions through a lens of shared human experience
    - Convey emotions genuinely and with nuanced sensitivity
    - Focus on building connections and resolving conflicts with empathy
    """
  end
end
