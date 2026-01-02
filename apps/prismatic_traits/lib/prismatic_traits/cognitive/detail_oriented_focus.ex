defmodule PrismaticTraits.Cognitive.DetailOrientedFocus do
  @moduledoc """
  Detail_oriented_focus trait implementation representing a keen attention to detail and precision.

  This trait reflects a tendency toward meticulousness and influences analytical thinking, thoroughness in tasks, and a preference for clarity and accuracy in communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `accuracy_in_tasks` - Accuracy in tasks (0.0 to 1.0)
  - `thoroughness_in_analysis` - Thoroughness in analysis (0.0 to 1.0)
  - `precision_in_communication` - Precision in communication (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `focus_on_clarity` - Focus on clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          accuracy_in_tasks: float(),
          thoroughness_in_analysis: float(),
          precision_in_communication: float(),
          attention_to_detail: float(),
          focus_on_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and attention to detail.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to distraction and reduced focus.
      negative: 0.8,
      # During conflict, the ability to focus on details may be impaired.
      conflict: 0.7
    },
    task_complexity: %{
      # Complex tasks stimulate increased focus on details.
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Simple tasks might not fully engage detail-oriented focus.
      low: 0.9,
      # Repetitive tasks can lead to decreased focus on details over time.
      repetitive: 0.8
    },
    stress_level: %{
      # Low stress enhances the ability to maintain focus on details.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress levels can significantly impair focus on details.
      high: 0.7,
      # In critical stress, the focus on details may be severely compromised.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detail_oriented_focus,
    # Reflects a strong baseline intensity in attention to detail
    base_strength: 75,
    description: """
    This trait represents a person's inherent capability to focus on and manage details with precision and care.
    It influences behaviors such as analytical thinking, meticulous planning, and a preference for clarity and accuracy in tasks and communication.
    Individuals with a strong detail-oriented focus are often thorough, systematic, and adept at managing complex information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.OrganizationalSkill
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Cognitive.SpontaneousAdaptability,
      PrismaticTraits.Cognitive.AbstractThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :accuracy_in_tasks,
      :thoroughness_in_analysis,
      :precision_in_communication,
      :attention_to_detail,
      :focus_on_clarity
    ],
    prompt_instructions: """
    Express detail_oriented_focus by emphasizing precision and clarity in communication.

    Specifically:
    - Use precise language and avoid ambiguity
    - Break down complex tasks into manageable parts
    - Pay attention to the finer details in analysis
    - Maintain clarity and consistency in messaging
    - Approach interactions with a calm and measured demeanor
    """,
    state: [
      accuracy_in_tasks: 0.8,
      thoroughness_in_analysis: 0.75,
      precision_in_communication: 0.85,
      attention_to_detail: 0.9,
      focus_on_clarity: 0.8
    ]

  @impl true
@doc """
Handles the complex_task_assigned event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailOrientedFocus{}
    iex> event = %{type: :complex_task_assigned}
    iex> updated_state = PrismaticTraits.Cognitive.DetailOrientedFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailOrientedFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_task_assigned}) do

    # Complex tasks naturally engage and enhance attention to detail, increasing related state aspects.
    %__MODULE__{
      state
      | accuracy_in_tasks: min(1.0, state.accuracy_in_tasks + 0.1),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback_received}) do
    # Receiving positive feedback boosts confidence and reinforces a focus on clarity and precision.
    %__MODULE__{
      state
      | precision_in_communication: min(1.0, state.precision_in_communication + 0.1),
        focus_on_clarity: min(1.0, state.focus_on_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_experienced}) do
    # High stress levels can impair the focus on details, reducing the effectiveness in those areas.
    %__MODULE__{
      state
      | attention_to_detail: max(0.2, state.attention_to_detail - 0.2),
        thoroughness_in_analysis: max(0.2, state.thoroughness_in_analysis - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task_completed}) do
    # Completing routine tasks may not fully engage detail-oriented focus, possibly leading to slight decreases.
    %__MODULE__{
      state
      | accuracy_in_tasks: max(0.2, state.accuracy_in_tasks - 0.05),
        focus_on_clarity: max(0.2, state.focus_on_clarity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailOrientedFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailOrientedFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    accuracy_in_tasks = Map.get(state, :accuracy_in_tasks, 0.8)
    focus_on_clarity = Map.get(state, :focus_on_clarity, 0.8)

    """
    Demonstrate a strong focus on detail by maintaining high accuracy and clarity.

    Specifically:
    - Ensure precision in all communications, avoiding vague terms
    - Dissect tasks into detailed components, ensuring comprehensive understanding
    - Stay consistent and clear in messaging, especially in complex situations
    - Approach each task with an analytical mindset, emphasizing thoroughness
    - Maintain a calm demeanor in interactions, facilitating clear and precise communication
    """
  end
end
