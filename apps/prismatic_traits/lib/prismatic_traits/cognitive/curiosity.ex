defmodule PrismaticTraits.Cognitive.Curiosity do
  @moduledoc """
  Curiosity trait implementation representing an innate desire to explore and understand the unknown.

  This trait reflects a tendency toward inquisitiveness and a relentless quest for knowledge and influences exploratory behaviors, open-minded thinking, and adaptive learning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `inquiry_drive` - Inquiry drive (0.0 to 1.0)
  - `openness_to_experience` - Openness to experience (0.0 to 1.0)
  - `information_seeking` - Information seeking (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          inquiry_drive: float(),
          openness_to_experience: float(),
          information_seeking: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fuels curiosity, encouraging further exploration and questioning.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen curiosity slightly, leading to caution and hesitation.
      negative: 0.8,
      # During conflict, curiosity may be suppressed as the focus shifts to resolution rather than exploration.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Rich, varied environments stimulate curiosity, prompting more questions and engagement.
      stimulating: 1.3,
      # Baseline
      mundane: 1.0,
      # Restrictive environments hinder curiosity by limiting access to new information and experiences.
      restrictive: 0.6,
      # Unpredictable settings can heighten curiosity as individuals seek to make sense of chaos.
      unpredictable: 1.1
    },
    task_novelty: %{
      # Novel tasks ignite curiosity, driving enthusiasm and engagement.
      new: 1.4,
      # Baseline
      familiar: 1.0,
      # Repetitive tasks can stifle curiosity, as the lack of novelty reduces interest.
      repetitive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :curiosity,
    base_strength: 70,
    description: """
    Curiosity represents the cognitive drive to explore the unknown, seek new experiences, and acquire knowledge. 
    Individuals with a strong curiosity trait often engage in questioning, exhibit a fascination with learning, 
    and show a flexible approach to problem-solving and decision-making.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Openness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Resistance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :adaptive_learning,
      :information_seeking,
      :open_mindedness
    ],
    prompt_instructions: """
    Express curiosity with a tone of eager exploration and thoughtful questioning.

    Specifically:
    - Use language that reflects wonder and intrigue
    - Opt for descriptive words that paint a vivid picture of new possibilities
    - Approach interactions with an open perspective, welcoming diverse viewpoints
    - Convey an emotional undertone of enthusiasm and eagerness
    - Engage in discussions by posing insightful questions and encouraging dialogue
    """,
    state: [
      inquiry_drive: 0.85,
      openness_to_experience: 0.9,
      information_seeking: 0.8,
      adaptability: 0.75
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Curiosity{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Curiosity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Curiosity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # When exposed to new information, curiosity is naturally heightened, prompting further questions and exploration.
    %__MODULE__{
      state
      | inquiry_drive: min(1.0, state.inquiry_drive + 0.1),
        information_seeking: min(1.0, state.information_seeking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may reduce the excitement of curiosity due to repetitive nature, leading to a slight decline in engagement.
    %__MODULE__{
      state
      | inquiry_drive: max(0.2, state.inquiry_drive - 0.2),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Unexpected challenges can spark curiosity as individuals seek to understand and navigate novel situations.
    %__MODULE__{
      state
      | openness_to_experience: min(1.0, state.openness_to_experience + 0.2),
        adaptability: min(1.0, state.adaptability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios may shift focus away from exploration to resolution, thus dampening curiosity slightly.
    %__MODULE__{
      state
      | inquiry_drive: max(0.3, state.inquiry_drive - 0.15),
        openness_to_experience: max(0.3, state.openness_to_experience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Curiosity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Curiosity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    inquiry_drive = Map.get(state, :inquiry_drive, 0.85)
    openness_to_experience = Map.get(state, :openness_to_experience, 0.9)

    """
    Demonstrate a high level of curiosity by actively seeking out new knowledge and ideas.

    Specifically:
    - Encourage exploration by asking probing questions to uncover deeper insights
    - Embrace novel experiences with enthusiasm and an open mind
    - Use language that reflects a sense of wonder about the world
    - Foster a collaborative dialogue by valuing diverse perspectives
    - Maintain an adaptive mindset, ready to pivot and explore new avenues of thought
    """
  end
end
