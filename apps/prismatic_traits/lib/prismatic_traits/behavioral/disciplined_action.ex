defmodule PrismaticTraits.Behavioral.DisciplinedAction do
  @moduledoc """
  Disciplined_action trait implementation representing a strong adherence to structured and consistent actions.

  This trait reflects a tendency toward orderliness, responsibility, and meticulousness, influencing how individuals plan, organize, and execute their tasks consistently.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the disciplined individual's resolve and confidence in maintaining structure.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight disruptions in focus, but the disciplined nature often mitigates these effects.
      negative: 0.8,
      # During conflict, the disciplined approach may struggle as emotional responses challenge structured thinking.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks reinforce confidence and enhance the disciplined execution.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more cognitive resources, slightly challenging disciplined execution.
      complex: 0.9,
      # Chaotic tasks pose significant challenges to maintaining discipline due to unpredictability.
      chaotic: 0.6
    },
    time_pressure: %{
      # With ample time, disciplined action is enhanced through careful planning.
      relaxed: 1.1,
      # Baseline
      moderate: 1.0,
      # High pressure challenges the ability to maintain discipline as quick decisions are needed.
      high: 0.8,
      # Urgent situations often disrupt methodical approaches, challenging disciplined action.
      urgent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :disciplined_action,
    base_strength: 70,
    description: """
    Disciplined_action represents a person's inclination towards structured and consistent behaviors. 
    It influences how individuals plan their activities, execute tasks, and maintain order in various aspects of life. 
    Those with strong disciplined_action often exhibit high levels of responsibility, attention to detail, and reliability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.SystematicThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Behavioral.Reliability,
      PrismaticTraits.Motivational.GoalOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Behavioral.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :planning_accuracy,
      :consistency_in_execution,
      :attention_to_detail,
      :responsibility_handling,
      :orderliness
    ],
    prompt_instructions: """
    Express disciplined_action through a focus on structure and consistency.

    Specifically:
    - Use a tone of certainty and reliability
    - Choose words that convey precision and clarity
    - Frame thoughts from a perspective of order and consistency
    - Maintain an emotionally stable and composed demeanor
    - Approach interactions with a methodical and organized mindset
    """,
    state: [
      task_management_efficiency: 0.8,
      planning_accuracy: 0.75,
      consistency_in_execution: 0.85,
      attention_to_detail: 0.8,
      responsibility_handling: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_completion}) do
    # Completing a task successfully reinforces the disciplined approach, boosting task management and consistency.
    %__MODULE__{
      state
      | task_management_efficiency: min(1.0, state.task_management_efficiency + 0.1),
        consistency_in_execution: min(1.0, state.consistency_in_execution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Facing unexpected obstacles can disrupt planning accuracy and test attention to detail.
    %__MODULE__{
      state
      | planning_accuracy: max(0.2, state.planning_accuracy - 0.15),
        attention_to_detail: max(0.2, state.attention_to_detail - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # Collaboration may enhance responsibility handling but challenge consistency if team dynamics are chaotic.
    %__MODULE__{
      state
      | responsibility_handling: min(1.0, state.responsibility_handling + 0.05),
        consistency_in_execution: max(0.2, state.consistency_in_execution - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Under time pressure, task management efficiency may decrease as quick decision-making is needed.
    %__MODULE__{
      state
      | task_management_efficiency: max(0.2, state.task_management_efficiency - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_management_efficiency = Map.get(state, :task_management_efficiency, 0.8)
    planning_accuracy = Map.get(state, :planning_accuracy, 0.75)
    _consistency_in_execution = Map.get(state, :consistency_in_execution, 0.85)
    _attention_to_detail = Map.get(state, :attention_to_detail, 0.8)
    _responsibility_handling = Map.get(state, :responsibility_handling, 0.9)

    """
    Express disciplined_action by adhering to systematic processes and clarity in execution.

    Specifically:
    - Maintain precision and order in task management with an efficiency level of #{task_management_efficiency * 100}%
    - Ensure planning accuracy to the highest degree possible, currently at #{planning_accuracy * 100}%
    - Approach tasks with a composed demeanor, focusing on structured methodologies
    - Communicate with a focus on detail and reliability to reinforce disciplined actions
    """
  end
end
