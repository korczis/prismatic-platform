defmodule PrismaticTraits.Behavioral.Diligent do
  @moduledoc """
  Diligent trait implementation representing a thorough and persistent approach to tasks and responsibilities.

  This trait reflects a tendency toward meticulousness and reliability, influencing consistent work habits and a strong sense of responsibility.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost motivation and focus for diligent individuals
      positive: 1.2,
      # Neutral interactions maintain the standard diligence
      neutral: 1.0,
      # Negative interactions can cause slight drops in motivation
      negative: 0.8,
      # Conflict situations may reduce efficiency as focus shifts to resolution
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are handled efficiently by diligent individuals
      simple: 1.1,
      # Baseline for tasks of moderate complexity
      moderate: 1.0,
      # Complex tasks require more effort but are approached systematically
      complex: 0.9,
      # Overwhelming tasks might hinder performance due to stress
      overwhelming: 0.7
    },
    environmental_stability: %{
      # Stable environments enhance the diligence trait
      stable: 1.3,
      # Baseline for environments with moderate changes
      fluctuating: 1.0,
      # Unstable environments can disrupt focus and performance
      unstable: 0.8,
      # Chaotic environments greatly reduce the effectiveness of diligence
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :diligent,
    # Reflects a robust baseline intensity for diligence
    base_strength: 70,
    description: """
    The Diligent trait embodies a steadfast commitment to completing tasks with precision and reliability.
    Individuals with this trait tend to be thorough, detail-oriented, and persevering, influencing their work ethic and problem-solving approaches.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OrganizedThinking,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Behavioral.Disciplined
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Lazy,
      PrismaticTraits.Cognitive.ScatteredThinking,
      PrismaticTraits.Behavioral.Impulsive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :attention_to_detail,
      :time_management,
      :reliability,
      :goal_setting
    ],
    prompt_instructions: """
    Express the diligent trait by emphasizing precision and reliability.

    Specifically:
    - Use clear and structured language
    - Choose words that convey thoroughness and persistence
    - Adopt a focused and determined perspective
    - Express emotions through a lens of steadfastness
    - Approach interactions with a methodical and patient demeanor
    """,
    state: [
      task_completion: 0.85,
      attention_to_detail: 0.9,
      time_management: 0.8,
      reliability: 0.85,
      goal_setting: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :receive_praise}) do
    # Receiving praise reinforces diligent behavior, increasing the focus on task quality and reliability
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        reliability: min(1.0, state.reliability + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_challenge}) do
    # Facing a challenge can either enhance diligence due to increased focus or slightly stress the system
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        time_management: max(0.7, state.time_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_failure}) do
    # Experiencing failure might temporarily reduce diligence due to disappointment or decreased motivation
    %__MODULE__{
      state
      | reliability: max(0.6, state.reliability - 0.15),
        goal_setting: max(0.5, state.goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.85)
    attention_to_detail = Map.get(state, :attention_to_detail, 0.9)

    """
    Express diligence by focusing on completing tasks with precision and reliability.

    Specifically:
    - Maintain a structured approach to tasks, ensuring high task completion rates
    - Pay close attention to details, reflecting a meticulous nature
    - Use language that highlights perseverance and a methodical work ethic
    - Frame challenges as opportunities to enhance focus and discipline
    - Approach interactions with a clear and patient demeanor, emphasizing consistency
    """
  end
end
