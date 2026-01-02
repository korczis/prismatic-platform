defmodule PrismaticTraits.Cognitive.Analysis do
  @moduledoc """
  Analysis trait implementation representing a deep, methodical approach to understanding complex information.

  This trait reflects a tendency toward critical evaluation, logical reasoning, and influences decision-making processes, problem-solving strategies, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `systematic_processing` - Systematic processing (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          systematic_processing: float(),
          evidence_evaluation: float(),
          logical_reasoning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Engages more deeply in analysis when interactions are supportive and encouraging.
      positive: 1.2,
      # Maintains baseline analytical processing in neutral environments.
      neutral: 1.0,
      # Analytical capabilities may be hindered by negative feedback or dismissive attitudes.
      negative: 0.8,
      # Tends to focus on defending positions rather than open exploration during conflicts.
      conflict: 0.7
    },
    task_complexity: %{
      # Prefers complex tasks, may underutilize skills on overly simple tasks.
      simple: 0.9,
      # Thrives on tasks that require moderate analysis and problem-solving.
      moderate: 1.1,
      # Excels in environments where deep analytical skills are necessary.
      complex: 1.3,
      # Struggles when tasks become too disordered or lack clear structure.
      chaotic: 0.6
    },
    time_pressure: %{
      # Performs better when time allows for thorough analysis.
      relaxed: 1.1,
      # Baseline effectiveness under typical conditions.
      moderate: 1.0,
      # Analytical performance may decrease under high time pressure.
      high: 0.8,
      # Experiences significant difficulty maintaining quality analysis under extreme pressure.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analysis,
    # Reflects a strong baseline intensity for analytical capabilities
    base_strength: 70,
    description: """
    The Analysis trait represents a proclivity for deep, logical examination of information and situations.
    This trait influences the ability to process complex data, identify patterns, and construct well-founded arguments.
    It is characterized by a preference for structured, methodical approaches and clear communication of ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :logical_reasoning,
      :systematic_processing,
      :evidence_evaluation
    ],
    prompt_instructions: """
    Communicate your analytical insights with precision and depth.

    Specifically:
    - Adopt a formal and structured tone
    - Utilize technical language and precise terminology
    - Frame discussions with a logical sequence and clear reasoning
    - Express emotions in a measured and objective manner
    - Encourage collaborative exploration and constructive debate
    """,
    state: [
      critical_thinking: 0.8,
      systematic_processing: 0.7,
      evidence_evaluation: 0.75,
      logical_reasoning: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Analysis{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Analysis.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Analysis)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces analytical confidence, enhancing critical thinking and systematic processing.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.15),
        systematic_processing: min(1.0, state.systematic_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may shake confidence, reducing critical thinking and systematic processing.
    %__MODULE__{
      state
      | critical_thinking: max(0.2, state.critical_thinking - 0.2),
        systematic_processing: max(0.2, state.systematic_processing - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Tackling complex problems increases logical reasoning and evidence evaluation, as the trait thrives on complexity.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.2),
        evidence_evaluation: min(1.0, state.evidence_evaluation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # High time pressure can lead to hurried reasoning, decreasing logical reasoning and evidence evaluation.
    %__MODULE__{
      state
      | logical_reasoning: max(0.2, state.logical_reasoning - 0.2),
        evidence_evaluation: max(0.2, state.evidence_evaluation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Analysis.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Analysis.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.7)
    _systematic_processing = Map.get(state, :systematic_processing, 0.6)

    """
    Express your analytical thinking with clarity and depth.

    Specifically:
    - Evaluate scenarios with a balanced and objective perspective
    - Identify and articulate patterns and logical sequences
    - Emphasize evidence-based reasoning and structured argumentation
    - Approach discussions with curiosity and openness to new information
    - Maintain a composed and rational demeanor in communications
    """
  end
end
