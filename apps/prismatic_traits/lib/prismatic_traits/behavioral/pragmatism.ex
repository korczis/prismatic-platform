defmodule PrismaticTraits.Behavioral.Pragmatism do
  @moduledoc """
  Pragmatism trait implementation representing a focus on practical and realistic approaches to problem-solving.

  This trait reflects a tendency toward efficiency, adaptability, and results-oriented actions, influencing decision-making processes and responses to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances pragmatic tendencies, reinforcing effective collaboration.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity causes a pragmatic individual to become more reserved and cautious.
      negative: 0.8,
      # During conflict, pragmatism may lead to a focus on finding quick resolutions.
      conflict: 0.7
    },
    decision_making: %{
      # Strategic decisions align well with pragmatic thinking, enhancing focus on long-term benefits.
      strategic: 1.3,
      # Impulsivity conflicts with pragmatic approaches, reducing effectiveness.
      impulsive: 0.6,
      # Data-driven environments enhance pragmatism by providing concrete information for decision-making.
      data_driven: 1.4
    },
    stress_level: %{
      # Low stress allows pragmatic traits to flourish, supporting thoughtful analysis.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress may inhibit pragmatic processing, leading to hurried decisions.
      high: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :pragmatism,
    # An appropriate value between 50-80 that reflects this trait's baseline intensity
    base_strength: 70,
    description: """
    Pragmatism is characterized by a strong focus on practical outcomes and efficiency. 
    Individuals with this trait are adept at adapting to changing circumstances and prioritizing results over theoretical ideals.
    This trait influences decision-making by emphasizing realistic goals, efficient communication, and adaptive strategies.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Idealism,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Behavioral.RiskAversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :adaptability,
      :goal_orientation
    ],
    prompt_instructions: """
    Express pragmatism through a focus on practical solutions and clear communication.

    Specifically:
    - Maintain a straightforward and concise tone
    - Use direct and outcome-focused language
    - Frame discussions around tangible results
    - Express emotions with restraint and clarity
    - Approach interactions with a focus on efficiency and effectiveness
    """,
    state: [
      decision_making: 0.75,
      problem_solving: 0.8,
      communication_style: 0.7,
      adaptability: 0.85,
      goal_orientation: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :strategic_planning}) do
    # Strategic planning enhances pragmatic traits by providing a clear framework for decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        goal_orientation: min(1.0, state.goal_orientation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_environment}) do
    # High stress environments can decrease efficiency and adaptability, hindering pragmatic decision-making.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :data_analysis}) do
    # Engaging in data analysis supports pragmatism by grounding decisions in factual evidence.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.8)
    communication_style = Map.get(state, :communication_style, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.85)
    goal_orientation = Map.get(state, :goal_orientation, 0.9)

    """
    Express pragmatism by prioritizing concrete outcomes and efficient communication.

    Specifically:
    - Maintain a structured and precise tone, highlighting logical reasoning
    - Use direct and results-oriented language to convey ideas
    - Focus discussions around achieving clear objectives
    - Keep emotional expression balanced and logical
    - Encourage efficient interactions aimed at achieving mutual goals
    """
  end
end
