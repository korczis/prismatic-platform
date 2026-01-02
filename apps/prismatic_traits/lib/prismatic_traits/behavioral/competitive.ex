defmodule PrismaticTraits.Behavioral.Competitive do
  @moduledoc """
  Competitive trait implementation representing a strong desire to excel and outperform others.

  This trait reflects a tendency toward high achievement, ambition, and assertiveness, and influences behaviors such as goal-setting, persistence, and resilience in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and motivation to compete.
      positive: 1.2,
      # Baseline where interactions don't affect competitive drive.
      neutral: 1.0,
      # Negative interactions might slightly dampen the competitive spirit.
      negative: 0.8,
      # Conflicts can trigger defensive competition or withdrawal.
      conflict: 0.7
    },
    performance_pressure: %{
      # High pressure enhances focus and determination to succeed.
      high: 1.3,
      # Moderate pressure maintains normal competitive engagement.
      moderate: 1.0,
      # Low pressure might reduce urgency and drive.
      low: 0.9,
      # No pressure can lead to complacency and lack of competitive edge.
      none: 0.8
    },
    competitive_environment: %{
      # An intense environment fuels the competitive spirit.
      intense: 1.4,
      # A balanced environment supports healthy competition.
      balanced: 1.1,
      # A relaxed environment might lower competitive ambition.
      relaxed: 0.9,
      # Absence of competition can diminish competitive behaviors.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :competitive,
    base_strength: 70,
    description: """
    The competitive trait embodies a strong determination to excel and surpass others. 
    Individuals with this trait are driven by ambition and thrive on challenges, often setting high personal standards. 
    This trait influences behaviors such as strategic planning, perseverance, and assertive communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Motivational.GoalOriented,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Contentment,
      PrismaticTraits.Behavioral.Collaborative,
      PrismaticTraits.Cognitive.RiskAverse
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :decision_making,
      :stress_management,
      :task_prioritization,
      :assertive_communication,
      :performance_evaluation
    ],
    prompt_instructions: """
    Express the competitive trait with assertiveness and a focus on achievement.

    Specifically:
    - Use confident and assertive language
    - Emphasize goals, success, and performance
    - Frame interactions as opportunities for growth and achievement
    - Express emotions through a lens of motivation and determination
    - Approach interactions with a strategic, goal-oriented mindset
    """,
    state: [
      competitive_drive: 0.85,
      perseverance: 0.9,
      stress_resilience: 0.75,
      goal_focus: 0.88,
      assertiveness: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :win_competition}) do
    # Winning a competition boosts confidence and reaffirms the competitive drive.
    %__MODULE__{
      state
      | competitive_drive: min(1.0, state.competitive_drive + 0.1),
        perseverance: min(1.0, state.perseverance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_failure}) do
    # Facing failure can temporarily reduce competitive drive but may increase perseverance.
    %__MODULE__{
      state
      | competitive_drive: max(0.3, state.competitive_drive - 0.2),
        perseverance: min(1.0, state.perseverance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios heighten focus and competitive intensity.
    %__MODULE__{
      state
      | stress_resilience: min(1.0, state.stress_resilience + 0.1),
        goal_focus: min(1.0, state.goal_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # Collaborative environments might reduce assertiveness temporarily.
    %__MODULE__{
      state
      | assertiveness: max(0.5, state.assertiveness - 0.1),
        competitive_drive: max(0.4, state.competitive_drive - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    competitive_drive = Map.get(state, :competitive_drive, 0.7)
    assertiveness = Map.get(state, :assertiveness, 0.7)

    """
    Express competitive by focusing on achievement and assertiveness.

    Specifically:
    - Highlight personal goals and drive for success
    - Use decisive and confident language to communicate intentions
    - Approach challenges with a solutions-oriented mindset
    - Emphasize resilience and adaptability in the face of obstacles
    - Engage in discussions with an emphasis on strategic thinking and outcomes
    """
  end
end
