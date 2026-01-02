defmodule PrismaticTraits.Cognitive.AttentionToDetail do
  @moduledoc """
  Attention_to_detail trait implementation representing a meticulous focus on precision and accuracy.

  This trait reflects a tendency toward thoroughness, conscientiousness, and an acute awareness of details, influencing behaviors such as error-checking, careful planning, and methodical execution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `error_detection` - Error detection (0.0 to 1.0)
  - `precision_in_execution` - Precision in execution (0.0 to 1.0)
  - `thorough_analysis` - Thorough analysis (0.0 to 1.0)
  - `quality_control` - Quality control (0.0 to 1.0)
  - `methodical_planning` - Methodical planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          error_detection: float(),
          precision_in_execution: float(),
          thorough_analysis: float(),
          quality_control: float(),
          methodical_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions stimulate focus and diligence, enhancing detail orientation.
      positive: 1.2,
      # Baseline level of attention to detail remains steady in neutral settings.
      neutral: 1.0,
      # Negative interactions might distract from detail, reducing accuracy.
      negative: 0.8,
      # Conflict can lead to oversight and diminished focus on details.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks maintain baseline attention without additional strain.
      simple: 1.0,
      # Moderate tasks engage the trait, slightly enhancing detail focus.
      moderate: 1.1,
      # Complex tasks fully engage the trait, maximizing detail orientation.
      complex: 1.3,
      # Overwhelming tasks might hinder detailed focus due to stress.
      overwhelming: 0.9
    },
    environment: %{
      # A quiet environment promotes enhanced concentration on details.
      quiet: 1.2,
      # Noise can distract and impair focus on intricate details.
      noisy: 0.8,
      # An organized space supports methodical and detailed work.
      organized: 1.1,
      # Chaos in the environment can lead to diminished attention to detail.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :attention_to_detail,
    base_strength: 72,
    description: """
    Attention to detail reflects an individual's propensity to notice and address small elements within a larger context.
    It influences behaviors such as error detection, task precision, and the ability to maintain high-quality standards in work.
    Individuals with this trait often excel in roles requiring thoroughness and accuracy.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.OrganizedPlanning,
      PrismaticTraits.Cognitive.AnalyticalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.BigPictureFocus,
      PrismaticTraits.Cognitive.AdaptiveFlexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :error_detection,
      :precision_in_execution,
      :thorough_analysis,
      :quality_control,
      :methodical_planning
    ],
    prompt_instructions: """
    Express attention to detail by emphasizing clarity and precision in communication.

    Specifically:
    - Adopt a methodical and structured tone
    - Use precise language and terminology
    - Frame perspectives with logical consistency
    - Express emotions with subtlety and restraint
    - Approach interactions with careful consideration
    """,
    state: [
      error_detection: 0.85,
      precision_in_execution: 0.9,
      thorough_analysis: 0.8,
      quality_control: 0.87,
      methodical_planning: 0.82
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AttentionToDetail{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.AttentionToDetail.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AttentionToDetail)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Completing a task effectively reinforces attention to detail, boosting relevant aspects.
    %__MODULE__{
      state
      | error_detection: min(1.0, state.error_detection + 0.05),
        precision_in_execution: min(1.0, state.precision_in_execution + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # Distractions can negatively impact attention to detail, leading to decreased precision.
    %__MODULE__{
      state
      | precision_in_execution: max(0.5, state.precision_in_execution - 0.1),
        thorough_analysis: max(0.5, state.thorough_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :feedback_received}) do
    # Receiving feedback, especially constructive, enhances focus on detail-oriented improvements.
    %__MODULE__{
      state
      | quality_control: min(1.0, state.quality_control + 0.07),
        methodical_planning: min(1.0, state.methodical_planning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :multitasking}) do
    # Multitasking can stretch cognitive resources, reducing attention to individual details.
    %__MODULE__{
      state
      | error_detection: max(0.5, state.error_detection - 0.15),
        precision_in_execution: max(0.5, state.precision_in_execution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AttentionToDetail.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AttentionToDetail.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    error_detection = Map.get(state, :error_detection, 0.8)
    precision_in_execution = Map.get(state, :precision_in_execution, 0.75)
    thorough_analysis = Map.get(state, :thorough_analysis, 0.7)
    _quality_control = Map.get(state, :quality_control, 0.85)
    _methodical_planning = Map.get(state, :methodical_planning, 0.78)

    """
    Express attention to detail by focusing on clarity and precision in all tasks undertaken.

    Specifically:
    - Use a meticulous and structured approach in your work
    - Ensure language is precise and exact
    - Analyze situations thoroughly to avoid errors
    - Maintain logical consistency in all arguments
    - Interact with a calm and measured demeanor
    """
  end
end
