defmodule PrismaticTraits.Cognitive.Analyzing do
  @moduledoc """
  Analyzing trait implementation representing the capacity for deep, logical examination and evaluation of information.

  This trait reflects a tendency toward critical thinking, pattern recognition, and logical reasoning, influencing behaviors such as decision-making, problem-solving, and structured communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `structured_communication` - Structured communication (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          pattern_recognition: float(),
          problem_solving: float(),
          structured_communication: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters confidence and encourages deeper analysis, enhancing this trait.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can cause distraction and reduce focus, slightly dampening analytical abilities.
      negative: 0.8,
      # Conflict situations may trigger stress, which can impede clear analytical thinking and logical reasoning.
      conflict: 0.7
    },
    task_complexity: %{
      # Baseline, as simple tasks do not challenge analytical depth.
      simple: 1.0,
      # Moderate complexity encourages a deeper dive into analysis, enhancing this trait.
      moderate: 1.1,
      # High complexity tasks demand and thus boost analytical capabilities.
      complex: 1.3,
      # Ambiguity can create uncertainty, slightly reducing analytical efficiency as clarity is sought.
      ambiguous: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analyzing,
    # Reflects a strong baseline intensity for analysis and logical reasoning
    base_strength: 70,
    description: """
    The Analyzing trait represents a deep-seated ability to evaluate and synthesize information critically and logically.
    It influences behaviors such as detailed problem-solving, structured communication, and methodical decision-making.
    Individuals with this trait tend to dissect complex information into manageable parts and approach tasks with a systematic mindset.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :pattern_recognition,
      :problem_solving,
      :structured_communication,
      :decision_making
    ],
    prompt_instructions: """
    Express analyzing by focusing on abstract concepts and patterns.

    Specifically:
    - Adopt a formal and precise tone, using technical language where appropriate
    - Use terminology that reflects a deep understanding of the subject matter
    - Frame discussions from a logical and objective perspective
    - Minimize emotional expression to maintain clarity and objectivity
    - Approach interactions with an emphasis on evidence-based reasoning
    """,
    state: [
      logical_reasoning: 0.8,
      pattern_recognition: 0.75,
      problem_solving: 0.85,
      structured_communication: 0.8,
      decision_making: 0.7
    ]

  @impl true
@doc """
Handles the complex_task_solved event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Analyzing{}
    iex> event = %{type: :complex_task_solved}
    iex> updated_state = PrismaticTraits.Cognitive.Analyzing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Analyzing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_task_solved}) do

    # Solving a complex task boosts confidence in analytical capabilities, enhancing key aspects.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.15),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :decision_made_under_pressure}) do
    # Making decisions under pressure can challenge and slightly reduce analytical clarity.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        logical_reasoning: max(0.6, state.logical_reasoning - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_negative_feedback}) do
    # Negative feedback can momentarily affect confidence, reducing analytical precision.
    %__MODULE__{
      state
      | structured_communication: max(0.6, state.structured_communication - 0.1),
        logical_reasoning: max(0.7, state.logical_reasoning - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Analyzing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Analyzing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)
    structured_communication = Map.get(state, :structured_communication, 0.8)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express analyzing by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance, ensuring logical coherence and structured argumentation
    """
  end
end
