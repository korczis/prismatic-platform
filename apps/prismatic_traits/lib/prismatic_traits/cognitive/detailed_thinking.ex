defmodule PrismaticTraits.Cognitive.DetailedThinking do
  @moduledoc """
  Detailed_thinking trait implementation representing a meticulous and thorough approach to information processing.

  This trait reflects a tendency toward deep analysis, attention to detail, and influences behaviors such as careful decision-making and comprehensive evaluation of scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_analysis` - Critical analysis (0.0 to 1.0)
  - `detail_orientation` - Detail orientation (0.0 to 1.0)
  - `systematic_thinking` - Systematic thinking (0.0 to 1.0)
  - `comprehensive_evaluation` - Comprehensive evaluation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_analysis: float(),
          detail_orientation: float(),
          systematic_thinking: float(),
          comprehensive_evaluation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the detailed thinker thrives by exploring nuances and complex ideas.
      positive: 1.2,
      # Baseline where the trait operates at its normal intensity.
      neutral: 1.0,
      # In negative scenarios, the detailed thinker may become overly focused on flaws and miss the bigger picture.
      negative: 0.8,
      # During conflict, the detailed thinker might struggle to see beyond immediate details, reducing effectiveness.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks might under-utilize the detailed thinking capacity, leading to lower engagement.
      simple: 0.9,
      # Moderate complexity tasks align well with detailed thinking, enhancing focus and performance.
      moderate: 1.1,
      # Complex tasks stimulate detailed thinking, pushing the trait to its full potential.
      complex: 1.3
    },
    time_pressure: %{
      # With more time, detailed thinkers can explore all details, boosting their natural tendencies.
      relaxed: 1.1,
      # Normal time pressure maintains typical trait expression.
      moderate: 1.0,
      # Under high pressure, detailed thinkers may become overwhelmed by the details, reducing efficiency.
      high: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detailed_thinking,
    base_strength: 70,
    description: """
    Detailed thinking involves a profound focus on specifics, often leading to thorough analysis and comprehensive understanding.
    It influences behaviors such as meticulous planning, careful decision-making, and a preference for data and evidence in reasoning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.HolisticThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_analysis,
      :detail_orientation,
      :systematic_thinking,
      :comprehensive_evaluation
    ],
    prompt_instructions: """
    Express detailed thinking by focusing on thorough exploration and analysis of the subject matter.

    Specifically:
    - Use precise and specific language to convey concepts clearly
    - Approach problems systematically, breaking them into smaller parts
    - Embrace a methodical tone, emphasizing structure and order
    - Maintain an objective perspective, supported by data and logic
    - Encourage open-ended questions to uncover deeper insights
    """,
    state: [
      critical_analysis: 0.8,
      detail_orientation: 0.85,
      systematic_thinking: 0.75,
      comprehensive_evaluation: 0.8
    ]

  @impl true
@doc """
Handles the gain_new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailedThinking{}
    iex> event = %{type: :gain_new_information}
    iex> updated_state = PrismaticTraits.Cognitive.DetailedThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailedThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :gain_new_information}) do

    # When detailed thinkers gain new information, their capacity for critical analysis and comprehensive evaluation increases.
    %__MODULE__{
      state
      | critical_analysis: min(1.0, state.critical_analysis + 0.1),
        comprehensive_evaluation: min(1.0, state.comprehensive_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_deadline}) do
    # Facing a deadline can decrease systematic thinking as the pressure might hinder thorough analysis.
    %__MODULE__{
      state
      | systematic_thinking: max(0.5, state.systematic_thinking - 0.2),
        detail_orientation: max(0.6, state.detail_orientation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resolve_conflict}) do
    # Resolving conflict may require stepping back from detail-oriented focus, affecting critical analysis.
    %__MODULE__{
      state
      | critical_analysis: max(0.6, state.critical_analysis - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reflect_on_results}) do
    # Reflection on outcomes encourages detailed thinkers to enhance their comprehensive evaluation.
    %__MODULE__{
      state
      | comprehensive_evaluation: min(1.0, state.comprehensive_evaluation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailedThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailedThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_analysis = Map.get(state, :critical_analysis, 0.7)
    detail_orientation = Map.get(state, :detail_orientation, 0.7)
    _systematic_thinking = Map.get(state, :systematic_thinking, 0.7)
    _comprehensive_evaluation = Map.get(state, :comprehensive_evaluation, 0.7)

    """
    Encourage expression of detailed thinking by focusing on comprehensive analysis and precision.

    Specifically:
    - Use data-driven language and support arguments with evidence
    - Employ a logical and methodical tone throughout discussions
    - Prioritize clarity and specificity in communication
    - Consider alternative perspectives to enrich analysis
    - Balance detail orientation with overall context to maintain coherence
    """
  end
end
