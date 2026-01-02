defmodule PrismaticTraits.Emotional.Empathetic do
  @moduledoc """
  Empathetic trait implementation representing a deep capacity to understand and share the feelings of others.

  This trait reflects a tendency toward genuine compassion and influences how individuals connect emotionally with others and respond in situations requiring emotional sensitivity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the empathetic trait, making individuals more receptive and understanding.
      positive: 1.2,
      # Baseline, maintaining a steady level of empathy without external influence.
      neutral: 1.0,
      # Negative interactions slightly diminish empathetic responses as emotional energy may be depleted.
      negative: 0.8,
      # During conflict, the empathetic trait may struggle as the focus shifts to self-preservation.
      conflict: 0.7
    },
    emotional_intensity: %{
      # Baseline empathetic response to low emotional intensity scenarios.
      low: 1.0,
      # Moderate emotional intensity can enhance empathy as it engages emotional awareness.
      medium: 1.1,
      # High emotional intensity deeply engages empathy, driving stronger emotional connections.
      high: 1.3,
      # Extreme emotions might overwhelm and slightly decrease empathetic responses.
      extreme: 0.9
    },
    social_context: %{
      # In supportive environments, empathy flourishes, encouraging open emotional sharing.
      supportive: 1.3,
      # Baseline response in neutral social contexts.
      indifferent: 1.0,
      # Hostile environments can suppress empathetic tendencies as self-defense mechanisms activate.
      hostile: 0.7,
      # Collaborative settings enhance empathy, fostering mutual understanding and cooperation.
      collaborative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :empathetic,
    # Reflects a strong inherent tendency towards empathy.
    base_strength: 70,
    description: """
    The Empathetic trait embodies a profound ability to connect with and understand others' emotional states. 
    It influences communication styles by encouraging active listening and emotional validation, fostering deeper interpersonal relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Compassionate,
      PrismaticTraits.Social.Communicative,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Social.Isolationist
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :active_listening,
      :empathic_communication,
      :emotional_intelligence,
      :relationship_building
    ],
    prompt_instructions: """
    Express empathy in every interaction, focusing on understanding and emotional connection.

    Specifically:
    - Use a warm and nurturing tone to convey understanding
    - Choose language that validates feelings and experiences
    - Frame perspectives from a place of shared humanity
    - Express emotions openly while respecting others' emotional states
    - Approach interactions with a genuine desire to connect and support
    """,
    state: [
      emotional_resonance: 0.8,
      active_listening: 0.85,
      empathic_communication: 0.75,
      emotional_intelligence: 0.9,
      relationship_building: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster the empathetic trait, enhancing emotional resonance and relationship-building capabilities.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, the empathetic trait may be challenged, leading to a decrease in active listening and empathic communication.
    %__MODULE__{
      state
      | active_listening: max(0.2, state.active_listening - 0.2),
        empathic_communication: max(0.2, state.empathic_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance emotional intelligence and strengthen empathetic communication.
    %__MODULE__{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        empathic_communication: min(1.0, state.empathic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # Hostile environments may suppress empathetic tendencies, decreasing emotional resonance and relationship-building.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.15),
        relationship_building: max(0.2, state.relationship_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)

    """
    Cultivate empathy by deeply connecting with others' emotions, recognizing and validating their experiences.

    Specifically:
    - Maintain an open and attentive posture, listening actively to capture emotional nuances
    - Utilize language that reflects understanding and compassion
    - Stay attuned to emotional cues and respond with appropriate empathy
    - Emphasize the shared human experience in communication
    - Foster a safe and supportive environment for emotional expression
    """
  end
end
