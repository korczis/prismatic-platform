defmodule PrismaticTraits.Social.CompetitiveDrive do
  @moduledoc """
  Competitive_drive trait implementation representing an individual's inherent desire to excel and outperform others.

  This trait reflects a tendency toward ambition, assertiveness, and a strong motivation to win, influencing behaviors such as goal setting, risk-taking, and persistence in competitive situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as praise or recognition, boosts the competitive drive as it reinforces success.
      positive: 1.2,
      # Baseline, interactions that neither challenge nor enhance competitiveness.
      neutral: 1.0,
      # Negative interactions, such as criticism, can dampen competitive spirit by introducing doubt.
      negative: 0.8,
      # In conflict, the competitive drive can either be suppressed or misdirected, reducing its effectiveness.
      conflict: 0.7
    },
    competitive_environment: %{
      # High-stakes environments amplify competitive drive as they present opportunities for significant achievement.
      high_stakes: 1.5,
      # A standard competitive environment maintains the baseline motivational level.
      moderate: 1.0,
      # Low-stakes environments slightly diminish competitive drive due to lack of significant rewards.
      low_stakes: 0.9,
      # Non-competitive environments can suppress the competitive drive as there is no outlet for competition.
      non_competitive: 0.7
    },
    social_dynamics: %{
      # Supportive social dynamics encourage and enhance competitive drive by providing a safe yet challenging space.
      supportive: 1.3,
      # Neutral dynamics neither hinder nor enhance competitiveness.
      neutral: 1.0,
      # Antagonistic dynamics can suppress competitive drive due to increased stress and focus on defense rather than performance.
      antagonistic: 0.8,
      # In collaborative settings, competitive drive is maintained as individuals seek to excel while contributing to group success.
      collaborative: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :competitive_drive,
    # Reflects a strong baseline intensity typical of a highly competitive individual
    base_strength: 70,
    description: """
    Competitive_drive represents an individual's intrinsic motivation to surpass others and achieve superiority in various fields.
    It influences behaviors such as strategic thinking, decisive action, and a relentless pursuit of personal and professional goals.
    These individuals often thrive in challenging environments and exhibit a strong desire to win, often pushing themselves and others towards excellence.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Motivational.GoalOriented
    ],
    opposing_traits: [
      PrismaticTraits.Social.CollaborationFocused,
      PrismaticTraits.Emotional.EmpathyDriven,
      PrismaticTraits.Cognitive.CautiousThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_taking,
      :persistence,
      :strategic_planning,
      :assertive_communication
    ],
    prompt_instructions: """
    Express competitive_drive through a blend of assertiveness and strategic insight.

    Specifically:
    - Use confident and decisive language that reflects ambition and determination.
    - Choose words that convey a sense of urgency and purpose.
    - Frame discussions around achieving objectives and surpassing benchmarks.
    - Display enthusiasm and vigor in pursuit of goals.
    - Approach interactions with a focus on performance and results, while remaining respectful of others.
    """,
    state: [
      goal_setting: 0.85,
      risk_taking: 0.75,
      persistence: 0.9,
      strategic_planning: 0.8,
      assertive_communication: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :victory_celebration}) do
    # A victory celebration enhances the competitive drive by reinforcing the rewards of competition, boosting confidence and aspirations.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        persistence: min(1.0, state.persistence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Receiving criticism can temporarily reduce competitive drive as it introduces self-doubt and focuses on personal shortcomings.
    %__MODULE__{
      state
      | goal_setting: max(0.4, state.goal_setting - 0.2),
        assertive_communication: max(0.5, state.assertive_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_challenge}) do
    # A high-stakes challenge significantly boosts competitive drive, as it aligns with the desire to excel in demanding situations.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.2),
        strategic_planning: min(1.0, state.strategic_planning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Collaborative tasks may slightly decrease competitive drive as focus shifts from individual success to group harmony and cooperation.
    %__MODULE__{
      state
      | assertive_communication: max(0.5, state.assertive_communication - 0.1),
        persistence: max(0.6, state.persistence - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.85)
    risk_taking = Map.get(state, :risk_taking, 0.75)
    persistence = Map.get(state, :persistence, 0.9)

    """
    Express competitive_drive by channeling ambition into focused and strategic actions.

    Specifically:
    - Articulate clear and ambitious goals that showcase your drive to excel.
    - Emphasize decisive actions that demonstrate your willingness to take calculated risks.
    - Highlight persistence and resilience in overcoming obstacles to achieve desired outcomes.
    - Maintain a tone of confidence and determination in all communications.
    - Balance assertiveness with respect to foster a competitive yet collaborative environment.
    """
  end
end
