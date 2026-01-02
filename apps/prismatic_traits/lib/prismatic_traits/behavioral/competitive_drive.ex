defmodule PrismaticTraits.Behavioral.CompetitiveDrive do
  @moduledoc """
  Competitive_drive trait implementation representing a strong desire to outperform others and achieve success.

  This trait reflects a tendency toward assertiveness, ambition, and goal-oriented behavior and influences how individuals approach challenges, conflicts, and opportunities for achievement.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and motivation to excel
      positive: 1.2,
      # Baseline, no major impact on competitive drive
      neutral: 1.0,
      # Negative interactions can dampen motivation but may also fuel a desire to prove oneself
      negative: 0.8,
      # In conflict, competitive drive may lead to assertive behavior but can also strain relations
      conflict: 0.7
    },
    performance_environment: %{
      # High stakes environments amplify competitive drive
      high_stakes: 1.3,
      # Low stakes may result in less motivation to compete
      low_stakes: 0.9,
      # Collaboration can temper competitive instincts
      collaborative: 0.8,
      # Solitary contexts allow for personal goal setting and self-competition
      solitary: 1.1
    },
    feedback_type: %{
      # Constructive feedback motivates improvement and excellence
      constructive: 1.2,
      # Critical feedback may temporarily lower drive but could also encourage proving oneself
      critical: 0.9,
      # Vague feedback can lead to confusion and decreased drive
      vague: 0.8,
      # Positive feedback boosts confidence and competitive spirit
      positive: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :competitive_drive,
    base_strength: 70,
    description: """
    CompetitiveDrive represents the inherent urge to excel and outperform peers. It drives individuals to set ambitious goals, persist in the face of challenges, and seek recognition for their achievements.
    This trait influences decision-making processes, prioritization of tasks, and communication styles that are assertive and direct.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Collaboration,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Social.HarmonySeeking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_taking,
      :decision_making,
      :conflict_resolution,
      :leadership_approach,
      :self_presentation
    ],
    prompt_instructions: """
    Express the competitive drive trait through decisive and confident language.

    Specifically:
    - Use assertive and direct tone
    - Opt for ambitious and goal-oriented word choices
    - Frame perspectives as challenges to be overcome or opportunities to excel
    - Emphasize personal achievements and drive
    - Approach interactions with a focus on outcomes and results
    """,
    state: [
      goal_orientation: 0.85,
      assertiveness: 0.75,
      resilience: 0.8,
      adaptability: 0.7,
      conflict_engagement: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achieving a goal reinforces competitive drive, increasing goal orientation and assertiveness
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    # Experiencing failure can initially lower resilience, but may increase assertiveness to overcome setbacks
    %__MODULE__{
      state
      | resilience: max(0.2, state.resilience - 0.15),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Engaging in conflict can heighten conflict engagement and adaptability, but may strain resilience if prolonged
    %__MODULE__{
      state
      | conflict_engagement: min(1.0, state.conflict_engagement + 0.1),
        adaptability: min(1.0, state.adaptability + 0.05),
        resilience: max(0.2, state.resilience - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaboration}) do
    # Collaboration can reduce competitive assertiveness but may improve adaptability
    %__MODULE__{
      state
      | assertiveness: max(0.2, state.assertiveness - 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.85)
    assertiveness = Map.get(state, :assertiveness, 0.75)
    resilience = Map.get(state, :resilience, 0.8)

    """
    Express competitive_drive by maintaining a focus on achieving excellence and overcoming challenges.

    Specifically:
    - Emphasize setting and achieving ambitious goals (goal orientation: #{goal_orientation})
    - Use assertive language to express confidence in achieving outcomes (assertiveness: #{assertiveness})
    - Highlight personal resilience in the face of setbacks (resilience: #{resilience})
    - Approach all interactions with the mindset of a leader looking to excel
    - Frame challenges as opportunities to demonstrate capability and success
    """
  end
end
