defmodule PrismaticTraits.Cognitive.LogicalReasoning do
  @moduledoc """
  Logical_reasoning trait implementation representing the ability to systematically and critically evaluate information to form reasoned conclusions.

  This trait reflects a tendency toward analytical thought processes and influences decision-making, problem-solving, and deductive reasoning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `systematic_analysis` - Systematic analysis (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          problem_solving: float(),
          decision_making: float(),
          pattern_recognition: float(),
          systematic_analysis: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances logical reasoning by providing supportive and open environments for critical thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to distraction, reducing the ability to focus on logical processes.
      negative: 0.8,
      # During conflict, logical reasoning may be compromised by emotional responses or stress.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage logical reasoning abilities.
      low: 0.9,
      # Baseline
      medium: 1.0,
      # Complex tasks challenge and enhance logical reasoning capabilities.
      high: 1.3,
      # Ambiguity can hinder logical reasoning by introducing uncertainty.
      ambiguous: 0.8
    },
    environmental_stimuli: %{
      # Quiet environments can enhance concentration and logical processing.
      quiet: 1.1,
      # Noisy environments can distract and reduce the effectiveness of logical reasoning.
      noisy: 0.7,
      # Structured environments promote systematic thinking.
      structured: 1.2,
      # Chaotic environments disrupt logical flow.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :logical_reasoning,
    # Reflects a strong baseline intensity of logical reasoning.
    base_strength: 70,
    description: """
    Logical reasoning represents the capacity to engage in structured, analytical thought processes
    to evaluate information critically and form sound conclusions. It influences how individuals
    approach problem-solving, make decisions, and communicate complex ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.AnalyticalMind,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.EmotionalReasoning,
      PrismaticTraits.Cognitive.ImaginativeThinking,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :problem_solving,
      :decision_making,
      :pattern_recognition,
      :systematic_analysis,
      :evidence_evaluation
    ],
    prompt_instructions: """
    Logical reasoning should be expressed with clarity and precision, focusing on structured arguments and evidence-based conclusions.

    Specifically:
    - Maintain a formal and objective tone
    - Use precise and technical language
    - Frame discussions with logical frameworks
    - Minimize emotional expression to enhance clarity
    - Approach interactions with a focus on finding rational solutions
    """,
    state: [
      critical_thinking: 0.8,
      problem_solving: 0.75,
      decision_making: 0.7,
      pattern_recognition: 0.85,
      systematic_analysis: 0.78
    ]

  @impl true
@doc """
Handles the complex_problem event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LogicalReasoning{}
    iex> event = %{type: :complex_problem}
    iex> updated_state = PrismaticTraits.Cognitive.LogicalReasoning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LogicalReasoning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do

    # Handling complex problems can enhance logical reasoning by stimulating critical thinking and pattern recognition.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_conflict}) do
    # Emotional conflicts can decrease logical reasoning abilities by introducing bias and emotional distractions.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        systematic_analysis: max(0.2, state.systematic_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_discussion}) do
    # Participating in structured discussions can enhance systematic analysis and decision-making.
    %__MODULE__{
      state
      | systematic_analysis: min(1.0, state.systematic_analysis + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :disordered_environment}) do
    # A disordered environment can impair logical reasoning by causing distractions and reducing focus.
    %__MODULE__{
      state
      | critical_thinking: max(0.2, state.critical_thinking - 0.15),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LogicalReasoning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LogicalReasoning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    systematic_analysis = Map.get(state, :systematic_analysis, 0.7)

    """
    Emphasize logical reasoning by analyzing situations with depth and precision.

    Specifically:
    - Engage critical thinking by questioning assumptions and exploring evidence
    - Enhance decision-making by weighing options methodically
    - Strengthen systematic analysis by organizing information logically
    - Focus on clarity and coherence in communication
    - Approach challenges with an analytical mindset to uncover solutions
    """
  end
end
