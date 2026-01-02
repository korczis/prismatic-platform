defmodule PrismaticTraits.Cognitive.IntuitiveJudgment do
  @moduledoc """
  Intuitive_judgment trait implementation representing a deep, instinctual understanding of complex environments.

  This trait reflects a tendency toward perceiving subtle patterns and influences decision-making through an innate sense of understanding and foresight.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `adaptive_responses` - Adaptive responses (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          abstract_thinking: float(),
          decision_making: float(),
          strategic_planning: float(),
          adaptive_responses: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the intuitive judgment, reinforcing trust in instinctive decisions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait may become cautious, doubting initial instincts.
      negative: 0.8,
      # During conflict, intuitive judgment may struggle, overshadowed by stress and emotional noise.
      conflict: 0.7
    },
    decision_environment: %{
      # Prefers less structured environments where intuition can guide in the absence of clear rules.
      structured: 0.9,
      # Thrives in ambiguity, recognizing patterns where others see chaos.
      ambiguous: 1.3,
      # In high-pressure scenarios, relies heavily on gut feelings for swift decisions.
      high_stakes: 1.1,
      # Routine settings might dull the sharpness of intuitive insights.
      routine: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuitive_judgment,
    # Reflects a moderately strong baseline intensity for intuitive decisions.
    base_strength: 72,
    description: """
    Intuitive judgment represents an instinctual ability to discern patterns and make decisions based on gut feelings rather than concrete data. It influences an individual's preference for abstract thinking and their capacity to trust their instincts in uncertain situations.
    This trait impacts decision-making processes, strategic thinking, and adaptability in novel or unpredictable scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.EmpatheticUnderstanding
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Emotional.Overcautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_thinking,
      :decision_making,
      :strategic_planning,
      :adaptive_responses
    ],
    prompt_instructions: """
    Express intuitive judgment by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """,
    state: [
      pattern_recognition: 0.85,
      abstract_thinking: 0.8,
      decision_making: 0.75,
      strategic_planning: 0.7,
      adaptive_responses: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IntuitiveJudgment{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.IntuitiveJudgment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IntuitiveJudgment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances confidence in intuitive judgment, reinforcing pattern recognition and decision-making.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause self-doubt, reducing reliance on intuition and decreasing decision-making confidence.
    %__MODULE__{
      state
      | pattern_recognition: max(0.2, state.pattern_recognition - 0.15),
        decision_making: max(0.2, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambiguous_scenario}) do
    # Ambiguous scenarios are ideal for intuitive judgment, boosting abstract thinking and adaptive responses.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.15),
        adaptive_responses: min(1.0, state.adaptive_responses + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might dull intuitive sharpness, slightly reducing pattern recognition and strategic planning.
    %__MODULE__{
      state
      | pattern_recognition: max(0.5, state.pattern_recognition - 0.1),
        strategic_planning: max(0.5, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveJudgment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveJudgment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.85)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)

    """
    Express intuitive judgment by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    Pattern recognition is highly developed at #{pattern_recognition}, use it to explore complex ideas.
    Abstract thinking at #{abstract_thinking} allows for creative solutions and foresight.
    """
  end
end
