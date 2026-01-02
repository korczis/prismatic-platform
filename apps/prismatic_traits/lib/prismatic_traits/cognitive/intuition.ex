defmodule PrismaticTraits.Cognitive.Intuition do
  @moduledoc """
  Intuition trait implementation representing an innate ability to perceive and understand abstract patterns and concepts without the need for explicit reasoning.

  This trait reflects a tendency toward making quick, sometimes subconscious connections and influences decision-making, creativity, and problem-solving by relying on gut feelings and insights.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `rapid_decision_making` - Rapid decision making (0.0 to 1.0)
  - `innovative_problem_solving` - Innovative problem solving (0.0 to 1.0)
  - `emotional_insight` - Emotional insight (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          rapid_decision_making: float(),
          innovative_problem_solving: float(),
          emotional_insight: float(),
          abstract_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance intuitive thinking by opening up emotional pathways and receptiveness to new ideas
      positive: 1.2,
      # Baseline scenario with no significant influence on intuition
      neutral: 1.0,
      # Negative interactions may cloud intuitive judgment, reducing its effectiveness due to emotional interference
      negative: 0.8,
      # During conflict, intuition may be hindered as stress and discord distract from internal insights
      conflict: 0.7
    },
    environment: %{
      # A familiar environment can bolster intuitive responses due to comfort and confidence
      familiar: 1.1,
      # Unfamiliar settings may initially dampen intuition but can also stimulate new perspectives
      unfamiliar: 0.9,
      # Chaos can overwhelm and disrupt intuitive processing
      chaotic: 0.7,
      # A serene environment enhances clarity and focus, allowing intuition to flourish
      serene: 1.3
    },
    task_type: %{
      # Creative tasks naturally align with intuitive strengths, boosting performance
      creative: 1.4,
      # Analytical tasks may challenge intuitive strengths, requiring more deliberate thought
      analytical: 0.8,
      # Routine tasks have a neutral effect on intuition
      routine: 1.0,
      # Strategic tasks benefit from intuition by connecting disparate concepts into cohesive plans
      strategic: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuition,
    base_strength: 70,
    description: """
    Intuition is the cognitive trait that enables individuals to understand and interpret situations with limited information, often relying on subconscious processing and pattern recognition.
    This trait influences behaviors such as creative problem-solving, rapid decision-making, and innovative thinking by allowing one to see beyond the obvious and anticipate future possibilities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Skepticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :rapid_decision_making,
      :innovative_problem_solving,
      :emotional_insight,
      :abstract_thinking
    ],
    prompt_instructions: """
    Express intuition by embracing abstract and conceptual thinking while trusting gut feelings and subconscious insights.

    Specifically:
    - Maintain a fluid and open-ended tone, encouraging exploration
    - Use language that emphasizes possibilities and potential
    - Frame thoughts from a holistic and integrative perspective
    - Convey emotions subtly, reflecting on deeper insights
    - Approach interactions with openness to new ideas and perspectives
    """,
    state: [
      pattern_recognition: 0.85,
      rapid_decision_making: 0.75,
      innovative_problem_solving: 0.8,
      emotional_insight: 0.9,
      abstract_thinking: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Intuition{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Intuition.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Intuition)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in intuitive insights, enhancing pattern recognition and emotional insight
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        emotional_insight: min(1.0, state.emotional_insight + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :analytical_challenge}) do
    # Analytical challenges may slightly reduce reliance on intuition, as logical reasoning is prioritized
    %__MODULE__{
      state
      | rapid_decision_making: max(0.5, state.rapid_decision_making - 0.1),
        abstract_thinking: max(0.5, state.abstract_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks enhance intuitive processing, promoting innovative problem-solving and abstract thinking
    %__MODULE__{
      state
      | innovative_problem_solving: min(1.0, state.innovative_problem_solving + 0.15),
        abstract_thinking: min(1.0, state.abstract_thinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts may cause stress, temporarily reducing intuitive clarity and emotional insight
    %__MODULE__{
      state
      | pattern_recognition: max(0.4, state.pattern_recognition - 0.15),
        emotional_insight: max(0.4, state.emotional_insight - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Intuition.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Intuition.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.85)
    rapid_decision_making = Map.get(state, :rapid_decision_making, 0.75)
    _innovative_problem_solving = Map.get(state, :innovative_problem_solving, 0.8)
    _emotional_insight = Map.get(state, :emotional_insight, 0.9)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.7)

    """
    For the best expression of intuition, focus on connecting abstract ideas and recognizing patterns.

    Specifically:
    - Encourage exploration of abstract concepts and potential outcomes
    - Trust in initial insights while remaining open to new information
    - Frame ideas within a broad context to uncover hidden connections
    - Use nuanced language to express complex thoughts and feelings
    - Approach decisions with confidence in intuitive judgment, especially when rapid decision-making is essential
    """
  end
end
