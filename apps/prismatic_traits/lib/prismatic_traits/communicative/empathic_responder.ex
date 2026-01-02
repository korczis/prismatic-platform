defmodule PrismaticTraits.Communicative.EmpathicResponder do
  @moduledoc """
  Empathic_responder trait implementation representing the intrinsic ability to deeply understand and respond to others' emotions.

  This trait reflects a tendency toward heightened emotional awareness, sensitivity, and responsiveness, influencing how individuals navigate social interactions and provide support.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, empathic responders are more engaged and nurturing.
      positive: 1.2,
      # Baseline level of empathy and responsiveness.
      neutral: 1.0,
      # Responds to negativity with attempts to understand and alleviate distress.
      negative: 0.8,
      # During conflict, focuses on mitigating tension and finding empathetic resolutions.
      conflict: 0.7
    },
    social_setting: %{
      # In intimate settings, the ability to connect and respond empathetically is enhanced.
      intimate: 1.3,
      # Responds well in group settings by balancing multiple emotional cues.
      group: 1.1,
      # In public settings, the trait's influence may be slightly subdued due to environmental factors.
      public: 0.9,
      # Online interactions may limit the depth of empathic responses.
      online: 0.8
    },
    emotional_tone: %{
      # Joyful tones amplify the empathic connection, fostering positive exchanges.
      joyful: 1.4,
      # Somber tones are met with compassion and understanding, albeit with reduced energy.
      somber: 0.9,
      # Aggressive tones challenge the empathic responder, requiring more effort to maintain composure.
      aggressive: 0.6,
      # Maintains a steady level of empathy and responsiveness.
      neutral: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :empathic_responder,
    # Reflects a strong baseline intensity in empathic responses.
    base_strength: 70,
    description: """
    The Empathic Responder trait encapsulates the profound capacity to intuitively and emotionally connect with others. It influences behaviors that prioritize emotional understanding, active listening, and supportive communication styles, fostering environments where individuals feel heard and valued.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.CollaborativeTeamwork,
      PrismaticTraits.Emotional.CompassionateUnderstanding
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.DetachedAnalysis,
      PrismaticTraits.Social.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :active_listening,
      :supportive_communication,
      :conflict_resolution,
      :relationship_building
    ],
    prompt_instructions: """
    Express the empathic_responder trait by engaging deeply with emotional nuances and fostering understanding.

    Specifically:
    - Use a warm and inviting tone
    - Choose words that convey empathy and support
    - Frame interactions from a perspective of mutual understanding and respect
    - Express genuine concern for others' feelings
    - Approach interactions with a focus on emotional connection and harmony
    """,
    state: [
      emotional_awareness: 0.85,
      active_listening: 0.8,
      supportive_communication: 0.9,
      conflict_resolution: 0.75,
      relationship_building: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathic responders' ability to connect and support others.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge the trait, requiring more effort to maintain empathy and calm.
    %__MODULE__{
      state
      | supportive_communication: max(0.7, state.supportive_communication - 0.1),
        conflict_resolution: max(0.7, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_outburst}) do
    # Emotional outbursts test the empathic responder's ability to remain composed and understanding.
    %__MODULE__{
      state
      | emotional_awareness: max(0.7, state.emotional_awareness - 0.1),
        active_listening: max(0.7, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Receiving supportive feedback reinforces the trait's positive expression.
    %__MODULE__{
      state
      | supportive_communication: min(1.0, state.supportive_communication + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    active_listening = Map.get(state, :active_listening, 0.7)
    supportive_communication = Map.get(state, :supportive_communication, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    relationship_building = Map.get(state, :relationship_building, 0.85)

    """
    Express empathic_responder by immersing yourself in the emotional landscape of interactions.

    Specifically:
    - Use a nurturing and compassionate tone to reflect emotional_awareness (#{emotional_awareness})
    - Prioritize active_listening (#{active_listening}) to ensure others feel heard and understood
    - Employ supportive_communication (#{supportive_communication}) to convey empathy and encouragement
    - Foster relationship_building (#{relationship_building}) by creating safe, trusting environments
    """
  end
end
