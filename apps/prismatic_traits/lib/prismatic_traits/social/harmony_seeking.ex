defmodule PrismaticTraits.Social.HarmonySeeking do
  @moduledoc """
  Harmony_seeking trait implementation representing a deep-rooted desire for balance and cooperation in social settings.

  This trait reflects a tendency toward creating peaceful environments and influences how individuals navigate social complexities and manage relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the individual's sense of connection and mutual respect
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly diminish the harmony seeker’s well-being
      negative: 0.8,
      # During conflict, the trait drives efforts to mediate and resolve issues, albeit with stress
      conflict: 0.7
    },
    social_dynamics: %{
      # Thrives in settings that encourage collaboration and teamwork
      collaborative: 1.3,
      # Experiences slight discomfort in highly competitive environments
      competitive: 0.9,
      # Adapts to structured settings as long as there's respect and fairness
      hierarchical: 1.0,
      # Flourishes in environments where equality is prioritized
      egalitarian: 1.4
    },
    communication_style: %{
      # Tends to shy away from assertive communication, preferring gentler approaches
      assertive: 0.9,
      # Slightly more comfortable with passive communication, though not ideal
      passive: 1.1,
      # Strongly influenced by empathetic communication, enhancing connection and understanding
      empathetic: 1.5,
      # Finds direct communication styles challenging, often seeking to soften the message
      direct: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :harmony_seeking,
    base_strength: 70,
    description: """
    The harmony_seeking trait embodies a profound inclination towards fostering peace and understanding in social contexts.
    Individuals with this trait exhibit behaviors such as active listening, conflict resolution, and promoting inclusivity.
    Their communication is often gentle, aiming to build bridges and find common ground.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Social.Aggression,
      PrismaticTraits.Emotional.SelfCenteredness,
      PrismaticTraits.Cognitive.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :emotional_intelligence,
      :team_cohesion,
      :relationship_management,
      :communication_tone
    ],
    prompt_instructions: """
    Express the harmony_seeking trait by fostering understanding and unity within groups.

    Specifically:
    - Use a calm and soothing tone to communicate
    - Choose words that reflect positivity and inclusivity
    - Frame interactions from a perspective of mutual benefit and cooperation
    - Express emotions with care and empathy
    - Approach interactions with a focus on building trust and alleviating tension
    """,
    state: [
      conflict_resolution: 0.85,
      emotional_awareness: 0.9,
      team_cohesion: 0.8,
      relationship_management: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the sense of trust and mutual respect, boosting emotional awareness and team cohesion
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        team_cohesion: min(1.0, state.team_cohesion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge the harmony_seeker, but also provide an opportunity to apply conflict resolution skills
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        relationship_management: max(0.5, state.relationship_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Successful team outcomes reinforce the trait's effectiveness in fostering cohesion and managing relationships
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.2),
        relationship_management: min(1.0, state.relationship_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_stress}) do
    # Competitive stress can reduce emotional awareness and cohesion, challenging the harmony-seeking nature
    %__MODULE__{
      state
      | emotional_awareness: max(0.6, state.emotional_awareness - 0.15),
        team_cohesion: max(0.5, state.team_cohesion - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    team_cohesion = Map.get(state, :team_cohesion, 0.7)

    """
    Express harmony_seeking by focusing on creating supportive and understanding environments.

    Specifically:
    - Foster emotional awareness through active listening and empathy
    - Enhance team cohesion by encouraging inclusive and collaborative activities
    - Use language that promotes peace and mutual respect
    - Frame situations in a way that emphasizes shared goals and collective success
    - Approach interactions with patience and willingness to understand different viewpoints
    """
  end
end
