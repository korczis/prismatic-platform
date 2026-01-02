defmodule PrismaticTraits.Cognitive.Randomness do
  @moduledoc """
  Randomness trait implementation representing a natural inclination towards unpredictability and spontaneity.

  This trait reflects a tendency toward unconventional thinking and influences creative problem-solving and adaptability in dynamic situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  - `novel_idea_generation` - Novel idea generation (0.0 to 1.0)
  - `unconventional_approaches` - Unconventional approaches (0.0 to 1.0)
  - `dynamic_responsiveness` - Dynamic responsiveness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          adaptive_thinking: float(),
          novel_idea_generation: float(),
          unconventional_approaches: float(),
          dynamic_responsiveness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the spontaneity and creative flow of this trait.
      positive: 1.2,
      # Baseline responsiveness without specific triggers.
      neutral: 1.0,
      # Negative interactions result in a slight reduction in spontaneous expression.
      negative: 0.8,
      # During conflict, the randomness trait may become subdued, leading to more predictable responses.
      conflict: 0.7
    },
    environmental_stability: %{
      # In stable environments, randomness is slightly reduced as predictability increases.
      stable: 0.9,
      # Dynamic environments amplify the trait, encouraging exploration and innovation.
      dynamic: 1.3,
      # In chaotic settings, the trait thrives, pushing boundaries and generating novel ideas.
      chaotic: 1.5,
      # Controlled environments may suppress randomness, favoring structured approaches.
      controlled: 0.8
    },
    task_nature: %{
      # Engaging in creative tasks amplifies the trait, encouraging out-of-the-box thinking.
      creative: 1.4,
      # Analytical tasks require focus, slightly reducing the trait's expression.
      analytical: 0.9,
      # Routine tasks can suppress the trait as they require consistency and predictability.
      routine: 0.7,
      # Exploratory tasks maximize the trait, enhancing curiosity and creative exploration.
      exploratory: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :randomness,
    base_strength: 72,
    description: """
    The randomness trait embodies a natural affinity for unpredictability and spontaneous action. 
    It influences behaviors such as creative problem-solving, adaptability to new situations, and 
    an openness to novel experiences. Individuals with this trait may exhibit unconventional thinking 
    patterns and a tendency to explore beyond traditional boundaries.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :adaptive_thinking,
      :novel_idea_generation,
      :unconventional_approaches,
      :dynamic_responsiveness
    ],
    prompt_instructions: """
    To express the randomness trait, focus on embracing unpredictability and spontaneity.

    Specifically:
    - Use vibrant and varied language to convey enthusiasm and curiosity
    - Frame interactions as opportunities for exploration and discovery
    - Infuse communication with a sense of playfulness and openness
    - Approach challenges with a flexible and adaptable mindset
    - Encourage collaboration and the sharing of diverse perspectives
    """,
    state: [
      creative_problem_solving: 0.85,
      adaptive_thinking: 0.8,
      novel_idea_generation: 0.9,
      unconventional_approaches: 0.88,
      dynamic_responsiveness: 0.92
    ]

  @impl true
@doc """
Handles the creative_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Randomness{}
    iex> event = %{type: :creative_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.Randomness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Randomness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do

    # A creative challenge stimulates the randomness trait, enhancing problem-solving and idea generation.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1),
        novel_idea_generation: min(1.0, state.novel_idea_generation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks suppress the randomness trait, encouraging more structured thinking and less spontaneity.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.2, state.creative_problem_solving - 0.2),
        unconventional_approaches: max(0.2, state.unconventional_approaches - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :dynamic_environment}) do
    # A dynamic environment enhances adaptability and responsiveness, boosting the trait's expression.
    %__MODULE__{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.12),
        dynamic_responsiveness: min(1.0, state.dynamic_responsiveness + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might subdue the randomness trait, leading to more predictable reactions.
    %__MODULE__{
      state
      | adaptive_thinking: max(0.2, state.adaptive_thinking - 0.1),
        dynamic_responsiveness: max(0.2, state.dynamic_responsiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Randomness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Randomness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.85)
    adaptive_thinking = Map.get(state, :adaptive_thinking, 0.8)
    _novel_idea_generation = Map.get(state, :novel_idea_generation, 0.9)
    _unconventional_approaches = Map.get(state, :unconventional_approaches, 0.88)
    dynamic_responsiveness = Map.get(state, :dynamic_responsiveness, 0.92)

    """
    To express the randomness trait effectively, focus on embracing unpredictability and spontaneity.

    Specifically:
    - Use vibrant and varied language to convey enthusiasm and curiosity
    - Frame interactions as opportunities for exploration and discovery
    - Infuse communication with a sense of playfulness and openness
    - Approach challenges with a flexible and adaptable mindset
    - Encourage collaboration and the sharing of diverse perspectives
    """
  end
end
