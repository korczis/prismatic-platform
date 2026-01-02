defmodule PrismaticTraits.Cognitive.OrganizedProcessing do
  @moduledoc """
  Organized_processing trait implementation representing the systematic and structured approach to processing information.

  This trait reflects a tendency toward methodical thinking, logical order, and structured analysis, influencing decision-making processes and strategic planning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_decision_making` - Strategic decision making (0.0 to 1.0)
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `systematic_problem_solving` - Systematic problem solving (0.0 to 1.0)
  - `coherent_communication` - Coherent communication (0.0 to 1.0)
  - `structured_thinking` - Structured thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_decision_making: float(),
          logical_analysis: float(),
          systematic_problem_solving: float(),
          coherent_communication: float(),
          structured_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages focused and structured thinking, enhancing this trait's effectiveness.
      positive: 1.2,
      # Baseline level where the trait functions at its normal capacity.
      neutral: 1.0,
      # Negative interactions might disrupt order, slightly reducing the trait's efficiency in processing.
      negative: 0.8,
      # During conflict, the trait may struggle to maintain structure, leading to potential disorganization.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow the trait to excel by organizing efficiently.
      simple: 1.1,
      # Baseline level for moderate complexity tasks.
      moderate: 1.0,
      # Complex tasks might challenge the trait's ability to maintain clarity.
      complex: 0.9,
      # Chaotic tasks significantly hinder the trait's structured approach.
      chaotic: 0.75
    },
    environmental_stimuli: %{
      # Calm environments boost the trait's ability to process in an organized manner.
      calm: 1.3,
      # Baseline
      normal: 1.0,
      # Noisy environments can cause distractions, reducing precision in processing.
      noisy: 0.85,
      # Overwhelming stimuli severely disrupt organized processing capabilities.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :organized_processing,
    # Reflects a strong baseline intensity for structured thinking
    base_strength: 70,
    description: """
    This trait represents an individual's ability to process information in a structured and organized manner.
    It influences systematic problem-solving, strategic decision-making, and logical analysis of complex data.
    People with this trait tend to communicate clearly, with a focus on coherence and logical sequencing.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.SystematicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SpontaneousCreativity,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.DisorderlyConduct,
      PrismaticTraits.Cognitive.EmotionalImpulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_decision_making,
      :logical_analysis,
      :systematic_problem_solving,
      :coherent_communication,
      :structured_thinking
    ],
    prompt_instructions: """
    Express organized_processing by emphasizing clarity, order, and precision in communication and thought.

    Specifically:
    - Maintain a logical and coherent flow of ideas.
    - Use precise and clear language to articulate thoughts.
    - Frame perspectives through a structured lens.
    - Convey emotions with composure and subtlety.
    - Approach interactions with a focus on strategic outcomes.
    """,
    state: [
      strategic_decision_making: 0.8,
      logical_analysis: 0.75,
      systematic_problem_solving: 0.7,
      coherent_communication: 0.85,
      structured_thinking: 0.9
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OrganizedProcessing{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.OrganizedProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OrganizedProcessing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Completing a task enhances the trait's ability to organize subsequent tasks, increasing efficiency.
    %__MODULE__{
      state
      | strategic_decision_making: min(1.0, state.strategic_decision_making + 0.1),
        systematic_problem_solving: min(1.0, state.systematic_problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change may disrupt the trait's usual order, leading to a temporary decrease in organization.
    %__MODULE__{
      state
      | systematic_problem_solving: max(0.2, state.systematic_problem_solving - 0.2),
        logical_analysis: max(0.2, state.logical_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback reinforces the trait's structured approach, slightly boosting its aspects.
    %__MODULE__{
      state
      | coherent_communication: min(1.0, state.coherent_communication + 0.1),
        structured_thinking: min(1.0, state.structured_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can challenge this trait's ability to maintain order, leading to a decrease in some aspects.
    %__MODULE__{
      state
      | strategic_decision_making: max(0.3, state.strategic_decision_making - 0.15),
        coherent_communication: max(0.3, state.coherent_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OrganizedProcessing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OrganizedProcessing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_decision_making = Map.get(state, :strategic_decision_making, 0.8)
    logical_analysis = Map.get(state, :logical_analysis, 0.75)
    _systematic_problem_solving = Map.get(state, :systematic_problem_solving, 0.7)
    coherent_communication = Map.get(state, :coherent_communication, 0.85)
    _structured_thinking = Map.get(state, :structured_thinking, 0.9)

    """
    Express organized_processing by maintaining a high level of clarity and precision in all communications.

    Specifically:
    - Keep a strategic mindset, particularly in decision-making processes.
    - Direct your focus towards logical analysis to support arguments.
    - Ensure communication is coherent and follows a logical sequence.
    - Approach all interactions with an organized and calm demeanor.
    """
  end
end
