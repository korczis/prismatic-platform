defmodule PrismaticTraits.Cognitive.SequentialThinking do
  @moduledoc """
  Sequential thinking trait implementation representing a structured and linear approach to processing information.

  This trait reflects a tendency toward logical progression, step-by-step problem-solving, and influences methodical planning and organization.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_progression` - Logical progression (0.0 to 1.0)
  - `methodical_planning` - Methodical planning (0.0 to 1.0)
  - `step_by_step_analysis` - Step by step analysis (0.0 to 1.0)
  - `structured_problem_solving` - Structured problem solving (0.0 to 1.0)
  - `linear_communication` - Linear communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_progression: float(),
          methodical_planning: float(),
          step_by_step_analysis: float(),
          structured_problem_solving: float(),
          linear_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and clarity, bolstering linear reasoning and step-by-step analysis.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Sequential thinkers may become less efficient in reasoning when faced with negativity, as it disrupts their logical flow.
      negative: 0.8,
      # Conflicts can cause significant disruptions, as sequential thinkers may struggle to adapt to rapidly changing dynamics.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks can be processed more efficiently, enhancing the sequential order and clarity in approach.
      simple: 1.1,
      # Baseline complexity
      moderate: 1.0,
      # High complexity might slow down processing as each segment needs careful, linear analysis.
      complex: 0.9,
      # Chaotic tasks are challenging, greatly hindering sequential processing abilities.
      chaotic: 0.6
    },
    time_pressure: %{
      # Sufficient time allows for optimal sequential processing and thorough analysis.
      relaxed: 1.2,
      # Baseline pressure
      moderate: 1.0,
      # High pressure can disrupt orderly thinking, leading to potential errors in sequential steps.
      high: 0.8,
      # Critical pressure hampers sequential thinkers significantly, as they struggle to maintain order under stress.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :sequential_thinking,
    # Reflects a moderately strong baseline intensity for structured thinking
    base_strength: 70,
    description: """
    Sequential thinking represents a preference for structured, logical processing of information.
    This trait influences behaviors such as methodical planning, step-by-step problem-solving, and a preference for clear, linear communication.
    Typically, individuals with this trait excel in environments that reward systematic and organized approaches to tasks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.OrganizedThinking,
      PrismaticTraits.Cognitive.Planning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_progression,
      :methodical_planning,
      :step_by_step_analysis,
      :structured_problem_solving,
      :linear_communication
    ],
    prompt_instructions: """
    Express sequential thinking by organizing thoughts in a clear and logical sequence.

    Specifically:
    - Maintain a formal and precise tone
    - Use clear and direct language to convey ideas
    - Approach problems with a step-by-step methodology
    - Emphasize logical order and structure in explanations
    - Prefer systematic interactions that follow a predictable pattern
    """,
    state: [
      logical_progression: 0.8,
      methodical_planning: 0.75,
      step_by_step_analysis: 0.85,
      structured_problem_solving: 0.8,
      linear_communication: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SequentialThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SequentialThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SequentialThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces the sequential thinking process, enhancing logical progression and structured problem-solving.
    %__MODULE__{
      state
      | logical_progression: min(1.0, state.logical_progression + 0.1),
        structured_problem_solving: min(1.0, state.structured_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can disrupt the sequential flow, reducing efficiency in structured problem-solving.
    %__MODULE__{
      state
      | methodical_planning: max(0.2, state.methodical_planning - 0.1),
        linear_communication: max(0.2, state.linear_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can lead to errors in step-by-step analysis, as sequential thinkers might feel rushed.
    %__MODULE__{
      state
      | step_by_step_analysis: max(0.2, state.step_by_step_analysis - 0.15),
        logical_progression: max(0.2, state.logical_progression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks demand detailed attention, potentially enhancing methodical planning if managed well.
    %__MODULE__{
      state
      | methodical_planning: min(1.0, state.methodical_planning + 0.1),
        structured_problem_solving: min(1.0, state.structured_problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SequentialThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SequentialThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_progression = Map.get(state, :logical_progression, 0.7)
    _methodical_planning = Map.get(state, :methodical_planning, 0.6)

    """
    Express sequential thinking by emphasizing logical order and clarity.

    Specifically:
    - Utilize a linear approach to present ideas coherently
    - Focus on maintaining organized and methodical communication
    - Ensure that each step logically follows the previous one
    - Highlight clear, unambiguous reasoning in explanations
    - Encourage a formal, precise tone throughout the discussion
    """
  end
end
