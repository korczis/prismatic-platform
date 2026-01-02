defmodule PrismaticTraits.Behavioral.Perseverance do
  @moduledoc """
  Perseverance trait implementation representing the unwavering drive to achieve goals despite challenges.

  This trait reflects a tendency toward resilience, determination, and influences the ability to persist in the face of obstacles, maintain focus on long-term objectives, and sustain effort over time.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce perseverance by boosting morale and encouragement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may temporarily dampen perseverance but often lead to a stronger resolve.
      negative: 0.7,
      # During conflict, perseverance can manifest as stubbornness or a refusal to back down.
      conflict: 0.6
    },
    task_difficulty: %{
      # Easier tasks provide quick wins that enhance confidence and perseverance.
      easy: 1.1,
      # Baseline
      moderate: 1.0,
      # Challenging tasks stimulate perseverance by engaging problem-solving skills.
      challenging: 1.4,
      # Overwhelming tasks may initially reduce perseverance but can be overcome with strategic planning.
      overwhelming: 0.9
    },
    emotional_state: %{
      # An optimistic emotional state significantly boosts perseverance.
      optimistic: 1.5,
      # Calmness aids in maintaining focus and perseverance.
      calm: 1.2,
      # Anxiety can hinder perseverance by creating doubt and distraction.
      anxious: 0.8,
      # Frustration may temporarily reduce perseverance but can be channeled into determination.
      frustrated: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :perseverance,
    base_strength: 75,
    description: """
    Perseverance is the relentless pursuit of goals despite difficulties or delays in success. It embodies a robust internal motivation that drives individuals to overcome setbacks and maintain effort toward long-term achievements. This trait influences persistence in tasks, goal-oriented thinking, and communicative resilience.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Emotional.SelfRegulation,
      PrismaticTraits.Behavioral.Determination
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Behavioral.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_achievement,
      :stress_management,
      :focus_sustainability,
      :motivational_resilience,
      :problem_solving
    ],
    prompt_instructions: """
    Express perseverance by demonstrating unwavering commitment to overcoming challenges.

    Specifically:
    - Use a determined and resolute tone.
    - Choose words that emphasize strength and endurance.
    - Frame discussions from a goal-focused perspective.
    - Express emotions with controlled intensity.
    - Approach interactions with a solution-oriented mindset.
    """,
    state: [
      goal_achievement: 0.85,
      stress_management: 0.75,
      focus_sustainability: 0.8,
      motivational_resilience: 0.9,
      problem_solving: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :goal_met}) do
    # Achieving a goal reinforces perseverance, boosting confidence and motivation for future tasks.
    %__MODULE__{
      state
      | goal_achievement: min(1.0, state.goal_achievement + 0.1),
        motivational_resilience: min(1.0, state.motivational_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback can initially decrease perseverance, but often leads to strategic recalibration.
    %__MODULE__{
      state
      | focus_sustainability: max(0.5, state.focus_sustainability - 0.2),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encouragement_received}) do
    # Receiving encouragement boosts perseverance by enhancing morale and motivation.
    %__MODULE__{
      state
      | motivational_resilience: min(1.0, state.motivational_resilience + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations test perseverance, often leading to increased problem-solving activity.
    %__MODULE__{
      state
      | stress_management: max(0.5, state.stress_management - 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_achievement = Map.get(state, :goal_achievement, 0.85)
    _stress_management = Map.get(state, :stress_management, 0.75)
    motivational_resilience = Map.get(state, :motivational_resilience, 0.9)
    focus_sustainability = Map.get(state, :focus_sustainability, 0.8)

    """
    Demonstrate perseverance by maintaining a strong, forward-looking approach.

    Specifically:
    - Highlight successes to reinforce goal-driven behavior.
    - Maintain a steady focus on long-term objectives.
    - Use a positive and motivational tone to inspire action.
    - Encourage strategic thinking and resilience in overcoming obstacles.
    - Communicate with clarity and encouragement to support perseverance in others.
    """
  end
end
