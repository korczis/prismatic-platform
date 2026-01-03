defmodule PrismaticTraits.Cognitive.CreativeImagination do
  @moduledoc """
  Creative_imagination trait implementation representing the capacity to visualize and generate innovative ideas.

  This trait reflects a tendency toward abstract thinking, novelty-seeking, and influences how individuals approach problem-solving, storytelling, and their ability to envision future possibilities.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `storytelling` - Storytelling (0.0 to 1.0)
  - `visualization` - Visualization (0.0 to 1.0)
  - `innovation` - Innovation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          abstract_thinking: float(),
          problem_solving: float(),
          storytelling: float(),
          visualization: float(),
          innovation: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions stimulate the imagination, encouraging creative flow and idea generation.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can stifle creativity, leading to less imaginative thinking.
      negative: 0.7,
      # Conflict often disrupts creative processes, focusing mental energy on resolution rather than innovation.
      conflict: 0.6
    },
    environment: %{
      # A stimulating environment enhances imaginative capabilities, promoting creative exploration.
      stimulating: 1.4,
      # Baseline
      mundane: 1.0,
      # Restrictive environments limit the ability to think outside the box, curbing imaginative thought.
      restrictive: 0.5,
      # Chaos can sometimes inspire creativity but may also overwhelm and hinder focus.
      chaotic: 0.8
    },
    emotional_state: %{
      # Inspiration acts as a catalyst for the imagination, leading to bursts of creativity.
      inspired: 1.5,
      # Baseline
      indifferent: 1.0,
      # Anxiety tends to narrow focus, reducing the capacity for imaginative thought.
      anxious: 0.6,
      # A relaxed state allows for free-flowing creativity and expansive thinking.
      relaxed: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :creative_imagination,
    # Reflects a strong baseline intensity for imaginative capabilities
    base_strength: 75,
    description: """
    Creative imagination embodies the ability to harness abstract thinking and envision novel possibilities. 
    It influences how individuals conceptualize ideas, approach problem-solving with an open mind, and communicate complex thoughts in innovative ways.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Passion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.Skepticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :abstract_thinking,
      :problem_solving,
      :storytelling,
      :visualization,
      :innovation,
      :future_envisioning
    ],
    prompt_instructions: """
    Express creative imagination by embracing abstract thinking and exploring innovative ideas.

    Specifically:
    - Use rich, descriptive language that evokes vivid imagery
    - Employ a tone of curiosity and open-minded exploration
    - Frame thoughts in terms of possibilities and potential
    - Convey emotions that inspire and engage others
    - Approach interactions with a focus on collaboration and idea-sharing
    """,
    state: [
      abstract_thinking: 0.8,
      problem_solving: 0.75,
      storytelling: 0.85,
      visualization: 0.9,
      innovation: 0.8
    ]

  @impl true
  @doc """
  Handles the brainstorm event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.CreativeImagination{}
    iex> event = %{type: :brainstorm}
    iex> updated_state = PrismaticTraits.Cognitive.CreativeImagination.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CreativeImagination)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.CreativeImagination.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.CreativeImagination.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    abstract_thinking = Map.get(state, :abstract_thinking, 0.8)
    storytelling = Map.get(state, :storytelling, 0.85)

    """
    Convey creative imagination by emphasizing abstract concepts and weaving compelling narratives.

    Specifically:
    - Highlight abstract_thinking by exploring unconventional ideas and perspectives
    - Enrich storytelling with vivid details and imaginative scenarios
    - Encourage listeners to dream and envision new realities
    - Maintain a tone that is both inspiring and thought-provoking
    - Foster an environment where creativity thrives through collaboration and shared vision
    """
  end
end
