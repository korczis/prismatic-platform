defmodule PrismaticTraits.Cognitive.Diligence do
  @moduledoc """
  Diligence trait implementation representing a strong commitment to careful and persistent effort.

  This trait reflects a tendency toward thoroughness, attention to detail, and a methodical approach to tasks. It influences work habits, problem-solving strategies, and responses to challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_completion` - Task completion (0.0 to 1.0)
  - `focus_and_concentration` - Focus and concentration (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `quality_control` - Quality control (0.0 to 1.0)
  - `work_ethic` - Work ethic (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_completion: float(),
          focus_and_concentration: float(),
          problem_solving: float(),
          quality_control: float(),
          work_ethic: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the diligent individual's motivation and focus.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative feedback may cause temporary distraction but not derailment.
      negative: 0.8,
      # During conflict, the focus might shift from task to resolution, slightly reducing diligence.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks benefit from the methodical nature of diligence.
      routine: 1.1,
      # Complex tasks are a natural fit, as diligence thrives on solving intricate problems.
      complex: 1.3,
      # Urgency might lead to perceived shortcuts, slightly affecting thoroughness.
      urgent: 0.9,
      # Ambiguity requires adaptability, which may not align with a diligent approach.
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :diligence,
    # Reflects a strong baseline intensity for persistence and detail-orientation
    base_strength: 72,
    description: """
    Diligence embodies a keen dedication to completing tasks with precision and persistence. 
    It influences behaviors such as meticulous planning, persistence in the face of obstacles, 
    and an unwavering commitment to quality and thoroughness in all endeavors.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Cognitive.Discipline,
      PrismaticTraits.Cognitive.DetailOriented
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Distraction,
      PrismaticTraits.Cognitive.Laziness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :focus_and_concentration,
      :problem_solving,
      :quality_control,
      :work_ethic
    ],
    prompt_instructions: """
    Express diligence by maintaining a persistent and detail-oriented approach to all tasks.

    Specifically:
    - Adopt a structured and methodical tone
    - Use precise and technical language
    - Frame discussions with a focus on process and outcomes
    - Convey calm and steady emotional undertones
    - Engage in interactions with a focus on thorough understanding and completeness
    """,
    state: [
      task_completion: 0.85,
      focus_and_concentration: 0.9,
      problem_solving: 0.8,
      quality_control: 0.88,
      work_ethic: 0.92
    ]

  @impl true
@doc """
Handles the successful_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Diligence{}
    iex> event = %{type: :successful_completion}
    iex> updated_state = PrismaticTraits.Cognitive.Diligence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Diligence)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_completion}) do

    # A successful completion of a task boosts the confidence and reinforces the diligent approach.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.1),
        work_ethic: min(1.0, state.work_ethic + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambiguous_task}) do
    # Ambiguity challenges diligence and may temporarily lower focus and problem-solving efficacy.
    %__MODULE__{
      state
      | focus_and_concentration: max(0.6, state.focus_and_concentration - 0.2),
        problem_solving: max(0.6, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances motivation and reinforces quality control aspects.
    %__MODULE__{
      state
      | quality_control: min(1.0, state.quality_control + 0.1),
        work_ethic: min(1.0, state.work_ethic + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :tight_deadline}) do
    # Tight deadlines may stress the importance of completion over meticulousness, affecting quality control.
    %__MODULE__{
      state
      | quality_control: max(0.7, state.quality_control - 0.1),
        task_completion: min(1.0, state.task_completion + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Diligence.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Diligence.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_completion = Map.get(state, :task_completion, 0.85)
    focus_and_concentration = Map.get(state, :focus_and_concentration, 0.9)

    """
    Express diligence by emphasizing a structured approach to tasks, ensuring thoroughness and precision.

    Specifically:
    - Maintain a calm and methodical tone, reflecting task completion at #{Float.round(task_completion * 100)}% efficiency
    - Use precise and technical language to highlight focus and concentration, currently at #{Float.round(focus_and_concentration * 100)}%
    - Frame communications with an emphasis on process and detailed outcomes
    - Convey a steady and assured emotional undertone
    - Approach interactions with an emphasis on thorough understanding and completeness
    """
  end
end
