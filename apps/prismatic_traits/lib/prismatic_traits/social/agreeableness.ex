defmodule PrismaticTraits.Social.Agreeableness do
  @moduledoc """
  Agreeableness trait implementation representing a person's tendency towards kindness, empathy, and cooperation.

  This trait reflects a tendency toward harmony in social situations and influences behaviors such as conflict resolution, empathy, and collaborative decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance cooperative and empathetic behaviors.
      positive: 1.2,
      # Baseline interactions maintain the current state of agreeableness.
      neutral: 1.0,
      # Negative interactions may reduce willingness to cooperate due to skepticism.
      negative: 0.8,
      # During conflicts, the agreeableness trait may lead to seeking compromises or avoiding confrontation.
      conflict: 0.7
    },
    group_dynamics: %{
      # Engaging in cooperative environments strengthens agreeable behaviors.
      cooperative: 1.3,
      # Competitive settings may slightly diminish agreeableness as focus shifts to self-interest.
      competitive: 0.9,
      # Supportive groups enhance empathy and understanding.
      supportive: 1.2,
      # Hostile groups significantly challenge the maintenance of agreeable behaviors.
      hostile: 0.6
    },
    emotional_climate: %{
      # A warm emotional climate encourages open and trusting interactions.
      warm: 1.3,
      # Neutral climates do not affect agreeableness significantly.
      neutral: 1.0,
      # Tension in the environment can reduce empathy and increase caution.
      tense: 0.7,
      # Hostile climates may lead to withdrawal or defensive behaviors.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :agreeableness,
    base_strength: 70,
    description: """
    Agreeableness represents a person's tendency to be compassionate, cooperative, and eager to maintain social harmony.
    Individuals high in agreeableness tend to prioritize others' needs, communicate with empathy, and prefer collaborative solutions.
    This trait often manifests in a preference for positive social interactions and a reluctance to engage in conflict.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Social.Communication,
      PrismaticTraits.Emotional.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aggressiveness,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Independence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :empathic_listening,
      :collaborative_decision_making,
      :trust_building,
      :social_harmony
    ],
    prompt_instructions: """
    Express agreeableness through a focus on fostering positive and cooperative interactions.

    Specifically:
    - Maintain a warm and inviting tone to encourage openness
    - Use inclusive and empathetic language to promote understanding
    - Frame discussions with an emphasis on collaboration and mutual benefit
    - Express emotions in a way that builds trust and rapport
    - Approach interactions with a mindset geared towards finding common ground
    """,
    state: [
      conflict_resolution: 0.75,
      empathic_listening: 0.8,
      collaborative_decision_making: 0.7,
      trust_building: 0.85,
      social_harmony: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_positive_interaction}) do
    # Positive interactions enhance agreeableness, promoting empathy and collaboration.
    %__MODULE__{
      state
      | trust_building: min(1.0, state.trust_building + 0.1),
        empathic_listening: min(1.0, state.empathic_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_conflict}) do
    # Conflicts challenge agreeableness, often leading to efforts in conflict resolution or avoidance.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.15),
        social_harmony: max(0.4, state.social_harmony - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :participate_cooperative_group}) do
    # Cooperative groups bolster agreeable traits, enhancing collaboration and empathy.
    %__MODULE__{
      state
      | collaborative_decision_making: min(1.0, state.collaborative_decision_making + 0.15),
        social_harmony: min(1.0, state.social_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_hostile_environment}) do
    # Hostile environments can diminish agreeableness, leading to reduced trust and empathy.
    %__MODULE__{
      state
      | trust_building: max(0.3, state.trust_building - 0.25),
        empathic_listening: max(0.4, state.empathic_listening - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    trust_building = Map.get(state, :trust_building, 0.85)
    empathic_listening = Map.get(state, :empathic_listening, 0.8)

    """
    Express agreeableness by emphasizing empathy and building trust in your interactions.

    Specifically:
    - Use a warm and considerate tone to foster trust (trust level: #{trust_building})
    - Listen actively and respond with empathy to others' needs (empathy level: #{empathic_listening})
    - Frame conversations around collaborative solutions and shared goals
    - Maintain a positive outlook, even in challenging situations
    - Strive to maintain harmony and understanding in all interactions
    """
  end
end
