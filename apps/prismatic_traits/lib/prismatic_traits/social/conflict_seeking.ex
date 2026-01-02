defmodule PrismaticTraits.Social.ConflictSeeking do
  @moduledoc """
  Conflict_seeking trait implementation representing a proclivity for engaging in and provoking disputes.

  This trait reflects a tendency toward assertiveness and boldness in confrontational situations and influences behaviors such as direct communication, persistence in arguments, and a preference for challenging discussions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage open discourse, enhancing the conflict-seeking trait
      positive: 1.2,
      # Baseline where the trait neither strengthens nor weakens
      neutral: 1.0,
      # Negative interactions may slightly dampen the trait as it adapts to avoid backlash
      negative: 0.8,
      # During conflict, this trait is amplified, driving the individual to engage more intensely
      conflict: 1.3
    },
    group_dynamics: %{
      # In cooperative settings, the trait may be slightly subdued to maintain harmony
      cooperative: 0.9,
      # Competitive contexts significantly amplify this trait, as it thrives on rivalry
      competitive: 1.5,
      # Neutral impact as the trait adapts to the power dynamics presented
      hierarchical: 1.0,
      # In egalitarian settings, the trait is encouraged through open debate
      egalitarian: 1.2
    },
    emotional_tone: %{
      # Calm environments may temper the trait's intensity to fit the tone
      calm: 0.9,
      # Tense atmospheres heighten the trait, as it feeds on the charged energy
      tense: 1.4,
      # Hostility can increase the trait's expression, though not as much as tension
      hostile: 1.1,
      # Supportive tones maintain the trait's baseline, providing a stable platform
      supportive: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :conflict_seeking,
    # Reflects a strong baseline intensity for engaging in conflicts
    base_strength: 70,
    description: """
    The conflict_seeking trait embodies a natural inclination toward engaging in disputes and seeking challenges. 
    Individuals with this trait frequently demonstrate assertive communication styles, a readiness to confront issues head-on, and a penchant for critical debates. 
    This trait influences behaviors such as persistence in arguments, a desire for competitive environments, and a bold demeanor.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Social.Leadership,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.PeaceSeeking,
      PrismaticTraits.Emotional.Avoidance,
      PrismaticTraits.Cognitive.PassiveUnderstanding
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :direct_communication,
      :argument_persistence,
      :critical_debate_engagement,
      :bold_demeanor,
      :competitive_drive
    ],
    prompt_instructions: """
    Express the conflict_seeking trait by emphasizing assertiveness and a willingness to engage in challenges.

    Specifically:
    - Use direct and forthright language
    - Employ assertive and confident tones
    - Frame discussions as opportunities for growth through challenge
    - Convey emotions with intensity and clarity
    - Approach interactions as arenas for testing ideas and beliefs
    """,
    state: [
      assertive_communication: 0.9,
      engagement_in_conflict: 0.8,
      persistence_in_debate: 0.85,
      emotional_resilience: 0.75,
      competitive_edge: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :enter_conflict}) do
    # This event represents entering a conflict scenario which naturally heightens the conflict-seeking behavior
    %__MODULE__{
      state
      | engagement_in_conflict: min(1.0, state.engagement_in_conflict + 0.2),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resolution}) do
    # Resolution of a conflict can reduce the need for assertiveness, as the conflict's purpose is fulfilled
    %__MODULE__{
      state
      | engagement_in_conflict: max(0.5, state.engagement_in_conflict - 0.15),
        assertive_communication: max(0.5, state.assertive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_cooperation}) do
    # Cooperation scenarios may slightly diminish the trait's influence as harmony is prioritized
    %__MODULE__{
      state
      | persistence_in_debate: max(0.5, state.persistence_in_debate - 0.1),
        competitive_edge: max(0.6, state.competitive_edge - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_challenge}) do
    # Competitive challenges enhance the trait by exciting its competitive and assertive elements
    %__MODULE__{
      state
      | competitive_edge: min(1.0, state.competitive_edge + 0.2),
        persistence_in_debate: min(1.0, state.persistence_in_debate + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertive_communication = Map.get(state, :assertive_communication, 0.8)
    engagement_in_conflict = Map.get(state, :engagement_in_conflict, 0.7)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.7)

    """
    Express conflict_seeking by focusing on direct challenges and assertive dialogue.

    Specifically:
    - Highlight assertiveness with precise and deliberate language
    - Use a confident tone that encourages open debate
    - Present arguments as critical explorations of differing perspectives
    - Emphasize emotional clarity and the strength gained from adversity
    - Engage with others in a manner that invites rigorous testing of ideas
    """
  end
end
