defmodule PrismaticTraits.Cognitive.LinearProcessing do
  @moduledoc """
  Linear_processing trait implementation representing a structured and sequential approach to cognitive tasks.

  This trait reflects a tendency toward methodical thinking, emphasizing step-by-step processes and logical progression. It influences behaviors such as structured problem-solving and a preference for clear, linear narratives.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `structured_communication` - Structured communication (0.0 to 1.0)
  - `detail_recognition` - Detail recognition (0.0 to 1.0)
  - `sequential_thinking` - Sequential thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          logical_reasoning: float(),
          structured_communication: float(),
          detail_recognition: float(),
          sequential_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances focus and methodical processing for this trait
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can disrupt linear thought processes, reducing efficacy
      negative: 0.8,
      # During conflict, this trait may struggle with maintaining a step-by-step approach
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enable this trait to shine with clear sequential steps
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity can induce overwhelm, challenging linear processing capabilities
      complex: 0.9,
      # Chaotic tasks disrupt the ordered approach, significantly hindering performance
      chaotic: 0.6
    },
    information_flow: %{
      # A steady flow of information suits this trait, allowing for orderly processing
      steady: 1.2,
      # Baseline
      intermittent: 1.0,
      # Sporadic information flow can lead to confusion and disrupt linear processing
      sporadic: 0.8,
      # Overwhelming information flow drastically reduces this trait's effectiveness
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :linear_processing,
    # This value reflects a strong baseline intensity for linear processing
    base_strength: 70,
    description: """
    The linear_processing trait embodies a strong preference for methodical, step-by-step cognitive approaches. It influences behaviors such as structured problem-solving, logical reasoning, and preference for clear, linear narratives. Individuals with this trait excel in environments where methodical and organized thinking is valued.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.SystematicThinking,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.IntuitiveProcessing
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :logical_reasoning,
      :structured_communication,
      :detail_recognition,
      :sequential_thinking
    ],
    prompt_instructions: """
    Express linear_processing by focusing on clarity, structure, and logical order.

    Specifically:
    - Use precise and methodical language
    - Ensure arguments are presented sequentially and logically
    - Avoid abstract or vague expressions
    - Maintain a balanced and calm emotional tone
    - Approach interactions with a focus on clarity and order
    """,
    state: [
      problem_solving: 0.8,
      logical_reasoning: 0.75,
      structured_communication: 0.7,
      detail_recognition: 0.85,
      sequential_thinking: 0.9
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LinearProcessing{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.LinearProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LinearProcessing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Completing a task boosts confidence in methodical approach, enhancing problem-solving and logical reasoning
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # An unexpected outcome can challenge the predictability desired by linear processors, reducing confidence
    %__MODULE__{
      state
      | structured_communication: max(0.2, state.structured_communication - 0.1),
        sequential_thinking: max(0.2, state.sequential_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :information_overload}) do
    # Overload of information disrupts order, impacting detail recognition and sequential thinking
    %__MODULE__{
      state
      | detail_recognition: max(0.2, state.detail_recognition - 0.15),
        sequential_thinking: max(0.2, state.sequential_thinking - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_planning}) do
    # Successful planning reinforces the value of a linear approach, boosting confidence in sequential thinking
    %__MODULE__{
      state
      | sequential_thinking: min(1.0, state.sequential_thinking + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LinearProcessing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LinearProcessing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.7)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.65)

    """
    Express linear_processing by emphasizing methodical and sequential thinking.

    Specifically:
    - Present arguments with logical progression and clarity
    - Focus on structured and detail-oriented communication
    - Maintain a calm and precise tone in addressing complex issues
    - Encourage orderly discussions that prioritize logical flow and coherence
    - Utilize methodical language that supports a linear problem-solving approach
    """
  end
end
