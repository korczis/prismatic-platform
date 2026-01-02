defmodule PrismaticTraits.Cognitive.DetailOrientedProcessing do
  @moduledoc """
  Detail-oriented processing trait implementation representing a meticulous and focused approach to cognitive tasks.

  This trait reflects a tendency toward precision, thoroughness, and a keen eye for detail, influencing behaviors such as careful analysis, structured organization, and methodical problem solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `methodical_approach` - Methodical approach (0.0 to 1.0)
  - `precision_in_execution` - Precision in execution (0.0 to 1.0)
  - `analytical_thinking` - Analytical thinking (0.0 to 1.0)
  - `structured_communication` - Structured communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_to_detail: float(),
          methodical_approach: float(),
          precision_in_execution: float(),
          analytical_thinking: float(),
          structured_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and boost the ability to notice finer details.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lead to distraction, reducing attention to detail.
      negative: 0.8,
      # During conflicts, this trait may struggle to maintain its usual thoroughness.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may lead to underutilization of detail-oriented skills.
      simple: 0.9,
      # Moderate complexity tasks are ideal for applying detailed processing.
      moderate: 1.1,
      # Complex tasks allow this trait to shine, leveraging its full potential.
      complex: 1.3,
      # In chaotic environments, the ability to focus on details is significantly impaired.
      chaotic: 0.6
    },
    environment: %{
      # A structured environment enhances the ability to process details effectively.
      structured: 1.3,
      # Baseline
      dynamic: 1.0,
      # Noisy settings can distract and hinder detail-oriented processing.
      noisy: 0.7,
      # Calm environments support the trait's natural inclinations towards detail.
      calm: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detail_oriented_processing,
    base_strength: 70,
    description: """
    Detail-oriented processing is characterized by a focus on accuracy and a commitment to understanding nuances. 
    Individuals with this trait excel in tasks requiring careful examination and are often methodical in their approach.
    It influences behaviors such as meticulous planning, thorough analysis, and structured communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.OrganizedPlanning,
      PrismaticTraits.Cognitive.PatternRecognition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.AbstractThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :methodical_approach,
      :precision_in_execution,
      :analytical_thinking,
      :structured_communication
    ],
    prompt_instructions: """
    Express detail-oriented processing through precise and careful expression.

    Specifically:
    - Use technical and specific language to convey precise ideas.
    - Frame perspectives with a focus on accuracy and thoroughness.
    - Maintain a calm and composed emotional expression.
    - Approach interactions with patience and attentiveness.
    """,
    state: [
      attention_to_detail: 0.8,
      methodical_approach: 0.75,
      precision_in_execution: 0.85,
      analytical_thinking: 0.8,
      structured_communication: 0.7
    ]

  @impl true
@doc """
Handles the focus_intensive_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailOrientedProcessing{}
    iex> event = %{type: :focus_intensive_task}
    iex> updated_state = PrismaticTraits.Cognitive.DetailOrientedProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailOrientedProcessing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :focus_intensive_task}) do

    # This event enhances the trait's strengths as it aligns with its natural inclinations.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        precision_in_execution: min(1.0, state.precision_in_execution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction_event}) do
    # Distractions can hinder the trait's ability to maintain focus on details.
    %__MODULE__{
      state
      | attention_to_detail: max(0.3, state.attention_to_detail - 0.2),
        methodical_approach: max(0.3, state.methodical_approach - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_complexity_challenge}) do
    # High complexity challenges provide an opportunity to fully utilize detail-oriented skills.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.15),
        structured_communication: min(1.0, state.structured_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailOrientedProcessing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailOrientedProcessing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_to_detail = Map.get(state, :attention_to_detail, 0.8)
    _methodical_approach = Map.get(state, :methodical_approach, 0.75)
    precision_in_execution = Map.get(state, :precision_in_execution, 0.85)

    """
    Express detail-oriented processing by focusing on concrete tasks with accuracy and precision.

    Specifically:
    - Examine tasks with a keen eye for detail, ensuring all elements are considered.
    - Choose words that are specific and technical to convey exact meanings.
    - Frame communication with clarity, ensuring each point is detailed and supported.
    - Maintain a composed demeanor, showing patience and persistence in understanding nuances.
    - Engage in interactions with careful and thoughtful responses.
    """
  end
end
