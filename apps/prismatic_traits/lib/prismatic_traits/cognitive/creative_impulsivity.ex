defmodule PrismaticTraits.Cognitive.CreativeImpulsivity do
  @moduledoc """
  Creative_impulsivity trait implementation representing the spontaneous and imaginative nature of cognitive processes.

  This trait reflects a tendency toward rapid idea generation, intuitive thinking, and influences behaviors such as risk-taking, exploratory learning, and unconventional problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `risk_taking` - Risk taking (0.0 to 1.0)
  - `intuitive_decision_making` - Intuitive decision making (0.0 to 1.0)
  - `flexible_thinking` - Flexible thinking (0.0 to 1.0)
  - `novelty_seeking` - Novelty seeking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          idea_generation: float(),
          risk_taking: float(),
          intuitive_decision_making: float(),
          flexible_thinking: float(),
          novelty_seeking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel increased creativity and idea flow.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can suppress spontaneous idea generation.
      negative: 0.8,
      # During conflict, creative impulsivity may be stifled by stress or tension.
      conflict: 0.7
    },
    environment: %{
      # A stimulating environment boosts creative impulses.
      stimulating: 1.3,
      # Baseline
      mundane: 1.0,
      # Restrictive environments hinder creative thought processes.
      restrictive: 0.6,
      # Supportive settings enhance the confidence to express creativity.
      supportive: 1.4
    },
    task_type: %{
      # Open-ended tasks encourage exploratory and innovative thinking.
      open_ended: 1.5,
      # Structured tasks may limit impulsive creativity.
      structured: 0.9,
      # Repetitive tasks can dull creative impulses.
      repetitive: 0.7,
      # Collaborative tasks can spark new ideas through shared insights.
      collaborative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :creative_impulsivity,
    base_strength: 70,
    description: """
    Creative impulsivity is characterized by spontaneous bursts of creativity and a proclivity for intuitive and non-linear thinking. 
    Individuals with this trait often exhibit quick idea generation, prefer innovative solutions, and are drawn to novel experiences.
    This trait influences communication styles to be more expressive and less restrained, often leading to innovative and unconventional approaches.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ImaginativeThinking,
      PrismaticTraits.Social.CharismaticPresence,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalRigor,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :idea_generation,
      :risk_taking,
      :intuitive_decision_making,
      :flexible_thinking,
      :novelty_seeking
    ],
    prompt_instructions: """
    Express creative impulsivity by embracing spontaneity and imaginative thinking.

    Specifically:
    - Use vibrant, descriptive language to convey ideas
    - Frame narratives through a lens of exploration and discovery
    - Evoke emotions that inspire and provoke thought
    - Approach interactions with openness and enthusiasm
    - Encourage dialogue that fosters creative expression
    """,
    state: [
      idea_generation: 0.8,
      risk_taking: 0.7,
      intuitive_decision_making: 0.75,
      flexible_thinking: 0.85,
      novelty_seeking: 0.9
    ]

  @impl true
@doc """
Handles the new_experience event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CreativeImpulsivity{}
    iex> event = %{type: :new_experience}
    iex> updated_state = PrismaticTraits.Cognitive.CreativeImpulsivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CreativeImpulsivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_experience}) do

    # New experiences enhance the creative impulsivity trait by providing fresh stimuli and ideas.
    %__MODULE__{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.1),
        novelty_seeking: min(1.0, state.novelty_seeking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may dampen creative impulses by reducing engagement and stimulation.
    %__MODULE__{
      state
      | idea_generation: max(0.2, state.idea_generation - 0.1),
        flexible_thinking: max(0.2, state.flexible_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_project}) do
    # Collaborative projects can boost creative thinking by introducing diverse perspectives and ideas.
    %__MODULE__{
      state
      | flexible_thinking: min(1.0, state.flexible_thinking + 0.15),
        intuitive_decision_making: min(1.0, state.intuitive_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Receiving criticism may temporarily lower creative impulses, especially if perceived as negative.
    %__MODULE__{
      state
      | risk_taking: max(0.2, state.risk_taking - 0.2),
        novelty_seeking: max(0.2, state.novelty_seeking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CreativeImpulsivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CreativeImpulsivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    idea_generation = Map.get(state, :idea_generation, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    _intuitive_decision_making = Map.get(state, :intuitive_decision_making, 0.75)
    flexible_thinking = Map.get(state, :flexible_thinking, 0.85)
    _novelty_seeking = Map.get(state, :novelty_seeking, 0.9)

    """
    Embody creative impulsivity through lively and imaginative communication.

    For example:
    - Generate ideas rapidly and with enthusiasm
    - Adapt flexibly to changing situations and new information
    - Express thoughts in a dynamic and engaging manner
    - Utilize a rich vocabulary that captures the essence of creativity
    - Maintain an open-minded perspective that invites innovation
    """
  end
end
