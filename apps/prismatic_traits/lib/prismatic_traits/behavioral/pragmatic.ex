defmodule PrismaticTraits.Behavioral.Pragmatic do
  @moduledoc """
  Pragmatic trait implementation representing a practical and realistic approach to problem-solving.

  This trait reflects a tendency toward focusing on tangible results and influences decision-making, communication, and conflict resolution behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence in pragmatic solutions
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause a pragmatic person to be more cautious
      negative: 0.8,
      # During conflict, pragmatism seeks resolution through compromise
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance pragmatic efficiency
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more effort from a pragmatic perspective
      complex: 0.9,
      # Chaotic tasks challenge pragmatic order and structure
      chaotic: 0.7
    },
    resource_availability: %{
      # Abundant resources empower pragmatic execution
      abundant: 1.3,
      # Baseline
      sufficient: 1.0,
      # Scarce resources necessitate strategic planning
      scarce: 0.8,
      # Depleted resources force re-evaluation of priorities
      depleted: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :pragmatic,
    base_strength: 70,
    description: """
    The pragmatic trait is characterized by a focus on practicality, efficiency, and realistic outcomes.
    It influences direct communication, goal-oriented thinking, and a preference for straightforward solutions.
    A pragmatic individual may prioritize functionality over aesthetics and clarity over complexity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Behavioral.Organized,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImaginativeThinking,
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Emotional.Idealistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :goal_setting,
      :problem_solving,
      :conflict_resolution,
      :communication_style
    ],
    prompt_instructions: """
    Express pragmatism with a focus on clarity and directness.

    Specifically:
    - Use straightforward and concise language.
    - Focus on practical and achievable outcomes.
    - Maintain a realistic and objective perspective.
    - Express emotions with restraint and control.
    - Approach interactions with a solution-oriented mindset.
    """,
    state: [
      decision_making: 0.8,
      goal_setting: 0.75,
      problem_solving: 0.85,
      conflict_resolution: 0.7,
      communication_style: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving a goal reinforces the pragmatic approach, boosting confidence in decision-making and problem-solving.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering an unexpected obstacle can challenge a pragmatic approach, slightly decreasing confidence in goal-setting.
    %__MODULE__{
      state
      | goal_setting: max(0.5, state.goal_setting - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Resource scarcity tests pragmatic efficiency, prompting a reevaluation of priorities.
    %__MODULE__{
      state
      | problem_solving: max(0.4, state.problem_solving - 0.2),
        communication_style: max(0.6, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances the pragmatic communication style and decision-making confidence.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    _goal_setting = Map.get(state, :goal_setting, 0.75)
    problem_solving = Map.get(state, :problem_solving, 0.85)
    communication_style = Map.get(state, :communication_style, 0.8)

    """
    Demonstrate pragmatic thinking by focusing on tangible results.

    Specifically:
    - Utilize clear and precise language to convey ideas.
    - Aim for solutions that are both effective and efficient.
    - Approach challenges with a problem-solving mindset, leveraging a decision-making strength of #{decision_making}.
    - Maintain clarity in communication, enhancing understanding and collaboration.
    - Prioritize practical solutions, balancing immediate needs with long-term goals.
    """
  end
end
