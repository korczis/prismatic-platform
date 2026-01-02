defmodule PrismaticTraits.Behavioral.Determination do
  @moduledoc """
  Determination trait implementation representing a persistent drive to achieve goals despite obstacles.

  This trait reflects a tendency toward resilience and perseverance and influences goal-oriented behaviors and responses under challenging circumstances.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive reinforcement enhances determination, providing motivation and energy.
      positive: 1.2,
      # Baseline response, determination remains steady without external influence.
      neutral: 1.0,
      # Negative feedback can slightly deter determination, introducing doubt or hesitation.
      negative: 0.8,
      # In conflict, determination may waver as focus shifts to resolution over goal achievement.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can allow for clearer focus and enhanced determination.
      low: 1.1,
      # Baseline stress level maintains determination without major impact.
      moderate: 1.0,
      # High stress can impede determination, leading to potential burnout or distraction.
      high: 0.6,
      # Critical stress levels significantly diminish determination, necessitating coping strategies.
      critical: 0.5
    },
    resource_availability: %{
      # With abundant resources, determination is fueled by the ability to act freely.
      abundant: 1.3,
      # Baseline resource availability maintains determination at its normal level.
      sufficient: 1.0,
      # Scarcity of resources challenges determination, requiring creative problem-solving.
      scarce: 0.7,
      # When resources are depleted, determination struggles to sustain momentum.
      depleted: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :determination,
    # Reflects a strong and consistent baseline of determination
    base_strength: 75,
    description: """
    Determination is the unwavering commitment to achieve goals regardless of obstacles encountered. 
    It influences behaviors such as persistence, resilience, and the ability to overcome setbacks. 
    Individuals with a strong determination trait often exhibit a focused and disciplined approach to tasks and challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Behavioral.Perseverance,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Apathy,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.Indecisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :problem_solving,
      :stress_management,
      :focus_and_attention,
      :task_completion
    ],
    prompt_instructions: """
    Express determination by demonstrating a steadfast commitment to objectives even in the face of adversity.

    Specifically:
    - Maintain a confident and assertive tone
    - Use decisive and action-oriented language
    - Frame challenges as opportunities for growth
    - Convey a sense of resilience and optimism
    - Focus on constructive and forward-thinking interactions
    """,
    state: [
      goal_orientation: 0.9,
      problem_solving: 0.85,
      stress_management: 0.75,
      focus_and_attention: 0.8,
      task_completion: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achieve_goal}) do
    # Achieving a goal reinforces determination, boosting confidence and focus for future tasks.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        task_completion: min(1.0, state.task_completion + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback might momentarily decrease determination, requiring recalibration of efforts.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1),
        stress_management: max(0.2, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_boost}) do
    # A sudden increase in resources can enhance determination by allowing more freedom to pursue goals.
    %__MODULE__{
      state
      | focus_and_attention: min(1.0, state.focus_and_attention + 0.1),
        goal_orientation: min(1.0, state.goal_orientation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can diminish determination, necessitating coping mechanisms to maintain focus.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        focus_and_attention: max(0.2, state.focus_and_attention - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.9)
    _problem_solving = Map.get(state, :problem_solving, 0.85)
    stress_management = Map.get(state, :stress_management, 0.75)
    _focus_and_attention = Map.get(state, :focus_and_attention, 0.8)
    task_completion = Map.get(state, :task_completion, 0.9)

    """
    Express determination by showcasing a strong commitment to achieving goals even amidst difficulties.

    Specifically:
    - Maintain a confident tone that reflects a high level of goal orientation and task completion
    - Use language that is decisive and action-oriented
    - Frame challenges as opportunities for growth, emphasizing resilience
    - Highlight stress management techniques to maintain focus
    - Encourage constructive and forward-thinking communication to inspire perseverance in others
    """
  end
end
