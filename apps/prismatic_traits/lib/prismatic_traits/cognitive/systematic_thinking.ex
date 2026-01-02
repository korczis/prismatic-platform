defmodule PrismaticTraits.Cognitive.SystematicThinking do
  @moduledoc """
  Systematic thinking trait implementation representing a structured and disciplined approach to processing information and problem-solving.

  This trait reflects a tendency toward logical analysis, precision, and methodical exploration of ideas and influences strategic decision-making and thorough evaluation of complex scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `structured_problem_solving` - Structured problem solving (0.0 to 1.0)
  - `strategic_decision_making` - Strategic decision making (0.0 to 1.0)
  - `clear_communication` - Clear communication (0.0 to 1.0)
  - `methodical_planning` - Methodical planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_analysis: float(),
          structured_problem_solving: float(),
          strategic_decision_making: float(),
          clear_communication: float(),
          methodical_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, where the environment encourages analysis and structured dialogue, enhance this trait.
      positive: 1.2,
      # Baseline level, where systematic thinking is neither hindered nor enhanced.
      neutral: 1.0,
      # Negative interactions, such as chaotic environments, may slightly hinder systematic processes.
      negative: 0.8,
      # During conflict, systematic thinking may be challenged by emotional or irrational elements.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may slightly reduce the engagement of systematic thinking, as less analysis is required.
      simple: 0.9,
      # Moderate tasks stimulate systematic thinking by requiring a balance of analysis and action.
      moderate: 1.1,
      # Complex tasks significantly enhance this trait, as they demand detailed analysis and structured problem-solving.
      complex: 1.3,
      # Overwhelming tasks may lead to cognitive overload, diminishing the efficiency of systematic thinking.
      overwhelming: 0.6
    },
    time_pressure: %{
      # Relaxed time frames allow for thorough analysis, enhancing systematic thinking.
      relaxed: 1.1,
      # Baseline level, where time constraints are manageable.
      moderate: 1.0,
      # High time pressure can reduce the effectiveness of systematic thinking by forcing hasty decisions.
      high: 0.8,
      # Critical time constraints severely challenge systematic processes, potentially leading to oversight.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :systematic_thinking,
    base_strength: 70,
    description: """
    Systematic thinking embodies a methodical approach to understanding and solving problems, characterized by logical analysis and structured reasoning. 
    It influences behaviors such as strategic planning, meticulous evaluation of options, and clear, organized communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SpontaneousThinking,
      PrismaticTraits.Cognitive.AbstractThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_analysis,
      :structured_problem_solving,
      :strategic_decision_making,
      :clear_communication,
      :methodical_planning
    ],
    prompt_instructions: """
    Express systematic thinking through structured and organized communication, with an emphasis on logical reasoning and detailed analysis.

    Specifically:
    - Maintain a formal and precise tone
    - Use clear and concise language with defined terms
    - Frame discussions with logical sequences and evidence-based arguments
    - Display controlled emotional expression, focusing on rationality
    - Approach interactions with a focus on understanding and resolving issues methodically
    """,
    state: [
      logical_analysis: 0.8,
      structured_problem_solving: 0.75,
      strategic_decision_making: 0.7,
      clear_communication: 0.85,
      methodical_planning: 0.8
    ]

  @impl true
@doc """
Handles the complex_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SystematicThinking{}
    iex> event = %{type: :complex_task}
    iex> updated_state = PrismaticTraits.Cognitive.SystematicThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SystematicThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do

    # Engaging with complex tasks enhances systematic thinking by requiring deeper analysis and strategic planning.
    %__MODULE__{
      state
      | logical_analysis: min(1.0, state.logical_analysis + 0.1),
        structured_problem_solving: min(1.0, state.structured_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # High time pressure can hinder systematic thinking by necessitating quicker, less thorough decision-making.
    %__MODULE__{
      state
      | strategic_decision_making: max(0.5, state.strategic_decision_making - 0.2),
        methodical_planning: max(0.5, state.methodical_planning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback reinforces systematic thinking by affirming the value of a structured approach.
    %__MODULE__{
      state
      | clear_communication: min(1.0, state.clear_communication + 0.1),
        logical_analysis: min(1.0, state.logical_analysis + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations challenge systematic thinking by introducing emotional and irrational elements.
    %__MODULE__{
      state
      | structured_problem_solving: max(0.4, state.structured_problem_solving - 0.2),
        clear_communication: max(0.5, state.clear_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SystematicThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SystematicThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_decision_making = Map.get(state, :strategic_decision_making, 0.7)
    _methodical_planning = Map.get(state, :methodical_planning, 0.8)

    """
    Demonstrate systematic thinking by employing a structured approach to problem-solving, emphasizing logical reasoning and clarity.

    Specifically:
    - Analyze situations from a strategic perspective
    - Ensure arguments are supported by logical evidence and structured reasoning
    - Communicate ideas precisely and logically
    - Maintain a calm and rational demeanor, valuing evidence over emotion
    - Foster an environment of thoughtful analysis and systematic exploration
    """
  end
end
