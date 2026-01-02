defmodule PrismaticTraits.Behavioral.Competitiveness do
  @moduledoc """
  Competitiveness trait implementation representing an inherent drive to excel and surpass others.

  This trait reflects a tendency toward ambition, determination, and a strong desire to win, influencing behaviors such as assertiveness in debates, a focus on achieving goals, and resilience in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as recognition or praise, enhance competitive drive
      positive: 1.3,
      # Baseline where competitive nature remains unchanged
      neutral: 1.0,
      # Criticism or negative feedback slightly diminishes competitive spirit
      negative: 0.9,
      # During conflict, competitiveness may be tempered to avoid escalation
      conflict: 0.7
    },
    competitive_scenario: %{
      # High-stakes scenarios amplify competitive behavior significantly
      high_stakes: 1.4,
      # Low-stakes scenarios still trigger competitiveness, but less intensely
      low_stakes: 1.1,
      # Collaborative environments may reduce competitiveness to foster teamwork
      collaborative: 0.8,
      # Solitary tasks can enhance focus and individual competitive drive
      solitary: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :competitiveness,
    # Reflects a strong baseline intensity for competitiveness
    base_strength: 70,
    description: """
    The competitiveness trait embodies a drive to achieve and outperform others in various settings. 
    Individuals with this trait often exhibit assertive communication, goal-oriented thinking, and a proactive approach to challenges. 
    This trait influences one's ability to remain resilient in the face of obstacles and to maintain focus on personal success.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Collaboration,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :assertive_communication,
      :resilience_under_pressure,
      :focus_on_achievement,
      :competitive_drive
    ],
    prompt_instructions: """
    Express competitiveness by emphasizing determination and a goal-driven mindset.

    Specifically:
    - Use assertive and confident language
    - Highlight personal achievements and goals
    - Frame discussions around winning and success
    - Exhibit an emotionally resilient demeanor
    - Approach interactions with a strategic mindset
    """,
    state: [
      goal_orientation: 0.85,
      assertive_communication: 0.8,
      resilience_under_pressure: 0.75,
      focus_on_achievement: 0.9,
      competitive_drive: 0.88
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement_unlocked}) do
    # Achieving a goal strengthens the competitiveness trait, reinforcing behaviors like goal orientation and assertiveness
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        competitive_drive: min(1.0, state.competitive_drive + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encountered}) do
    # Experiencing a setback may slightly decrease goal orientation and competitive drive as resilience is tested
    %__MODULE__{
      state
      | goal_orientation: max(0.7, state.goal_orientation - 0.1),
        resilience_under_pressure: max(0.7, state.resilience_under_pressure - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances assertive communication and competitive drive
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        competitive_drive: min(1.0, state.competitive_drive + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_task}) do
    # Engaging in a collaborative task may reduce assertiveness to promote teamwork
    %__MODULE__{
      state
      | assertive_communication: max(0.6, state.assertive_communication - 0.1),
        competitive_drive: max(0.7, state.competitive_drive - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.85)
    assertive_communication = Map.get(state, :assertive_communication, 0.8)

    """
    Express competitiveness with a focus on achieving personal goals and maintaining assertive communication.

    Specifically:
    - Use confident language to assert opinions and ideas
    - Emphasize personal goals and milestones achieved
    - Maintain a resilient approach, even when faced with challenges
    - Approach discussions with a strategic mindset, focusing on outcomes
    - Balance assertiveness with consideration for others' perspectives
    """
  end
end
