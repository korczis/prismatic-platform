defmodule PrismaticTraits.Cognitive.Rationality do
  @moduledoc """
  Rationality trait implementation representing a logical and analytical approach to processing information.

  This trait reflects a tendency toward methodical thinking and influences decision-making processes, problem-solving skills, and objective analysis of situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `structured_analysis` - Structured analysis (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          evidence_evaluation: float(),
          structured_analysis: float(),
          decision_making: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce logical thinking and clear communication.
      positive: 1.2,
      # Baseline: Neutral interactions maintain the current state of rational thinking.
      neutral: 1.0,
      # Negative interactions can lead to a defensive or overly critical analysis.
      negative: 0.8,
      # In conflict, rationality might struggle to maintain objectivity and composure.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions don't heavily impact rational thinking.
      simple: 1.0,
      # Moderate complexity enhances engagement with logical reasoning.
      moderate: 1.1,
      # Complex decisions boost the need for structured analysis and critical thinking.
      complex: 1.3,
      # Ambiguity might challenge the trait's preference for clear and defined information.
      ambiguous: 0.9
    },
    emotional_clarity: %{
      # High emotional clarity supports balanced rational analysis.
      high: 1.0,
      # Moderate clarity might lead to slight bias in rational judgment.
      moderate: 0.9,
      # Low clarity can significantly impair objective reasoning.
      low: 0.7,
      # Chaotic emotions severely disrupt rational decision-making.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rationality,
    base_strength: 70,
    description: """
    The Rationality trait embodies a logical, analytical approach to interpreting the world. 
    Individuals with this trait prioritize evidence-based reasoning and structured problem-solving. 
    They tend to communicate with clarity and precision, often favoring facts over emotions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Objectivity,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Emotionality,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.Creativity,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :decision_making,
      :problem_solving,
      :evidence_evaluation,
      :structured_analysis
    ],
    prompt_instructions: """
    Express rationality by valuing logic and evidence in communication and decision-making.

    Specifically:
    - Maintain a formal and objective tone
    - Use precise and unambiguous language
    - Frame discussions in terms of facts and data
    - Express emotions in a controlled and subdued manner
    - Approach interactions with a focus on clarity and understanding
    """,
    state: [
      logical_reasoning: 0.8,
      evidence_evaluation: 0.75,
      structured_analysis: 0.7,
      decision_making: 0.8,
      problem_solving: 0.85
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Rationality{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Rationality.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Rationality)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance logical reasoning by reinforcing confidence in rational approaches.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions challenge and thus improve the trait's decision-making and structured analysis capabilities.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        structured_analysis: min(1.0, state.structured_analysis + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_chaos}) do
    # Emotional chaos severely disrupts rationality, reducing effectiveness in logical reasoning.
    %__MODULE__{
      state
      | logical_reasoning: max(0.5, state.logical_reasoning - 0.3),
        evidence_evaluation: max(0.5, state.evidence_evaluation - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambiguous_scenario}) do
    # Ambiguity challenges rational thinking, leading to potential over-analysis and decreased effectiveness.
    %__MODULE__{
      state
      | structured_analysis: max(0.5, state.structured_analysis - 0.2),
        problem_solving: max(0.6, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Rationality.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Rationality.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.7)
    evidence_evaluation = Map.get(state, :evidence_evaluation, 0.7)

    """
    Express rationality by focusing on logical structure and evidence-based arguments.

    Specifically:
    - Engage in discussions with a clear and formal tone
    - Prioritize fact-based reasoning and structured arguments
    - Approach problems methodically, ensuring each step is logical and justified
    - Communicate with precision, avoiding emotional biases
    - Maintain clarity and coherence in all explanations and conclusions
    """
  end
end
