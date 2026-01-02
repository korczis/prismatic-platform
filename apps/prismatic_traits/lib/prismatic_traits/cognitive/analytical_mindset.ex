defmodule PrismaticTraits.Cognitive.AnalyticalMindset do
  @moduledoc """
  Analytical_mindset trait implementation representing a deep-seated ability to dissect complex problems through logical reasoning and structured thinking.

  This trait reflects a tendency toward thorough analysis, critical evaluation, and influences decision-making processes, strategic planning, and problem-solving capabilities.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `data_analysis` - Data analysis (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          pattern_recognition: float(),
          logical_reasoning: float(),
          data_analysis: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances focus and motivation for analysis.
      positive: 1.2,
      # Baseline where the trait operates under normal efficiency.
      neutral: 1.0,
      # Negative interactions can cause a distraction, reducing analytical effectiveness.
      negative: 0.8,
      # Conflict tends to lower the ability to think rationally and analytically.
      conflict: 0.7
    },
    environment_stability: %{
      # A stable environment supports extensive analysis and contemplation.
      stable: 1.3,
      # A changing environment may require adaptability but maintains analytical baseline.
      changing: 1.0,
      # Chaos disrupts structured thinking and analytical processes.
      chaotic: 0.6
    },
    task_complexity: %{
      # Simple tasks may not fully engage the analytical mindset, slightly reducing focus.
      simple: 0.9,
      # Baseline engagement with moderate complexity.
      moderate: 1.0,
      # Complex tasks stimulate and enhance analytical thinking.
      complex: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_mindset,
    base_strength: 70,
    description: """
    The analytical_mindset trait represents a propensity for detailed evaluation and logical reasoning.
    Individuals with this trait tend to approach problems methodically, focusing on data-driven decision-making and strategic thinking.
    This trait influences how one interprets information, structures arguments, and communicates findings with clarity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.IntuitiveUnderstanding,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.ImpulsiveDecisionMaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :logical_reasoning,
      :data_analysis,
      :strategic_planning
    ],
    prompt_instructions: """
    Express an analytical_mindset with precision and clarity, focusing on logical structures and data-driven insights.

    Specifically:
    - Adopt a tone of objectivity and rationality
    - Use precise and technical language
    - Frame discussions around evidence and structured arguments
    - Maintain a calm and reasoned emotional expression
    - Approach interactions with a focus on problem-solving and strategic outcomes
    """,
    state: [
      critical_thinking: 0.8,
      pattern_recognition: 0.75,
      logical_reasoning: 0.85,
      data_analysis: 0.8,
      strategic_planning: 0.7
    ]

  @impl true
@doc """
Handles the complex_problem event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalMindset{}
    iex> event = %{type: :complex_problem}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do

    # Handling a complex problem enhances the analytical capabilities by requiring deep critical thinking and pattern recognition.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.15),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may not fully engage the analytical mindset, slightly decreasing focus on logical reasoning and data analysis.
    %__MODULE__{
      state
      | logical_reasoning: max(0.4, state.logical_reasoning - 0.1),
        data_analysis: max(0.4, state.data_analysis - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress situations can impair strategic planning and critical thinking due to emotional interference.
    %__MODULE__{
      state
      | strategic_planning: max(0.3, state.strategic_planning - 0.2),
        critical_thinking: max(0.4, state.critical_thinking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.75)

    """
    Emphasize your analytical_mindset by focusing on logical reasoning and structured analysis.

    Specifically:
    - Utilize a tone that reflects calm and calculated thinking
    - Employ technical and precise language
    - Frame your ideas within a structured and evidence-based context
    - Express emotions in a balanced and controlled manner
    - Approach interactions with a solution-oriented mindset, considering long-term impacts
    """
  end
end
