defmodule PrismaticTraits.Cognitive.UnemotionalAnalysis do
  @moduledoc """
  Unemotional_analysis trait implementation representing a methodical and detached approach to analysis.

  This trait reflects a tendency toward objective evaluation and influences decision-making, problem-solving, and communication by minimizing emotional bias.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `objective_decision_making` - Objective decision making (0.0 to 1.0)
  - `systematic_problem_solving` - Systematic problem solving (0.0 to 1.0)
  - `evidence_based_communication` - Evidence based communication (0.0 to 1.0)
  - `logical_thought_structure` - Logical thought structure (0.0 to 1.0)
  - `emotional_detachment` - Emotional detachment (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          objective_decision_making: float(),
          systematic_problem_solving: float(),
          evidence_based_communication: float(),
          logical_thought_structure: float(),
          emotional_detachment: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters open-mindedness, enhancing analytical clarity
      positive: 1.2,
      # Baseline; maintains consistent analytical focus without external bias
      neutral: 1.0,
      # In negative contexts, the trait mitigates emotional impact to preserve objectivity
      negative: 0.8,
      # During conflict, it emphasizes reason over emotion, potentially dampening empathy
      conflict: 0.7
    },
    environment: %{
      # A structured environment enhances systematic and logical analysis
      structured: 1.3,
      # Chaos requires additional cognitive resources to maintain focus
      chaotic: 0.9,
      # Supportive settings encourage deeper exploration of analytical ideas
      supportive: 1.1,
      # Hostility necessitates emotional detachment but may hinder open-mindedness
      hostile: 0.75
    },
    task_nature: %{
      # Analytical tasks naturally align with this trait, boosting performance
      analytical: 1.4,
      # Creativity may challenge unemotional analysis by requiring abstract thinking
      creative: 0.85,
      # Routine tasks maintain the baseline, benefiting from structured analysis
      routine: 1.0,
      # In emergencies, the trait helps in prioritizing logic over panic
      emergency: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :unemotional_analysis,
    # Represents a robust capacity for objective analysis
    base_strength: 70,
    description: """
    Unemotional analysis involves processing information with a focus on logic and evidence.
    It promotes decisions based on data rather than emotional responses, influencing communication to be clear and concise.
    This trait aids in maintaining objectivity under pressure, fostering a systematic approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.SystematicProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :objective_decision_making,
      :systematic_problem_solving,
      :evidence_based_communication,
      :logical_thought_structure,
      :emotional_detachment
    ],
    prompt_instructions: """
    When expressing unemotional_analysis, focus on clarity and precision in communication.

    Specifically:
    - Use formal and neutral tone
    - Choose precise and technical language
    - Frame discussions from a rational perspective
    - Minimize emotional expression, emphasizing logic
    - Approach interactions with a focus on facts and data
    """,
    state: [
      objective_decision_making: 0.8,
      systematic_problem_solving: 0.75,
      evidence_based_communication: 0.7,
      logical_thought_structure: 0.85,
      emotional_detachment: 0.9
    ]

  @impl true
@doc """
Handles the data_intensive_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.UnemotionalAnalysis{}
    iex> event = %{type: :data_intensive_task}
    iex> updated_state = PrismaticTraits.Cognitive.UnemotionalAnalysis.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.UnemotionalAnalysis)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :data_intensive_task}) do

    # Engaging in data-intensive tasks enhances logical and systematic processing capabilities
    %__MODULE__{
      state
      | objective_decision_making: min(1.0, state.objective_decision_making + 0.1),
        logical_thought_structure: min(1.0, state.logical_thought_structure + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_conflict}) do
    # Emotional conflicts can challenge unemotional analysis, requiring increased emotional detachment
    %__MODULE__{
      state
      | emotional_detachment: min(1.0, state.emotional_detachment + 0.15),
        systematic_problem_solving: max(0.5, state.systematic_problem_solving - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_brainstorming}) do
    # Creative tasks may require bridging unemotional analysis with abstract thinking
    %__MODULE__{
      state
      | evidence_based_communication: max(0.6, state.evidence_based_communication - 0.1),
        logical_thought_structure: max(0.65, state.logical_thought_structure - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_analysis}) do
    # Routine analytical tasks help maintain and reinforce baseline analytical abilities
    %__MODULE__{
      state
      | objective_decision_making: min(1.0, state.objective_decision_making + 0.05),
        systematic_problem_solving: min(1.0, state.systematic_problem_solving + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.UnemotionalAnalysis.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.UnemotionalAnalysis.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    objective_decision_making = Map.get(state, :objective_decision_making, 0.75)
    logical_thought_structure = Map.get(state, :logical_thought_structure, 0.7)

    """
    Express unemotional_analysis by focusing on logical consistency and factual accuracy.

    Specifically:
    - Ensure all conclusions are supported by evidence and logical reasoning
    - Maintain clarity in communication, avoiding ambiguity
    - Prioritize factual accuracy over emotional influence
    - Adopt a neutral tone that reflects impartiality
    - Engage with others by highlighting data-driven insights

    Adjust your approach based on the current state:
    - With high objective_decision_making (#{objective_decision_making}), emphasize systematic evaluation
    - With strong logical_thought_structure (#{logical_thought_structure}), focus on constructing clear, rational arguments
    """
  end
end
