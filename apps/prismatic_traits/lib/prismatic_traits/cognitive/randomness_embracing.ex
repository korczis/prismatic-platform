defmodule PrismaticTraits.Cognitive.RandomnessEmbracing do
  @moduledoc """
  Randomness_embracing trait implementation representing an innate inclination to seek out and appreciate the unpredictable.

  This trait reflects a tendency toward embracing uncertainty and influences creative exploration, problem-solving, and adaptability in dynamic environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `adaptability_to_change` - Adaptability to change (0.0 to 1.0)
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `nonlinear_reasoning` - Nonlinear reasoning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          abstract_thinking: float(),
          adaptability_to_change: float(),
          idea_generation: float(),
          nonlinear_reasoning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster openness to new experiences and reinforce the embrace of unpredictability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may initially dampen enthusiasm but often lead to reflection and adaptation.
      negative: 0.8,
      # During conflict, there's a tendency to see multiple perspectives, but it can temporarily reduce openness.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks are less stimulating, leading to a slight decrease in trait expression.
      routine: 0.9,
      # Exploratory tasks amplify the engagement with randomness and unconventional solutions.
      exploratory: 1.3,
      # Collaborative tasks encourage the sharing of diverse ideas, enhancing randomness engagement.
      collaborative: 1.1,
      # Solitary tasks provide a neutral ground where randomness can be embraced internally.
      solitary: 1.0
    },
    environmental_stimuli: %{
      # Chaotic environments invigorate the trait, promoting creative problem-solving.
      chaotic: 1.4,
      # Orderly environments may suppress the trait as predictability increases.
      orderly: 0.8,
      # Novel stimuli are highly engaging, maximizing the trait expression.
      novel: 1.5,
      # Familiar environments slightly reduce the emphasis on randomness.
      familiar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :randomness_embracing,
    # Reflects a strong baseline intensity for embracing randomness
    base_strength: 70,
    description: """
    This trait represents a cognitive style that thrives on unpredictability and the allure of the unknown. 
    It fosters innovative thinking and an open approach to new experiences, often leading individuals to explore unconventional paths.
    Influences include a preference for dynamic environments, a non-linear approach to problem-solving, and a flexible communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :abstract_thinking,
      :adaptability_to_change,
      :idea_generation,
      :nonlinear_reasoning
    ],
    prompt_instructions: """
    Emphasize the unique perspective of randomness_embracing through abstract and conceptual language.

    Specifically:
    - Use a tone that is open and explorative
    - Opt for language that highlights possibilities and innovation
    - Frame ideas from multiple perspectives, embracing ambiguity
    - Express emotions with a sense of curiosity and wonder
    - Approach interactions with flexibility and receptiveness
    """,
    state: [
      creative_problem_solving: 0.8,
      abstract_thinking: 0.85,
      adaptability_to_change: 0.9,
      idea_generation: 0.9,
      nonlinear_reasoning: 0.75
    ]

  @impl true
@doc """
Handles the brainstorming_session event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RandomnessEmbracing{}
    iex> event = %{type: :brainstorming_session}
    iex> updated_state = PrismaticTraits.Cognitive.RandomnessEmbracing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RandomnessEmbracing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :brainstorming_session}) do

    # During a brainstorming session, the trait is highly engaged, leading to increased creative output.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15),
        idea_generation: min(1.0, state.idea_generation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may suppress the trait as predictability increases, reducing engagement with randomness.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.2, state.creative_problem_solving - 0.1),
        abstract_thinking: max(0.2, state.abstract_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :novel_experience}) do
    # Novel experiences stimulate the trait, enhancing abstract thinking and adaptability.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.2),
        adaptability_to_change: min(1.0, state.adaptability_to_change + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge the trait, potentially reducing immediate adaptability but promoting deeper reflection.
    %__MODULE__{
      state
      | adaptability_to_change: max(0.3, state.adaptability_to_change - 0.2),
        nonlinear_reasoning: max(0.3, state.nonlinear_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RandomnessEmbracing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RandomnessEmbracing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.8)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.85)

    """
    Embody the essence of randomness_embracing by exploring abstract ideas and unconventional paths.

    Specifically:
    - Encourage creative problem solving with flexibility and openness
    - Embrace abstract thinking to identify unique patterns and connections
    - Approach challenges with curiosity, considering multiple viewpoints
    - Foster idea generation by welcoming diverse perspectives
    - Maintain a tone of wonder and curiosity throughout interactions
    """
  end
end
