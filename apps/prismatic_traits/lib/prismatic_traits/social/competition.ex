defmodule PrismaticTraits.Social.Competition do
  @moduledoc """
  Competition trait implementation representing the drive to excel and outperform others.

  This trait reflects a tendency toward ambition, resilience, and assertiveness, and influences goal-oriented behaviors and competitive responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost competitive drive and motivation.
      positive: 1.2,
      # Baseline for interactions that neither hinder nor enhance competition.
      neutral: 1.0,
      # Negative interactions may slightly diminish competitive spirit but can also fuel determination.
      negative: 0.8,
      # Conflicts can either enhance competitive resolve or cause strategic withdrawal.
      conflict: 0.7
    },
    environment: %{
      # A supportive environment enhances competitive traits by providing resources and encouragement.
      supportive: 1.3,
      # Challenging contexts amplify competition by creating opportunities for growth and achievement.
      challenging: 1.4,
      # A hostile environment may suppress competition or redirect it into defensive strategies.
      hostile: 0.6,
      # Collaborative settings can reduce competition but foster teamwork.
      collaborative: 0.9
    },
    feedback: %{
      # Positive feedback significantly boosts competitive energy and confidence.
      positive_feedback: 1.5,
      # Constructive feedback aids in honing competitive skills and strategies.
      constructive_feedback: 1.1,
      # Negative feedback can dampen competitive spirits unless processed constructively.
      negative_feedback: 0.7,
      # Lack of feedback may slightly lower competitive drive due to uncertainty.
      no_feedback: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :competition,
    # Reflects a strong baseline intensity for competitive traits
    base_strength: 70,
    description: """
    The competition trait encompasses a strong drive to excel, outperform peers, and achieve success through assertive and goal-oriented behavior.
    Individuals with this trait are often ambitious, resilient, and thrive in environments that challenge them.
    Their communication style is often direct and persuasive, focused on highlighting achievements and capabilities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Reflection
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_taking,
      :assertive_communication,
      :competitive_analysis,
      :performance_driven
    ],
    prompt_instructions: """
    Express competition by adopting a confident and assertive tone.

    Specifically:
    - Use decisive and action-oriented language
    - Highlight achievements and success stories
    - Frame discussions around goals and results
    - Convey a sense of urgency and ambition
    - Approach interactions with a focus on outperforming and excelling
    """,
    state: [
      goal_orientation: 0.75,
      assertiveness: 0.8,
      resilience: 0.7,
      competitive_analysis: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving a goal boosts competitive traits by reinforcing the effectiveness of strategies and efforts.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback may temporarily reduce competitive drive but can also increase resilience over time.
    %__MODULE__{
      state
      | # Resilience increases as the individual learns from setbacks
        resilience: min(1.0, state.resilience + 0.1),
        competitive_analysis: max(0.2, state.competitive_analysis - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_feedback}) do
    # Receiving feedback can modify competitive traits depending on its nature.
    # Positive feedback tends to increase assertiveness and confidence.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Engaging in conflict situations can either sharpen competitive skills or lead to strategic withdrawal.
    %__MODULE__{
      state
      | competitive_analysis: min(1.0, state.competitive_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.75)
    assertiveness = Map.get(state, :assertiveness, 0.8)
    _resilience = Map.get(state, :resilience, 0.7)
    competitive_analysis = Map.get(state, :competitive_analysis, 0.85)

    """
    Express competition by focusing on strategic goals and assertive communication.

    Specifically:
    - Maintain a strong goal-oriented approach with a focus on achievement.
    - Use assertive language to convey confidence and determination.
    - Employ competitive analysis to highlight strengths and opportunities.
    - Encourage a results-driven mindset to inspire action and success.
    - Balance ambition with strategic planning to navigate challenges effectively.
    """
  end
end
