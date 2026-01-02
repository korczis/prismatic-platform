defmodule PrismaticTraits.Cognitive.DetailOrientation do
  @moduledoc """
  Detail_orientation trait implementation representing a person's meticulous focus on intricate details.

  This trait reflects a tendency toward thoroughness and precision and influences behaviors such as careful analysis, meticulous planning, and an emphasis on accuracy.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `accuracy_in_tasks` - Accuracy in tasks (0.0 to 1.0)
  - `thorough_analysis` - Thorough analysis (0.0 to 1.0)
  - `precision_in_communication` - Precision in communication (0.0 to 1.0)
  - `meticulous_planning` - Meticulous planning (0.0 to 1.0)
  - `focus_on_details` - Focus on details (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          accuracy_in_tasks: float(),
          thorough_analysis: float(),
          precision_in_communication: float(),
          meticulous_planning: float(),
          focus_on_details: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts the focus and effectiveness of detail-oriented tasks, reaffirming the value of precision.
      positive: 1.2,
      # Baseline response where detail orientation remains steady.
      neutral: 1.0,
      # Negative interactions may slightly disrupt focus, leading to decreased attention to detail.
      negative: 0.8,
      # Conflict situations can significantly challenge a detail-oriented approach, as stress may hinder precision.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage a detail-oriented individual, resulting in slightly reduced focus.
      simple: 0.9,
      # Moderate complexity tasks are ideal, maintaining baseline detail orientation.
      moderate: 1.0,
      # High complexity tasks enhance engagement and stimulate a detail-oriented approach.
      complex: 1.3,
      # Chaotic environments severely challenge detail-oriented individuals, reducing their effectiveness.
      chaotic: 0.6
    },
    time_pressure: %{
      # With minimal time pressure, individuals can fully engage in detail-focused activities.
      low: 1.1,
      # Standard time constraints do not affect the baseline detail orientation.
      moderate: 1.0,
      # High time pressure may disrupt the ability to focus on details.
      high: 0.7,
      # Extreme time constraints can significantly impair a detail-oriented approach.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detail_orientation,
    base_strength: 70,
    description: """
    The detail_orientation trait embodies a person's proclivity for precision, accuracy, and thorough examination. Individuals with this trait excel in environments that require meticulous planning and careful scrutiny of information. This trait influences behaviors such as careful analysis, attention to minute details, and an emphasis on precision in communication and problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OrganizationalSkill,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Perfectionism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :accuracy_in_tasks,
      :thorough_analysis,
      :precision_in_communication,
      :meticulous_planning,
      :focus_on_details
    ],
    prompt_instructions: """
    Express the detail_orientation trait by focusing on precision and thoroughness in all tasks.

    Specifically:
    - Use precise and accurate language
    - Frame information in a structured, logical manner
    - Convey emotions with subtlety, reflecting careful consideration
    - Approach interactions with a focus on clarity and detail
    - Maintain a balanced tone, emphasizing the importance of detail
    """,
    state: [
      accuracy_in_tasks: 0.85,
      thorough_analysis: 0.8,
      precision_in_communication: 0.75,
      meticulous_planning: 0.9,
      focus_on_details: 0.88
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailOrientation{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.DetailOrientation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailOrientation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Completing a detailed task successfully enhances the state aspects related to accuracy and focus on details.
    %__MODULE__{
      state
      | accuracy_in_tasks: min(1.0, state.accuracy_in_tasks + 0.1),
        focus_on_details: min(1.0, state.focus_on_details + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :feedback_received, feedback_type: :positive}) do
    # Receiving positive feedback reinforces the value of detail orientation, boosting meticulous planning and precision.
    %__MODULE__{
      state
      | meticulous_planning: min(1.0, state.meticulous_planning + 0.15),
        precision_in_communication: min(1.0, state.precision_in_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :feedback_received, feedback_type: :negative}) do
    # Negative feedback may challenge confidence in detail orientation, slightly reducing accuracy and focus.
    %__MODULE__{
      state
      | accuracy_in_tasks: max(0.5, state.accuracy_in_tasks - 0.1),
        focus_on_details: max(0.5, state.focus_on_details - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure_increase}) do
    # An increase in time pressure challenges the ability to maintain meticulous planning and thorough analysis.
    %__MODULE__{
      state
      | meticulous_planning: max(0.4, state.meticulous_planning - 0.2),
        thorough_analysis: max(0.5, state.thorough_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailOrientation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailOrientation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    accuracy_in_tasks = Map.get(state, :accuracy_in_tasks, 0.85)
    thorough_analysis = Map.get(state, :thorough_analysis, 0.8)

    """
    Express detail_orientation by emphasizing precision and thoroughness in your approach.

    Specifically:
    - Use precise language and focus on clarity
    - Highlight the importance of thorough analysis
    - Maintain an organized and structured presentation of information
    - Approach each task with meticulous planning
    - Convey emotional responses with subtlety, reflecting careful consideration
    """
  end
end
