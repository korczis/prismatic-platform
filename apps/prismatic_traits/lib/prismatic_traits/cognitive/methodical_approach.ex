defmodule PrismaticTraits.Cognitive.MethodicalApproach do
  @moduledoc """
  Methodical_approach trait implementation representing a structured and disciplined cognitive style.

  This trait reflects a tendency toward systematic thinking and influences behaviors such as planning and analytical problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `organization` - Organization (0.0 to 1.0)
  - `planning` - Planning (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          decision_making: float(),
          organization: float(),
          planning: float(),
          logical_reasoning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the logical and structured thinking process.
      positive: 1.2,
      # Baseline, maintains current methodical processing levels.
      neutral: 1.0,
      # Negative interactions may disrupt focus, slightly reducing systematic effectiveness.
      negative: 0.8,
      # During conflict, the tendency to overanalyze can lead to decision paralysis.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks may cause underutilization of methodical skills.
      simple: 0.9,
      # Baseline, moderate tasks benefit most from structured approaches.
      moderate: 1.0,
      # Complex tasks enhance the use of methodical strategies for problem-solving.
      complex: 1.3,
      # In chaotic situations, the trait struggles to find order, reducing effectiveness.
      chaotic: 0.6
    },
    familiarity: %{
      # Familiar contexts allow for efficient application of methodical processes.
      familiar: 1.1,
      # Unfamiliar contexts may require adaptation, slightly lowering methodical effectiveness.
      unfamiliar: 0.9,
      # New situations challenge the trait's reliance on established methods.
      new: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :methodical_approach,
    # An appropriate value reflecting the trait's baseline intensity
    base_strength: 70,
    description: """
    The methodical_approach trait embodies a preference for structured, logical, and systematic thinking.
    It influences behaviors such as planning, organizing, and analytical problem-solving, often leading to meticulous execution.
    This trait fosters a preference for clarity and order, making individuals adept at breaking down complex problems.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.SpontaneousAction,
      PrismaticTraits.Cognitive.FlexibleAdaptation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :organization,
      :planning,
      :logical_reasoning
    ],
    prompt_instructions: """
    Express methodical_approach by focusing on systematic and logical thought processes.

    Specifically:
    - Maintain a structured tone with clear, logical sequences
    - Use precise and formal language to convey ideas
    - Frame perspectives with evidence-based reasoning
    - Express emotions in a controlled and deliberate manner
    - Approach interactions with a focus on order and precision
    """,
    state: [
      problem_solving: 0.8,
      decision_making: 0.75,
      organization: 0.9,
      planning: 0.85,
      logical_reasoning: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.MethodicalApproach{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.MethodicalApproach.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.MethodicalApproach)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in methodical processes, enhancing effectiveness
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :tight_deadline}) do
    # A tight deadline may induce stress, reducing the effectiveness of planning and organization
    %__MODULE__{
      state
      | planning: max(0.3, state.planning - 0.2),
        organization: max(0.4, state.organization - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge the trait's adaptability, slightly reducing decision-making confidence
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        problem_solving: max(0.6, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    # Complex challenges engage the trait fully, enhancing problem-solving and planning
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        planning: min(1.0, state.planning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.MethodicalApproach.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.MethodicalApproach.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.8)
    planning = Map.get(state, :planning, 0.85)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)

    """
    Express methodical_approach by focusing on structured analysis and logical progression.

    Specifically:
    - Analyze problems with a focus on systematic problem solving
    - Establish clear plans and adhere to well-defined processes
    - Utilize logical reasoning to support arguments and decisions
    - Communicate with precision and structured clarity
    - Maintain a disciplined and orderly approach to interactions
    """
  end
end
