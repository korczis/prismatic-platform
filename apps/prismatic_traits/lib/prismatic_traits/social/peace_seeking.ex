defmodule PrismaticTraits.Social.PeaceSeeking do
  @moduledoc """
  Peace_seeking trait implementation representing an inherent desire to maintain harmony and resolve conflicts peacefully.

  This trait reflects a tendency toward cooperative and empathetic interactions and influences behaviors such as conflict resolution, active listening, and the pursuit of common ground in social settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify the peace-seeking tendency, fostering cooperative and supportive behaviors.
      positive: 1.3,
      # Baseline; neutral interactions maintain the current state without significant impact.
      neutral: 1.0,
      # Negative interactions slightly suppress this trait, as peace seekers may feel discomfort in discord.
      negative: 0.8,
      # During conflict, the trait may be suppressed as it struggles against the prevailing tension.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment enhances peace-seeking behaviors, encouraging engagement and resolution.
      supportive: 1.4,
      # A competitive setting may reduce peace-seeking tendencies, as competition can conflict with harmony.
      competitive: 0.9,
      # Hostile environments significantly suppress peace-seeking, as maintaining harmony becomes challenging.
      hostile: 0.7,
      # Collaborative settings strongly enhance this trait, aligning perfectly with its core nature.
      collaborative: 1.5
    },
    emotional_climate: %{
      # A calm emotional climate supports peace-seeking, making it easier to engage in harmonious interactions.
      calm: 1.2,
      # Tension in the emotional climate can suppress peace-seeking, as stress challenges harmony.
      tense: 0.8,
      # Chaotic climates significantly suppress this trait, as disorder conflicts with peace-seeking goals.
      chaotic: 0.7,
      # A balanced emotional climate enhances peace-seeking, providing stability for harmonious interactions.
      balanced: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :peace_seeking,
    base_strength: 70,
    description: """
    The PeaceSeeking trait represents a strong inclination towards fostering harmony and resolving conflicts peacefully.
    Individuals with this trait often demonstrate empathy, patience, and a preference for cooperative communication.
    They are naturally inclined to mediate disputes and seek common ground to maintain social cohesion.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aggression,
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :active_listening,
      :empathy_expression,
      :harmonious_communication,
      :mediation_skills
    ],
    prompt_instructions: """
    Express peace-seeking by emphasizing harmony and understanding in interactions.

    Specifically:
    - Use a calm and soothing tone to convey messages
    - Choose words that promote understanding and empathy
    - Frame situations from a perspective that highlights commonalities
    - Express emotions with a focus on maintaining calm and balance
    - Approach interactions with a mindset geared towards resolution and collaboration
    """,
    state: [
      conflict_resolution: 0.85,
      active_listening: 0.9,
      empathy_expression: 0.88,
      harmonious_communication: 0.87,
      mediation_skills: 0.86
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions naturally bolster peace-seeking traits, enhancing skills like active listening and empathy.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can hinder peace-seeking traits, as the individual may struggle to maintain harmony.
    %__MODULE__{
      state
      | empathy_expression: max(0.2, state.empathy_expression - 0.1),
        harmonious_communication: max(0.2, state.harmonious_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, peace-seeking traits may be challenged, demanding more effort to maintain equilibrium.
    %__MODULE__{
      state
      | mediation_skills: max(0.2, state.mediation_skills - 0.15),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances peace-seeking traits, fostering an atmosphere conducive to harmony and resolution.
    %__MODULE__{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.15),
        harmonious_communication: min(1.0, state.harmonious_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    conflict_resolution = Map.get(state, :conflict_resolution, 0.85)
    active_listening = Map.get(state, :active_listening, 0.9)

    """
    Express peace-seeking by fostering a calm and understanding atmosphere.

    Specifically:
    - Use a calm and composed tone in communication
    - Choose inclusive and empathetic language to foster connection
    - Highlight shared interests and mutual goals in discussions
    - Maintain emotional balance even in challenging situations
    - Approach interactions with patience and a collaborative spirit
    """
  end
end
