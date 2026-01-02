defmodule PrismaticTraits.Behavioral.SystematicApproach do
  @moduledoc """
  Systematic_approach trait implementation representing a methodical and organized way of thinking and acting.

  This trait reflects a tendency toward structured thinking, planning, and consistency, and influences decision-making, problem-solving, and interaction styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances focus and clarity, encouraging structured engagement.
      positive: 1.2,
      # Baseline, neutral interactions maintain a steady systematic approach.
      neutral: 1.0,
      # Negative interactions might disrupt systematic thinking, leading to reduced efficiency.
      negative: 0.8,
      # During conflict, maintaining a systematic approach becomes challenging, reducing effectiveness.
      conflict: 0.7
    },
    environment: %{
      # A stable environment enhances the ability to apply a systematic approach effectively.
      stable: 1.3,
      # A chaotic environment disrupts the systematic approach, reducing its effectiveness.
      chaotic: 0.7,
      # Collaborative settings foster a supportive framework for systematic planning.
      collaborative: 1.2,
      # Competitive settings might challenge the systematic approach, requiring adaptation.
      competitive: 0.9
    },
    task_type: %{
      # Routine tasks benefit greatly from a systematic approach, enhancing efficiency.
      routine: 1.4,
      # Complex tasks require a systematic approach to manage multifaceted challenges.
      complex: 1.1,
      # Creative tasks may feel constrained by a systematic approach, reducing flexibility.
      creative: 0.8,
      # Urgent tasks challenge the systematic approach, requiring rapid adjustments.
      urgent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :systematic_approach,
    base_strength: 70,
    description: """
    The systematic_approach trait represents a structured, methodical way of processing information and tackling tasks. 
    Individuals with this trait excel in planning, organizing, and executing tasks with attention to detail and consistency.
    They influence environments by promoting order, dependability, and clarity in communication and problem-solving approaches.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Behavioral.Discipline,
      PrismaticTraits.Cognitive.Planning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Behavioral.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :decision_making,
      :problem_solving,
      :communication_clarity,
      :planning_skills
    ],
    prompt_instructions: """
    Express the systematic_approach trait with precision and structure.

    Specifically:
    - Use clear and concise language.
    - Avoid emotional language; stick to facts and logical sequences.
    - Frame discussions around logical steps and processes.
    - Convey a calm and composed demeanor.
    - Approach interactions with a focus on achieving clarity and understanding.
    """,
    state: [
      task_management: 0.8,
      decision_making: 0.75,
      problem_solving: 0.7,
      communication_clarity: 0.85,
      planning_skills: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence in systematic methods, increasing task management efficiency.
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_pressure}) do
    # Deadline pressure might cause stress, slightly decreasing planning skills and decision-making quality.
    %__MODULE__{
      state
      | planning_skills: max(0.2, state.planning_skills - 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # New challenges engage problem-solving but may initially decrease efficiency in task management.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        task_management: max(0.2, state.task_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks enhance systematic skills, increasing planning and decision-making efficacy.
    %__MODULE__{
      state
      | planning_skills: min(1.0, state.planning_skills + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_management = Map.get(state, :task_management, 0.8)
    planning_skills = Map.get(state, :planning_skills, 0.9)

    """
    Emphasize the systematic_approach by prioritizing structured problem-solving and methodical planning.

    Specifically:
    - Maintain a focus on logical, step-by-step processes.
    - Utilize clear, factual language devoid of ambiguity.
    - Highlight the importance of planning and preparation.
    - Ensure calm, collected communication, especially when under pressure.
    - Foster an environment of reliability and orderliness.
    """
  end
end
