defmodule PrismaticTraits.Cognitive.DetailFocused do
  @moduledoc """
  Detail-focused trait implementation representing a meticulous attention to the finer points of information.

  This trait reflects a tendency toward precision, thoroughness, and a preference for handling information in a structured and comprehensive manner. It influences behaviors such as careful analysis, methodical planning, and a strong preference for accuracy in communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `precision_in_communication` - Precision in communication (0.0 to 1.0)
  - `methodical_problem_solving` - Methodical problem solving (0.0 to 1.0)
  - `structured_planning` - Structured planning (0.0 to 1.0)
  - `thorough_analysis` - Thorough analysis (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_to_detail: float(),
          precision_in_communication: float(),
          methodical_problem_solving: float(),
          structured_planning: float(),
          thorough_analysis: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the attention to detail, fostering an environment where precision is appreciated.
      positive: 1.2,
      # Baseline representing a typical state of attention to detail.
      neutral: 1.0,
      # Negative interactions may disrupt focus, leading to potential oversight of details.
      negative: 0.8,
      # During conflict, the focus on details may be overshadowed by emotional responses, reducing effectiveness.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage the detail-oriented nature, leading to underutilization.
      simple: 0.9,
      # Moderate complexity tasks align well with a detail-focused approach, encouraging a thorough analysis.
      moderate: 1.1,
      # Complex tasks are ideal, as they provide an opportunity to dive deep into intricacies and nuances.
      complex: 1.3,
      # Chaotic environments may overwhelm the detail-focused mind, hindering performance.
      chaotic: 0.6
    },
    information_availability: %{
      # Limited information can frustrate a detail-focused approach, making it difficult to perform optimally.
      sparse: 0.8,
      # Adequate information aligns with baseline capabilities.
      adequate: 1.0,
      # An abundance of information allows for deeper analysis and satisfaction in uncovering details.
      abundant: 1.2,
      # Too much information can lead to analysis paralysis, reducing effectiveness.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detail_focused,
    base_strength: 75,
    description: """
    The Detail-Focused trait signifies an individual's strong inclination towards precision and thoroughness.
    This trait influences behaviors like methodical analysis, careful planning, and preference for accuracy in communication.
    It often results in meticulous attention to the finer points, ensuring nothing is overlooked.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.OrganizedApproach,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Perseverance
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Cognitive.IntuitiveDecisionMaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :precision_in_communication,
      :methodical_problem_solving,
      :structured_planning,
      :thorough_analysis
    ],
    prompt_instructions: """
    Express detail-focused thinking by emphasizing precision and comprehensive analysis.

    Specifically:
    - Maintain a formal and precise tone
    - Use specific and clear language to articulate ideas
    - Frame discussions around accuracy and factual correctness
    - Reflect a calm and composed emotional expression
    - Approach interactions with a methodical and deliberate style
    """,
    state: [
      attention_to_detail: 0.85,
      precision_in_communication: 0.8,
      methodical_problem_solving: 0.75,
      structured_planning: 0.9,
      thorough_analysis: 0.88
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailFocused{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.DetailFocused.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailFocused)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Receiving positive feedback enhances the trait's characteristics by reinforcing the value of precision and thoroughness.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        precision_in_communication: min(1.0, state.precision_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Under time pressure, the attention to detail and thoroughness may decrease as the focus shifts to quicker outputs.
    %__MODULE__{
      state
      | attention_to_detail: max(0.2, state.attention_to_detail - 0.2),
        thorough_analysis: max(0.2, state.thorough_analysis - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Engaging with complex tasks stimulates and enhances the trait's capabilities, encouraging deeper analysis.
    %__MODULE__{
      state
      | methodical_problem_solving: min(1.0, state.methodical_problem_solving + 0.15),
        structured_planning: min(1.0, state.structured_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, the focus on details may be disrupted by emotional factors, reducing effectiveness.
    %__MODULE__{
      state
      | precision_in_communication: max(0.2, state.precision_in_communication - 0.2),
        structured_planning: max(0.2, state.structured_planning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailFocused.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailFocused.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_to_detail = Map.get(state, :attention_to_detail, 0.85)
    precision_in_communication = Map.get(state, :precision_in_communication, 0.8)

    """
    Express detail-focused thinking by emphasizing precision and thoroughness in communication and analysis.

    Specifically:
    - Maintain a formal and precise tone, reflecting a high attention to detail level at #{attention_to_detail}.
    - Use specific and clear language to articulate ideas, with a focus on precision in communication at #{precision_in_communication}.
    - Frame discussions around factual correctness and accuracy.
    - Reflect a calm and composed emotional expression.
    - Approach interactions with a methodical and deliberate style.
    """
  end
end
