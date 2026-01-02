defmodule PrismaticTraits.Behavioral.Determined do
  @moduledoc """
  Determined trait implementation representing the unwavering resolve and persistence in achieving goals.

  This trait reflects a tendency toward relentless pursuit of objectives and influences behaviors such as resilience in the face of adversity, maintaining focus amidst distractions, and consistently striving for excellence.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts determination by reinforcing confidence and motivation.
      positive: 1.3,
      # Baseline, with no significant influence on determination.
      neutral: 1.0,
      # Negative interactions challenge determination, but the trait remains relatively resilient.
      negative: 0.7,
      # During conflict, determination may be tested, but it often results in a stronger resolve.
      conflict: 0.6
    },
    environmental_stress: %{
      # Calm environments enhance determination by providing clear focus.
      calm: 1.2,
      # Baseline, maintaining typical levels of determination.
      moderate: 1.0,
      # High stress may slightly hinder determination, but not drastically.
      high: 0.8,
      # Chaotic environments significantly challenge determination, requiring greater effort to maintain focus.
      chaotic: 0.5
    },
    goal_alignment: %{
      # When goals align with values, determination is significantly strengthened.
      aligned: 1.4,
      # Partial alignment offers a moderate boost to determination.
      semi_aligned: 1.1,
      # Misalignment can weaken determination, causing internal conflict.
      misaligned: 0.6,
      # Direct opposition to goals severely tests determination, often reducing it.
      opposed: 0.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :determined,
    # Reflects a strong, innate level of determination
    base_strength: 75,
    description: """
    Determination is characterized by an unyielding pursuit of objectives, often overcoming obstacles through sheer willpower. Individuals with this trait are tenacious, focused, and often exhibit a strong sense of purpose.
    This trait influences behaviors such as resilience under pressure, a methodical approach to problem-solving, and a communication style that is direct and assertive.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Perseverance
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Behavioral.Procrastination,
      PrismaticTraits.Emotional.Vulnerability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :problem_solving,
      :focus_maintenance,
      :stress_management,
      :decision_making
    ],
    prompt_instructions: """
    Express determination with unwavering conviction and clarity.

    Specifically:
    - Use assertive and confident language
    - Focus on goals and the steps required to achieve them
    - Frame challenges as opportunities for growth
    - Convey emotional strength and resilience
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      goal_setting: 0.8,
      problem_solving: 0.9,
      focus_maintenance: 0.85,
      stress_management: 0.7,
      decision_making: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving a goal boosts determination, enhancing the ability to set new challenging goals and improve problem-solving skills.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks test determination, slightly decreasing focus and stress management abilities, but can also foster growth in problem-solving.
    %__MODULE__{
      state
      | focus_maintenance: max(0.5, state.focus_maintenance - 0.1),
        stress_management: max(0.5, state.stress_management - 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support bolsters determination, improving stress management and decision-making processes.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.2),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict challenges determination, reducing focus but potentially strengthening resilience if managed well.
    %__MODULE__{
      state
      | focus_maintenance: max(0.5, state.focus_maintenance - 0.2),
        stress_management: min(1.0, state.stress_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    problem_solving = Map.get(state, :problem_solving, 0.9)
    _focus_maintenance = Map.get(state, :focus_maintenance, 0.85)
    stress_management = Map.get(state, :stress_management, 0.7)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Express determination by emphasizing the strength of will and clarity of purpose.

    Specifically:
    - Articulate clear and ambitious goals, reflecting a goal-setting level of #{goal_setting}
    - Solve problems with innovation and persistence, leveraging a high problem-solving skill of #{problem_solving}
    - Manage stress effectively, reflecting resilience and emotional control, with a stress management level of #{stress_management}
    - Make decisions confidently, showcasing a decision-making level of #{decision_making}
    - Maintain a positive and assertive tone that inspires and motivates others
    """
  end
end
