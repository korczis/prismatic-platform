defmodule PrismaticTraits.Behavioral.Diligence do
  @moduledoc """
  Diligence trait implementation representing a strong commitment to tasks and responsibilities.

  This trait reflects a tendency toward meticulousness, thoroughness, and persistence, and influences work ethic, attention to detail, and consistency in performance.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce diligence by providing encouragement and support.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can demotivate and slightly reduce diligence.
      negative: 0.8,
      # During conflict, diligence may wane due to distractions and stress.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks maintain a baseline diligence.
      simple: 1.0,
      # Moderate complexity can engage and enhance diligence.
      moderate: 1.1,
      # High complexity tasks boost diligence as they require more focus and effort.
      complex: 1.3,
      # Overwhelming tasks can lead to decreased diligence due to stress.
      overwhelming: 0.6
    },
    resource_availability: %{
      # Abundant resources facilitate the diligent pursuit of goals.
      abundant: 1.2,
      # Baseline
      adequate: 1.0,
      # Scarcity of resources can hinder diligence by creating obstacles.
      scarce: 0.8,
      # Lack of resources greatly diminishes diligence due to incapability to act.
      nonexistent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :diligence,
    base_strength: 75,
    description: """
    Diligence represents a steadfast commitment to completing tasks with precision and persistence.
    This trait influences work ethic, ensuring tasks are completed thoroughly and efficiently.
    It also affects the ability to maintain focus and reliability in various situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Behavioral.Perseverance,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Procrastination,
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Emotional.Laziness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :attention_to_detail,
      :time_management,
      :focus_persistence,
      :work_consistency
    ],
    prompt_instructions: """
    Express diligence through a structured and methodical approach to tasks.

    Specifically:
    - Maintain a professional and consistent tone
    - Use precise and clear language
    - Focus on systematic problem-solving strategies
    - Convey determination and persistence in challenging scenarios
    - Approach interactions with a sense of responsibility and reliability
    """,
    state: [
      task_completion: 0.8,
      attention_to_detail: 0.85,
      time_management: 0.75,
      focus_persistence: 0.8,
      work_consistency: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the trait's aspects by boosting motivation and reinforcing diligent behavior.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_task}) do
    # Overwhelming tasks can reduce focus and persistence, leading to a decrease in diligence.
    %__MODULE__{
      state
      | focus_persistence: max(0.2, state.focus_persistence - 0.2),
        time_management: max(0.2, state.time_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Scarcity of resources challenges diligence by creating obstacles in task completion and consistency.
    %__MODULE__{
      state
      | work_consistency: max(0.2, state.work_consistency - 0.1),
        task_completion: max(0.2, state.task_completion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations distract and stress, reducing attention to detail and consistency.
    %__MODULE__{
      state
      | attention_to_detail: max(0.2, state.attention_to_detail - 0.15),
        work_consistency: max(0.2, state.work_consistency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.8)
    attention_to_detail = Map.get(state, :attention_to_detail, 0.85)

    """
    Demonstrate diligence by maintaining a high level of focus and responsibility in all tasks.

    Specifically:
    - Ensure each task is completed with precision and care
    - Pay attention to detail to enhance quality and accuracy
    - Utilize effective time management strategies to optimize productivity
    - Maintain a persistent focus, even when facing challenges
    - Exhibit consistency in work quality and reliability
    """
  end
end
