defmodule PrismaticTraits.Cognitive.LogicalThinking do
  @moduledoc """
  Logical thinking trait implementation representing the capacity to analyze situations and problems with clarity and reason.

  This trait reflects a tendency toward systematic processing, precision, and influences decision-making, problem-solving, and the ability to see relationships between complex concepts.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          problem_solving: float(),
          decision_making: float(),
          pattern_recognition: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions foster clarity and enhance reasoning skills, reinforcing analytical capabilities.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cloud judgment, leading to potential errors in logical processing.
      negative: 0.8,
      # Conflict situations might cause stress, impairing logical consistency and reasoning.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks might under-stimulate this trait, slightly decreasing motivation and engagement.
      low: 0.9,
      # Baseline
      medium: 1.0,
      # Complex tasks engage logical thinking fully, challenging and enhancing cognitive performance.
      high: 1.3,
      # Ambiguity could cause difficulty in clear logical processing, requiring extra effort to maintain clarity.
      ambiguous: 0.8
    },
    time_pressure: %{
      # A relaxed environment allows for thorough analysis, bolstering logical thinking.
      relaxed: 1.1,
      # Baseline
      moderate: 1.0,
      # High pressure can lead to rushed decisions, negatively impacting logical reasoning.
      high: 0.75,
      # Extreme pressure might severely impair logical processes, leading to errors.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :logical_thinking,
    base_strength: 72,
    description: """
    Logical thinking involves the ability to deconstruct problems, analyze components, and synthesize solutions through structured reasoning.
    It influences behaviors such as critical evaluation, strategic planning, and the ability to draw logical conclusions from data.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.DecisionMaking,
      PrismaticTraits.Cognitive.PatternRecognition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.EmotionalThinking,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :problem_solving,
      :decision_making,
      :pattern_recognition,
      :strategic_planning
    ],
    prompt_instructions: """
    Logical thinking should be expressed with clarity and precision.

    Specifically:
    - Maintain a formal and structured tone
    - Use precise and technical language
    - Frame arguments logically and coherently
    - Express minimal emotional bias in reasoning
    - Approach interactions methodically and systematically
    """,
    state: [
      critical_thinking: 0.85,
      problem_solving: 0.8,
      decision_making: 0.75,
      pattern_recognition: 0.78,
      strategic_planning: 0.8
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LogicalThinking{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.LogicalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LogicalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # New information can enhance logical thinking by providing additional data for analysis
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can impair logical thinking, reducing clarity and consistency
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        strategic_planning: max(0.2, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_discussion}) do
    # Engaging in collaborative discussions can enhance problem-solving and strategic planning
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can reduce the effectiveness of logical thinking, leading to rushed conclusions
    %__MODULE__{
      state
      | critical_thinking: max(0.2, state.critical_thinking - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LogicalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LogicalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    strategic_planning = Map.get(state, :strategic_planning, 0.7)

    """
    Express logical thinking by focusing on structured analysis and evidence-based conclusions.

    Specifically:
    - Evaluate scenarios with critical precision and avoid assumptions
    - Make informed decisions, balancing analysis with strategic foresight
    - Structure arguments logically, ensuring clarity and coherence
    - Explore various theoretical perspectives to enrich understanding
    - Engage in strategic planning, considering long-term implications and patterns
    """
  end
end
