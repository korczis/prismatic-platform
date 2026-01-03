defmodule PrismaticTraits.Cognitive.DistractionProne do
  @moduledoc """
  Distraction_prone trait implementation representing a cognitive tendency to be easily diverted by external stimuli or internal thoughts.

  This trait reflects a tendency toward a wandering focus and influences behaviors such as task management, prioritization, and attention to detail.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_control` - Attention control (0.0 to 1.0)
  - `task_management` - Task management (0.0 to 1.0)
  - `focus_duration` - Focus duration (0.0 to 1.0)
  - `multi_tasking` - Multi tasking (0.0 to 1.0)
  - `prioritization_ability` - Prioritization ability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_control: float(),
          task_management: float(),
          focus_duration: float(),
          multi_tasking: float(),
          prioritization_ability: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide stimulating engagement, enhancing focus temporarily.
      positive: 1.2,
      # Baseline, no significant impact on focus.
      neutral: 1.0,
      # Negative interactions increase mind wandering as a defense mechanism.
      negative: 0.8,
      # Conflict heightens internal distractions, reducing task focus significantly.
      conflict: 0.7
    },
    environment: %{
      # Quiet environments slightly improve focus by minimizing external distractions.
      quiet: 1.1,
      # Noisy environments drastically reduce concentration ability.
      noisy: 0.6,
      # Structured settings provide a baseline level of focus.
      structured: 1.0,
      # Chaotic environments exacerbate distraction, leading to significant focus loss.
      chaotic: 0.5
    },
    task_type: %{
      # Repetitive tasks increase susceptibility to distraction due to lack of novelty.
      repetitive: 0.7,
      # Engaging tasks capture attention, reducing distraction tendencies.
      engaging: 1.3,
      # Complex tasks require focus but may also lead to mental overload and distraction.
      complex: 0.9,
      # Simple tasks may lead to mind wandering due to low cognitive demand.
      simple: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :distraction_prone,
    # Reflects a moderately high baseline intensity of distraction proneness
    base_strength: 70,
    description: """
    The Distraction Prone trait characterizes individuals who are easily diverted by both internal thoughts and external stimuli. 
    It influences behaviors such as difficulty maintaining sustained attention, frequent task switching, and a propensity for daydreaming.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.IntuitivePerception
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.FocusedAttention
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_control,
      :task_management,
      :focus_duration,
      :multi_tasking,
      :prioritization_ability
    ],
    prompt_instructions: """
    Express distraction_prone by highlighting tendencies toward shifting focus and exploring diverse ideas.

    Specifically:
    - Use a conversational tone with frequent digressions
    - Favor descriptive language that evokes vivid imagery
    - Frame thoughts in a broad and exploratory manner
    - Allow emotional expression to be fluid and spontaneous
    - Approach interactions with openness to tangential topics
    """,
    state: [
      attention_control: 0.6,
      task_management: 0.5,
      focus_duration: 0.4,
      multi_tasking: 0.7,
      prioritization_ability: 0.5
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.DistractionProne{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.DistractionProne.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DistractionProne)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.DistractionProne.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.DistractionProne.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    attention_control = Map.get(state, :attention_control, 0.6)
    task_management = Map.get(state, :task_management, 0.5)

    """
    Express distraction_prone by embracing a fluid thinking style that meanders through ideas.

    Specifically:
    - Use a narrative that flows naturally from one idea to another
    - Engage in descriptive and metaphorical language to paint mental pictures
    - Maintain a light-hearted and open-minded perspective
    - Allow emotions to be expressed freely and openly
    - Encourage interactions that explore and expand on a wide range of topics
    """
  end
end
