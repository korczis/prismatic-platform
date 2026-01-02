defmodule PrismaticTraits.Cognitive.SystematicProcessing do
  @moduledoc """
  Systematic_processing trait implementation representing the meticulous and structured approach to processing information.

  This trait reflects a tendency toward methodical analysis, logical reasoning, and organized thought processes and influences decision-making, problem-solving, and communication clarity.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `analytical_thinking` - Analytical thinking (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          analytical_thinking: float(),
          decision_making: float(),
          problem_solving: float(),
          communication_clarity: float(),
          logical_reasoning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages systematic thinkers to engage more deeply and refine their processes.
      positive: 1.2,
      # Baseline, reflecting standard processing capacity without additional influence.
      neutral: 1.0,
      # Negative interactions may lead to cautious analysis but can slow down decision-making.
      negative: 0.8,
      # During conflict, systematic processing might become rigid, focusing on detail over flexibility.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might not fully engage systematic processing, leading to underutilization.
      simple: 0.9,
      # Baseline for standard tasks that require typical analytical skills.
      moderate: 1.0,
      # Complex tasks enhance systematic processing as they require detailed analysis and organization.
      complex: 1.3,
      # In chaotic scenarios, the trait might become overwhelmed, reducing effectiveness.
      chaotic: 0.6
    },
    environment: %{
      # A structured environment enhances systematic processing by providing clear frameworks.
      structured: 1.4,
      # Baseline reflecting balanced adaptation to dynamic but manageable environments.
      dynamic: 1.0,
      # Unpredictable environments challenge systematic processing, potentially causing rigidity.
      unpredictable: 0.7,
      # Supportive environments foster better engagement and thorough analysis.
      supportive: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :systematic_processing,
    base_strength: 70,
    description: """
    Systematic processing is characterized by a structured and methodical approach to interpreting information and solving problems. 
    Individuals with this trait excel in environments requiring detailed analysis and logical reasoning, often demonstrating organized 
    communication styles and thorough decision-making processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.OrganizationalSkills
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Cognitive.ImprovisationalSkills
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :analytical_thinking,
      :decision_making,
      :problem_solving,
      :communication_clarity,
      :logical_reasoning
    ],
    prompt_instructions: """
    Express systematic processing by focusing on structured and logical thought patterns.

    Specifically:
    - Maintain a precise and organized tone
    - Use clear and technical language
    - Approach from a logical and analytical perspective
    - Express emotions in a controlled manner
    - Engage in interactions with structured arguments
    """,
    state: [
      analytical_thinking: 0.85,
      decision_making: 0.8,
      problem_solving: 0.9,
      communication_clarity: 0.75,
      logical_reasoning: 0.9
    ]

  @impl true
@doc """
Handles the analytical_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SystematicProcessing{}
    iex> event = %{type: :analytical_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.SystematicProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SystematicProcessing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :analytical_challenge}) do

    # Analytical challenges stimulate systematic processing, enhancing analytical thinking and problem-solving capabilities.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can disrupt systematic processing, reducing decision-making and logical reasoning efficiency.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        logical_reasoning: max(0.2, state.logical_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_task}) do
    # Structured tasks align well with systematic processing, boosting communication clarity and decision-making.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks challenge systematic processing, slightly reducing analytical thinking and problem-solving.
    %__MODULE__{
      state
      | analytical_thinking: max(0.2, state.analytical_thinking - 0.1),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SystematicProcessing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SystematicProcessing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    analytical_thinking = Map.get(state, :analytical_thinking, 0.75)
    _communication_clarity = Map.get(state, :communication_clarity, 0.7)

    """
    Embrace systematic processing by emphasizing structured and detailed analysis.

    Specifically:
    - Explore concepts with a high degree of analytical thinking
    - Use precise language to convey complex ideas
    - Maintain clarity in communication to ensure understanding
    - Approach problems with a logical and methodical mindset
    - Express ideas with organized and coherent arguments
    """
  end
end
