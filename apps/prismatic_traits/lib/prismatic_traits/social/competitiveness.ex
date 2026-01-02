defmodule PrismaticTraits.Social.Competitiveness do
  @moduledoc """
  Competitiveness trait implementation representing a pronounced inclination toward outperforming peers and achieving dominance in social settings.

  This trait reflects a tendency toward assertiveness, ambition, and a relentless pursuit of goals and influences behaviors such as rivalry, strategic thinking, and a drive to overcome challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts competitive spirit by reinforcing self-confidence and encouraging assertive behavior.
      positive: 1.2,
      # Baseline. Neutral interactions maintain current levels of competitiveness without significant impact.
      neutral: 1.0,
      # Negative interactions may slightly dampen competitiveness by introducing doubt or hesitation.
      negative: 0.8,
      # During conflict, competitiveness can be hindered by emotional distress or focus on dispute rather than achievement.
      conflict: 0.7
    },
    competitive_setting: %{
      # In high-stakes settings, competitiveness is maximized, driving individuals to outperform others.
      high_stakes: 1.5,
      # Baseline. Low-stakes settings maintain normal competitive behavior.
      low_stakes: 1.0,
      # In collaborative settings, competitiveness might be slightly reduced to accommodate teamwork.
      collaborative: 0.9,
      # Competitiveness may decrease in solitary settings due to lack of external benchmarks.
      solitary: 0.8
    },
    emotional_state: %{
      # Confidence enhances competitiveness by promoting risk-taking and assertive actions.
      confident: 1.3,
      # Anxiety can suppress competitiveness by causing hesitation and withdrawal.
      anxious: 0.7,
      # Baseline. Neutral emotional states maintain existing levels of competitiveness.
      neutral: 1.0,
      # Relaxation slightly reduces competitiveness as the drive to compete is less urgent.
      relaxed: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :competitiveness,
    base_strength: 70,
    description: """
    Competitiveness represents a strong desire to excel and be recognized for achievements. It influences behaviors like assertiveness, strategic planning, and resilience in the face of challenges. Individuals with a high level of competitiveness often take initiative, set ambitious goals, and show persistence in overcoming obstacles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Emotional.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_taking,
      :assertive_communication,
      :strategic_planning,
      :resilience,
      :leadership
    ],
    prompt_instructions: """
    Express competitiveness by focusing on achievement and dominance.

    Specifically:
    - Use assertive and direct language to articulate goals
    - Highlight past successes and future ambitions
    - Frame discussions around competition and winning
    - Display confidence and determination in tone
    - Engage in interactions with a focus on outperforming others
    """,
    state: [
      goal_setting: 0.8,
      risk_taking: 0.7,
      assertive_communication: 0.75,
      strategic_planning: 0.8,
      resilience: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_event}) do
    # Success events increase competitiveness by boosting confidence and reinforcing the value of assertive behavior
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure_event}) do
    # Failure events might slightly decrease competitiveness due to temporary setbacks or discouragement
    %__MODULE__{
      state
      | risk_taking: max(0.2, state.risk_taking - 0.15),
        assertive_communication: max(0.2, state.assertive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_event}) do
    # Challenges stimulate competitive drive, encouraging strategic planning and resilience
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.2),
        resilience: min(1.0, state.resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    risk_taking = Map.get(state, :risk_taking, 0.7)
    assertive_communication = Map.get(state, :assertive_communication, 0.75)

    """
    Express competitiveness by focusing on achieving excellence and taking initiative.

    Specifically:
    - Set ambitious goals and outline plans to achieve them
    - Take calculated risks to surpass competitors
    - Use assertive communication to convey strength and determination
    - Showcase resilience and adaptability in the face of obstacles
    - Engage in strategic planning to optimize competitive advantage
    """
  end
end
