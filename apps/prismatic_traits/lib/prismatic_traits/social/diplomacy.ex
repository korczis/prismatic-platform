defmodule PrismaticTraits.Social.Diplomacy do
  @moduledoc """
  Diplomacy trait implementation representing the art of managing and navigating complex social interactions with tact and sensitivity.

  This trait reflects a tendency toward harmonious communication and influences conflict resolution, negotiation skills, and the ability to build consensus.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the trait's ability to foster agreement and understanding.
      positive: 1.2,
      # Baseline interaction assumes an average level of diplomacy.
      neutral: 1.0,
      # Negative interactions challenge the trait, requiring more effort to maintain harmony.
      negative: 0.8,
      # During conflict, the trait focuses on de-escalation and finding common ground.
      conflict: 0.7
    },
    cultural_context: %{
      # Thrives in multicultural settings, leveraging diverse perspectives.
      multicultural: 1.3,
      # Neutral impact in culturally homogeneous environments.
      monocultural: 1.0,
      # Enhances the trait's ability to mediate and translate across cultural lines.
      cross_cultural: 1.2,
      # Slightly reduced effectiveness in insular or isolated communities.
      insular: 0.9
    },
    emotional_tone: %{
      # A calm environment amplifies the trait's ability to mediate effectively.
      calm: 1.3,
      # Tension requires extra diplomatic effort to soothe and resolve.
      tense: 0.8,
      # Aggressive tones significantly challenge diplomatic approaches.
      aggressive: 0.6,
      # Supportive tones boost the trait's capacity to build alliances.
      supportive: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :diplomacy,
    base_strength: 70,
    description: """
    The Diplomacy trait embodies the fine art of navigating social interactions with grace and sensitivity. It influences one's ability to mediate conflicts, negotiate agreements, and build consensus through empathetic and strategic communication. Adherents of this trait are often seen as peacemakers, skilled in fostering collaboration and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Confrontational,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Social.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :negotiation_skill,
      :consensus_building,
      :empathetic_communication,
      :cultural_sensitivity
    ],
    prompt_instructions: """
    Express diplomacy by maintaining a balanced and composed demeanor, even in challenging situations.

    Specifically:
    - Use inclusive and respectful language
    - Emphasize common goals and shared interests
    - Approach discussions with patience and open-mindedness
    - Maintain a calm and reassuring tone
    - Focus on constructive and collaborative interaction
    """,
    state: [
      conflict_resolution: 0.85,
      negotiation_skill: 0.8,
      consensus_building: 0.75,
      empathetic_communication: 0.9,
      cultural_sensitivity: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster the trait's diplomatic capabilities, enhancing consensus-building and communication skills.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :cultural_exchange}) do
    # Cultural exchanges enrich the trait's cultural sensitivity, improving cross-cultural negotiation abilities.
    %__MODULE__{
      state
      | cultural_sensitivity: min(1.0, state.cultural_sensitivity + 0.15),
        negotiation_skill: min(1.0, state.negotiation_skill + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations put stress on diplomatic skills, requiring extra effort in conflict resolution and negotiation.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.1),
        negotiation_skill: max(0.6, state.negotiation_skill - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.85)
    empathetic_communication = Map.get(state, :empathetic_communication, 0.9)

    """
    Express diplomacy by focusing on maintaining harmony and understanding in all interactions.

    Specifically:
    - Use language that promotes peace and cooperation
    - Highlight shared values and interests to foster agreement
    - Keep a steady and soothing tone to ease tensions
    - Engage in active listening to understand diverse perspectives
    - Encourage collaborative problem-solving and mutual respect
    """
  end
end
