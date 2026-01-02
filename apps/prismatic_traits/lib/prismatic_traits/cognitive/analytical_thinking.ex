defmodule PrismaticTraits.Cognitive.AnalyticalThinking do
  @moduledoc """
  Analytical_thinking trait implementation representing a proclivity for logical reasoning, critical evaluation, and systematic problem-solving.

  This trait reflects a tendency toward rational analysis, pattern recognition, and influences behaviors such as meticulous decision-making and strategic planning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          pattern_recognition: float(),
          evidence_evaluation: float(),
          logical_reasoning: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances focus and clarity, boosting analytical capabilities.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause distractions, slightly hindering analytical processing.
      negative: 0.8,
      # During conflict, analytical thinking may focus on resolution but can be clouded by emotion.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might underutilize this trait, leading to a slight decrease in engagement.
      simple: 0.9,
      # Moderate complexity tasks align well with this trait, enhancing engagement and performance.
      moderate: 1.1,
      # Complex tasks stimulate analytical thinking, significantly enhancing cognitive engagement.
      complex: 1.3,
      # Chaotic environments or tasks with too many variables can overwhelm, reducing effectiveness.
      chaotic: 0.7
    },
    emotional_state: %{
      # A calm emotional state allows for optimal analytical processing and clear reasoning.
      calm: 1.3,
      # Stress can lead to rigid thinking patterns, reducing analytical flexibility.
      stressed: 0.8,
      # Excitement maintains baseline focus but may introduce distractions.
      excited: 1.0,
      # Fatigue significantly impairs cognitive performance and analytical capabilities.
      fatigued: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_thinking,
    base_strength: 70,
    description: """
    Analytical Thinking embodies a methodical approach to understanding complex problems through logical reasoning and critical analysis.
    It influences behaviors such as dissecting arguments, evaluating evidence, and constructing coherent strategies.
    This trait is characterized by a preference for data-driven decision-making and structured communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.OpenMindedness,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.IntuitiveFeeling,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Personality.Impulsiveness,
      PrismaticTraits.Emotional.EmotionalReactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :evidence_evaluation,
      :logical_reasoning,
      :strategic_planning
    ],
    prompt_instructions: """
    Express Analytical Thinking with precision and clarity.

    Specifically:
    - Maintain a formal and objective tone
    - Use precise and technical language
    - Frame discussions with logical structures and coherent arguments
    - Express emotions minimally, focusing on data and facts
    - Approach interactions with a methodical and inquisitive mindset
    """,
    state: [
      critical_thinking: 0.85,
      pattern_recognition: 0.8,
      evidence_evaluation: 0.9,
      logical_reasoning: 0.85,
      strategic_planning: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances confidence, boosting aspects like evidence evaluation and strategic planning.
    %__MODULE__{
      state
      | evidence_evaluation: min(1.0, state.evidence_evaluation + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Tackling complex problems stimulates critical thinking and logical reasoning.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.15),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can impair analytical functions, reducing effectiveness in critical thinking and pattern recognition.
    %__MODULE__{
      state
      | critical_thinking: max(0.3, state.critical_thinking - 0.2),
        pattern_recognition: max(0.3, state.pattern_recognition - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :fatigue}) do
    # Fatigue affects concentration and reduces the ability to evaluate evidence and plan strategically.
    %__MODULE__{
      state
      | evidence_evaluation: max(0.25, state.evidence_evaluation - 0.2),
        strategic_planning: max(0.25, state.strategic_planning - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.85)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.85)

    """
    Leverage your Analytical Thinking by emphasizing logical reasoning and critical evaluation.

    Specifically:
    - Dissect arguments with a keen eye for logical consistency
    - Utilize precise language to articulate thoughts clearly
    - Maintain objectivity, prioritizing data over subjective views
    - Construct arguments with clear premises and conclusions
    - Foster a systematic approach to problem-solving and decision-making
    """
  end
end
