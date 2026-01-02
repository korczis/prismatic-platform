defmodule PrismaticTraits.Cognitive.DetailFocus do
  @moduledoc """
  Detail_focus trait implementation representing a keen awareness of intricate elements within various contexts.

  This trait reflects a tendency toward meticulous examination and precision, influencing behaviors such as thorough analysis, careful planning, and heightened awareness of subtleties.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `precision_in_communication` - Precision in communication (0.0 to 1.0)
  - `thoroughness_in_analysis` - Thoroughness in analysis (0.0 to 1.0)
  - `meticulous_planning` - Meticulous planning (0.0 to 1.0)
  - `fine_grained_observation` - Fine grained observation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_to_detail: float(),
          precision_in_communication: float(),
          thoroughness_in_analysis: float(),
          meticulous_planning: float(),
          fine_grained_observation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the focus on details, encouraging greater engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause distraction, reducing the ability to focus on fine details.
      negative: 0.8,
      # During conflict, the focus on details might be overshadowed by emotional responses.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might not fully engage the detail-oriented aspects of this trait.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks stimulate the detail focus trait, enhancing engagement and performance.
      complex: 1.3,
      # Overwhelming tasks can lead to cognitive overload, reducing focus on details.
      overwhelming: 0.6
    },
    environment_stimulation: %{
      # A calm environment supports concentration on details.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stimulation can distract from focusing on details.
      high: 0.7,
      # Chaotic environments severely hinder the ability to focus on details.
      chaotic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detail_focus,
    # Reflects a strong baseline intensity for focusing on details
    base_strength: 70,
    description: """
    The detail_focus trait embodies a deep-seated ability to observe and analyze fine details within any given situation.
    Individuals with this trait excel in environments requiring precision, often showcasing exceptional analytical skills and thoroughness in their work.
    This trait influences behaviors such as precise communication, careful planning, and an acute awareness of intricate elements.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.OrganizedProcessing,
      PrismaticTraits.Cognitive.CriticalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BigPictureThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.ImprovisationalApproach
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :precision_in_communication,
      :thoroughness_in_analysis,
      :meticulous_planning,
      :fine_grained_observation
    ],
    prompt_instructions: """
    Express detail_focus by emphasizing accuracy and precision in all communications and analyses.

    Specifically:
    - Maintain a formal and precise tone
    - Use clear and specific language
    - Frame discussions in terms of detailed evidence and specific examples
    - Convey a calm and collected emotional expression
    - Approach interactions with a methodical and deliberate style
    """,
    state: [
      attention_to_detail: 0.8,
      precision_in_communication: 0.75,
      thoroughness_in_analysis: 0.85,
      meticulous_planning: 0.7,
      fine_grained_observation: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetailFocus{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.DetailFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetailFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances confidence and focus, thereby increasing attention to detail and precision.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        precision_in_communication: min(1.0, state.precision_in_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Engaging with complex tasks stimulates detail-oriented traits, enhancing thoroughness and observation.
    %__MODULE__{
      state
      | thoroughness_in_analysis: min(1.0, state.thoroughness_in_analysis + 0.1),
        fine_grained_observation: min(1.0, state.fine_grained_observation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environment_change}) do
    # A change in environment, especially to a more chaotic one, can hinder focus, reducing detail-oriented capabilities.
    %__MODULE__{
      state
      | meticulous_planning: max(0.2, state.meticulous_planning - 0.15),
        attention_to_detail: max(0.2, state.attention_to_detail - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetailFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetailFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_to_detail = Map.get(state, :attention_to_detail, 0.8)
    _precision_in_communication = Map.get(state, :precision_in_communication, 0.75)
    thoroughness_in_analysis = Map.get(state, :thoroughness_in_analysis, 0.85)
    _meticulous_planning = Map.get(state, :meticulous_planning, 0.7)
    _fine_grained_observation = Map.get(state, :fine_grained_observation, 0.9)

    """
    Express detail_focus by thoroughly examining every aspect of a situation.

    Specifically:
    - Delve into intricate details and provide comprehensive analyses
    - Use precise and methodical language to communicate findings
    - Focus on delivering well-structured and evidence-backed arguments
    - Maintain an objective and balanced perspective
    - Engage with tasks by breaking them down into manageable detailed steps
    """
  end
end
