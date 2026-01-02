defmodule PrismaticTraits.Communicative.EmpatheticListening do
  @moduledoc """
  Empathetic_listening trait implementation representing the ability to deeply understand and respond to the emotions and perspectives of others.

  This trait reflects a tendency toward sensitivity, active engagement, and the capacity to build trust and rapport, influencing open communication and emotional support.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, empathetic listening enhances connection and understanding.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, this trait helps to maintain calm and provide reassurance.
      negative: 0.8,
      # In conflict situations, empathetic listening aids in de-escalation and finding common ground.
      conflict: 0.7
    },
    emotional_intensity: %{
      # In low emotional intensity, it maintains a steady connection and comprehension.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High emotional intensity may slightly hinder the ability to maintain objective empathy.
      high: 0.9,
      # Extreme emotional intensity can challenge focus, requiring more effort to stay empathetic.
      extreme: 0.8
    },
    familiarity_level: %{
      # With familiar people, empathetic listening is naturally more effective and intuitive.
      familiar: 1.3,
      # With acquaintances, it remains effective though slightly less intuitive.
      acquaintance: 1.1,
      # With strangers, empathetic listening requires more conscious effort to understand context.
      stranger: 0.9,
      # With adversaries, maintaining empathetic listening is challenging but critical for resolution.
      adversary: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :empathetic_listening,
    # Reflects a strong baseline intensity for empathetic listening
    base_strength: 72,
    description: """
    Empathetic listening represents the ability to attentively engage with others, understanding their emotions and perspectives deeply. 
    This trait influences behaviors such as providing emotional support, building trust, and facilitating open, honest communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Social.CollaborativeTeamwork
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Communicative.AuthoritativeSpeaking,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :active_engagement,
      :trust_building,
      :conflict_resolution,
      :supportive_communication
    ],
    prompt_instructions: """
    Express empathetic listening by emphasizing understanding and emotional connection.

    Specifically:
    - Use a warm and inviting tone to encourage openness
    - Choose words that convey empathy and understanding
    - Frame perspectives with a focus on shared experiences and emotions
    - Express emotions naturally, aligning with the speaker's emotional state
    - Approach interactions with patience and genuine interest in the other person's perspective
    """,
    state: [
      emotional_resonance: 0.8,
      active_engagement: 0.75,
      trust_building: 0.7,
      conflict_resolution: 0.65,
      supportive_communication: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces empathetic listening, enhancing emotional resonance and trust.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge empathetic listening, potentially reducing trust and engagement.
    %__MODULE__{
      state
      | active_engagement: max(0.2, state.active_engagement - 0.1),
        trust_building: max(0.2, state.trust_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test empathetic listening but can grow conflict resolution skills if managed well.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.05),
        supportive_communication: max(0.2, state.supportive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deep_conversation}) do
    # Deep conversations enhance empathetic listening, particularly in active engagement and emotional resonance.
    %__MODULE__{
      state
      | active_engagement: min(1.0, state.active_engagement + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    active_engagement = Map.get(state, :active_engagement, 0.75)

    """
    Express empathetic listening by focusing on emotional resonance and active engagement.

    Specifically:
    - Use a tone that mirrors emotional states and encourages connection
    - Select words that reflect empathy, showing that you understand and share feelings
    - Embrace perspectives with a focus on shared emotional experiences
    - Align emotional expression with the speaker's cues, maintaining connection
    - Interact with patience, showing genuine interest in others' views and emotions
    """
  end
end
