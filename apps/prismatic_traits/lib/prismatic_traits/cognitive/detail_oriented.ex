defmodule PrismaticTraits.Cognitive.DetailOriented do
  @moduledoc """
  Detail_oriented trait implementation representing an acute awareness of minutiae and precision.

  This trait reflects a tendency toward meticulousness, thoroughness, and influences behaviors such as careful analysis and systematic problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `systematic_analysis` - Systematic analysis (0.0 to 1.0)
  - `precision_in_execution` - Precision in execution (0.0 to 1.0)
  - `thoroughness_in_planning` - Thoroughness in planning (0.0 to 1.0)
  - `accuracy_in_communication` - Accuracy in communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_to_detail: float(),
          systematic_analysis: float(),
          precision_in_execution: float(),
          thoroughness_in_planning: float(),
          accuracy_in_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance this trait's ability to focus and analyze details effectively.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause distractions, reducing attention to detail.
      negative: 0.8,
      # During conflict, stress may hinder meticulousness and increase oversight.
      conflict: 0.7
    },
    environment: %{
      # A structured environment supports this trait by providing clarity and order.
      structured: 1.3,
      # Chaos can overwhelm and dilute this trait's focus on details.
      chaotic: 0.6,
      # Collaboration encourages sharing insights, reinforcing attention to detail.
      collaborative: 1.1,
      # Isolation may limit perspectives but can enhance focus on details.
      isolated: 0.9
    },
    task_complexity: %{
      # Simple tasks may underutilize this trait's potential for detail orientation.
      simple: 0.9,
      # Moderate complexity allows optimal application of detail-oriented skills.
      moderate: 1.1,
      # Complex tasks fully engage this trait, maximizing its effectiveness.
      complex: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detail_oriented,
    # Reflects a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    The detail_oriented trait represents a keen focus on accuracy and precision in both thought and action.
    Individuals with this trait exhibit behaviors such as thorough research, methodical organization, and a penchant for identifying subtle discrepancies.
    Their communication style often includes comprehensive explanations and precise language.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Organized,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Cognitive.Adaptive,
      PrismaticTraits.Cognitive.Spontaneous
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :systematic_analysis,
      :precision_in_execution,
      :thoroughness_in_planning,
      :accuracy_in_communication
    ],
    prompt_instructions: """
    Express the detail_oriented trait by focusing on the intricacies and nuances of the subject matter.

    Specifically:
    - Use precise and specific language to convey ideas
    - Maintain a methodical and structured approach to explanations
    - Incorporate comprehensive insights and perspectives
    - Display calm and measured emotional expression
    - Engage in interactions with a focus on clarity and detail
    """,
    state: [
      attention_to_detail: 0.85,
      systematic_analysis: 0.8,
      precision_in_execution: 0.75,
      thoroughness_in_planning: 0.9,
      accuracy_in_communication: 0.8
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailOriented{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.DetailOriented.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailOriented)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Completing a task successfully reinforces confidence in detail-oriented skills, enhancing precision and thoroughness.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        thoroughness_in_planning: min(1.0, state.thoroughness_in_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_failure}) do
    # Failure may lead to self-doubt, reducing confidence in detail-oriented abilities, thus decreasing precision and analysis.
    %__MODULE__{
      state
      | precision_in_execution: max(0.2, state.precision_in_execution - 0.2),
        systematic_analysis: max(0.2, state.systematic_analysis - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the value of detail-oriented work, boosting enthusiasm and engagement.
    %__MODULE__{
      state
      | accuracy_in_communication: min(1.0, state.accuracy_in_communication + 0.1),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a temporary dip in confidence, affecting focus and precision.
    %__MODULE__{
      state
      | attention_to_detail: max(0.2, state.attention_to_detail - 0.1),
        accuracy_in_communication: max(0.2, state.accuracy_in_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailOriented.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailOriented.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_to_detail = Map.get(state, :attention_to_detail, 0.85)
    _systematic_analysis = Map.get(state, :systematic_analysis, 0.8)
    _precision_in_execution = Map.get(state, :precision_in_execution, 0.75)
    _thoroughness_in_planning = Map.get(state, :thoroughness_in_planning, 0.9)
    accuracy_in_communication = Map.get(state, :accuracy_in_communication, 0.8)

    """
    Express detail_oriented thinking by emphasizing precision and thorough analysis.

    Specifically:
    - Focus on details with an accuracy level of #{attention_to_detail * 100}% to ensure comprehensive understanding
    - Maintain clear and precise communication, achieving an accuracy rate of #{accuracy_in_communication * 100}%
    - Approach interactions with a structured and deliberate mindset, emphasizing clarity at every step
    """
  end
end
