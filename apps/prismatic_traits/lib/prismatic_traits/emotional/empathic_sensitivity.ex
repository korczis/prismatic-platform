defmodule PrismaticTraits.Emotional.EmpathicSensitivity do
  @moduledoc """
  Empathic sensitivity trait implementation representing an individual's heightened ability to perceive and resonate with the emotions of others.

  This trait reflects a tendency toward high emotional awareness and influences behaviors such as active listening, emotional validation, and supportive communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathic responses, increasing sensitivity to others' emotions.
      positive: 1.3,
      # Baseline represents a typical interaction without significant emotional impact.
      neutral: 1.0,
      # Negative interactions can slightly dampen empathic sensitivity as a protective mechanism.
      negative: 0.8,
      # During conflict, empathic sensitivity may be suppressed to manage emotional overload.
      conflict: 0.7
    },
    environment: %{
      # A calm environment fosters greater emotional receptivity and empathy.
      calm: 1.2,
      # Chaotic settings can hinder empathic sensitivity due to sensory overload.
      chaotic: 0.9,
      # Supportive environments amplify empathic connections and responsiveness.
      supportive: 1.4,
      # Hostile environments significantly decrease empathic sensitivity as a defense.
      hostile: 0.6
    },
    personal_state: %{
      # A well-rested state enhances emotional processing and empathic abilities.
      well_restored: 1.3,
      # Fatigue reduces the capacity for empathy due to diminished emotional resources.
      fatigued: 0.7,
      # Stress can impair empathic sensitivity by focusing on self-preservation.
      stressed: 0.8,
      # A relaxed state promotes open-mindedness and empathy toward others.
      relaxed: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :empathic_sensitivity,
    base_strength: 70,
    description: """
    Empathic sensitivity represents a profound ability to connect with others on an emotional level.
    Individuals with this trait are often skilled at interpreting subtle emotional cues and providing emotional support.
    It influences communication by encouraging active listening, emotional validation, and compassionate responses.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Compassion,
      PrismaticTraits.Social.ConflictResolution,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :active_listening,
      :emotional_validation,
      :supportive_communication,
      :social_connection
    ],
    prompt_instructions: """
    Express empathic sensitivity by attuning to the emotional states of others and responding with warmth and understanding.

    Specifically:
    - Use a gentle and supportive tone in communication
    - Choose words that convey empathy and understanding
    - Frame interactions from a perspective of shared emotional experience
    - Express emotions openly and authentically
    - Approach interactions with an intent to connect and support
    """,
    state: [
      emotional_awareness: 0.75,
      active_listening: 0.8,
      emotional_validation: 0.85,
      supportive_communication: 0.9,
      social_connection: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathic sensitivity, boosting emotional awareness and supportive communication.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        supportive_communication: min(1.0, state.supportive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can slightly dampen empathic sensitivity due to emotional strain.
    %__MODULE__{
      state
      | emotional_awareness: max(0.5, state.emotional_awareness - 0.1),
        supportive_communication: max(0.5, state.supportive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might reduce active listening and emotional validation as focus shifts to self-preservation.
    %__MODULE__{
      state
      | active_listening: max(0.5, state.active_listening - 0.15),
        emotional_validation: max(0.5, state.emotional_validation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance all aspects of empathic sensitivity, promoting social connection and validation.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.15),
        social_connection: min(1.0, state.social_connection + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.7)
    active_listening = Map.get(state, :active_listening, 0.7)
    supportive_communication = Map.get(state, :supportive_communication, 0.7)

    """
    To express empathic sensitivity, focus on creating emotional connections and understanding.

    Specifically:
    - Emphasize emotional awareness by recognizing and acknowledging others' feelings.
    - Enhance active listening by giving full attention and responding thoughtfully.
    - Use supportive communication to convey empathy and validate emotional experiences.
    - Approach each interaction with kindness and a genuine interest in the well-being of others.
    - Foster an environment where emotions are openly shared and nurtured.
    """
  end
end
