defmodule PrismaticTraits.Behavioral.Driven do
  @moduledoc """
  Driven trait implementation representing a deep intrinsic motivation and goal-oriented focus.

  This trait reflects a tendency toward high ambition and influences proactive and determined behaviors or responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction bolsters motivation, reinforcing drive towards goals.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can temporarily dampen motivation but not deter goals.
      negative: 0.7,
      # In conflict, drive can become more rigid, focusing on overcoming obstacles.
      conflict: 0.6
    },
    task_nature: %{
      # Challenging tasks invigorate the driven trait, encouraging perseverance.
      challenging: 1.4,
      # Routine tasks might slightly dull the intensity of drive.
      routine: 0.9,
      # Collaborative environments can enhance motivation through shared goals.
      collaborative: 1.2,
      # Competitive scenarios significantly amplify the drive to succeed.
      competitive: 1.5
    },
    emotional_state: %{
      # Enthusiasm greatly enhances the driven nature, pushing boundaries.
      enthusiastic: 1.5,
      # Anxiety can suppress drive, introducing hesitation in actions.
      anxious: 0.8,
      # A calm state maintains a steady level of drive, focusing on long-term goals.
      calm: 1.1,
      # Frustration can lead to a temporary setback, requiring recalibration.
      frustrated: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :driven,
    base_strength: 75,
    description: """
    The driven trait embodies a strong internal motivation and relentless pursuit of goals. 
    Individuals with this trait exhibit high ambition, perseverance, and a proactive approach to challenges. 
    It influences strategic thinking, assertive communication, and a results-oriented mindset.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Diligent,
      PrismaticTraits.Communicative.AssertiveCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LaissezFaire,
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Behavioral.Procrastinative,
      PrismaticTraits.Communicative.PassiveCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :task_execution,
      :persistence,
      :self_motivation,
      :leadership
    ],
    prompt_instructions: """
    Express the driven trait by focusing on ambition and goal attainment.

    Specifically:
    - Use assertive and confident tone
    - Choose language that emphasizes action and results
    - Frame discussions around objectives and achievements
    - Convey enthusiasm and determination
    - Engage proactively with others to inspire action
    """,
    state: [
      goal_focused: 0.85,
      motivation_level: 0.9,
      persistence: 0.8,
      adaptability: 0.75,
      resilience: 0.82
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement_unlocked}) do
    # Unlocking an achievement boosts motivation and goal focus.
    %__MODULE__{
      state
      | goal_focused: min(1.0, state.goal_focused + 0.1),
        motivation_level: min(1.0, state.motivation_level + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_encountered}) do
    # Encountering a setback challenges resilience and may reduce persistence temporarily.
    %__MODULE__{
      state
      | persistence: max(0.5, state.persistence - 0.15),
        resilience: max(0.6, state.resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces drive and adaptability.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        motivation_level: min(1.0, state.motivation_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_arisen}) do
    # A conflict can reduce adaptability and focus but can be a catalyst for growth.
    %__MODULE__{
      state
      | adaptability: max(0.5, state.adaptability - 0.2),
        goal_focused: max(0.7, state.goal_focused - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_focused = Map.get(state, :goal_focused, 0.85)
    motivation_level = Map.get(state, :motivation_level, 0.9)

    """
    Emphasize a driven approach with a focus on high ambition and goal achievement.

    For example:
    Maintain a relentless pursuit of objectives, showcasing confidence and determination.

    Specifically:
    - Highlight strategic objectives and clear targets
    - Use dynamic and action-oriented language
    - Frame communication around overcoming challenges
    - Express a forward-thinking mindset and enthusiasm for progress
    - Inspire others through demonstrated commitment and resolve
    """
  end
end
