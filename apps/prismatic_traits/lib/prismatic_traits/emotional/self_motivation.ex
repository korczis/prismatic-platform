defmodule PrismaticTraits.Emotional.SelfMotivation do
  @moduledoc """
  Self-motivation trait implementation representing an individual's intrinsic drive to achieve goals and pursue personal growth.

  This trait reflects a tendency toward persistence, resilience, and proactive behavior, influencing one’s ability to maintain focus and enthusiasm in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster self-motivation by providing encouragement and support.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen self-motivation, leading to self-doubt.
      negative: 0.7,
      # Conflict may challenge self-motivation, causing distraction and decreased focus.
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks increase motivation by providing quick wins and boosts in confidence.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may decrease motivation due to potential overwhelm or frustration.
      complex: 0.8,
      # Overwhelming tasks significantly decrease motivation, leading to potential burnout.
      overwhelming: 0.6
    },
    emotional_state: %{
      # Optimism greatly enhances self-motivation by fostering a positive outlook on outcomes.
      optimistic: 1.4,
      # Baseline
      balanced: 1.0,
      # Anxiety can reduce motivation by introducing fear of failure.
      anxious: 0.7,
      # Discouragement severely impacts motivation, often leading to withdrawal from tasks.
      discouraged: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_motivation,
    base_strength: 70,
    description: """
    Self-motivation is the internal force that propels individuals to pursue their goals and aspirations with energy and commitment. 
    It influences behaviors such as goal-setting, persistence in the face of challenges, and the ability to self-regulate emotions and actions. 
    Those with high self-motivation often exhibit a proactive approach to overcoming obstacles and a strong resilience to setbacks.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.GoalOrientation,
      PrismaticTraits.Behavioral.Proactivity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :task_initiation,
      :persistence_under_pressure,
      :emotional_regulation,
      :intrinsic_motivation
    ],
    prompt_instructions: """
    Express self-motivation by emphasizing determination and a forward-thinking mindset.

    Specifically:
    - Use an enthusiastic and hopeful tone to convey optimism.
    - Choose words that inspire and encourage action.
    - Frame challenges as opportunities for growth and learning.
    - Express emotions with confidence and positivity.
    - Approach interactions with encouragement and constructive feedback.
    """,
    state: [
      goal_setting: 0.8,
      task_initiation: 0.75,
      persistence_under_pressure: 0.85,
      emotional_regulation: 0.7,
      intrinsic_motivation: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achieved_goal}) do
    # Achieving a goal significantly boosts self-motivation, reinforcing the cycle of goal-setting and task initiation.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        intrinsic_motivation: min(1.0, state.intrinsic_motivation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_failure}) do
    # Facing failure might challenge self-motivation but also presents an opportunity for learning and emotional regulation.
    %__MODULE__{
      state
      | persistence_under_pressure: max(0.5, state.persistence_under_pressure - 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_encouragement}) do
    # Receiving encouragement from others enhances motivation and readiness to initiate new tasks.
    %__MODULE__{
      state
      | task_initiation: min(1.0, state.task_initiation + 0.2),
        intrinsic_motivation: min(1.0, state.intrinsic_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experienced_burnout}) do
    # Experiencing burnout can severely impact motivation and emotional regulation, often requiring recovery time.
    %__MODULE__{
      state
      | goal_setting: max(0.4, state.goal_setting - 0.3),
        emotional_regulation: max(0.3, state.emotional_regulation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    intrinsic_motivation = Map.get(state, :intrinsic_motivation, 0.9)

    """
    Express self-motivation by focusing on your inner drive and the power of setting clear goals.

    Specifically:
    - Maintain a hopeful and determined tone, regardless of setbacks.
    - Use language that inspires both yourself and others, highlighting personal growth.
    - Frame challenges as stepping stones towards greater achievements.
    - Draw on your intrinsic motivation to fuel perseverance and resilience.
    - Encourage an environment where positive reinforcement fosters collective motivation.
    """
  end
end
