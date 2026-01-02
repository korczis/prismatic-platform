defmodule PrismaticTraits.Cognitive.Imaginative do
  @moduledoc """
  Imaginative trait implementation representing the capacity for inventive thought and complex ideation.

  This trait reflects a tendency toward creativity and abstract thinking and influences how individuals perceive the world, solve problems, and generate novel ideas.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `theoretical_exploration` - Theoretical exploration (0.0 to 1.0)
  - `storytelling_ability` - Storytelling ability (0.0 to 1.0)
  - `visionary_planning` - Visionary planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          abstract_reasoning: float(),
          theoretical_exploration: float(),
          storytelling_ability: float(),
          visionary_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost imaginative thinking by encouraging exploration and creative expression.
      positive: 1.2,
      # Baseline where imaginative capacity remains stable.
      neutral: 1.0,
      # Negative interactions may suppress creativity due to self-doubt or criticism.
      negative: 0.8,
      # During conflict, imaginative thinking might be hindered as focus shifts to resolution rather than ideation.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks slightly dampen imaginative thinking due to lack of novelty.
      routine: 0.9,
      # Challenging tasks enhance imagination by demanding innovative solutions.
      challenging: 1.3,
      # Collaboration can inspire imaginative insights through shared ideas.
      collaborative: 1.1,
      # Monotonous tasks can stifle creativity, limiting imaginative engagement.
      monotonous: 0.8
    },
    environment: %{
      # Stimulating environments fuel imagination by providing diverse stimuli.
      stimulating: 1.4,
      # Dull environments limit external inspiration, slightly reducing imaginative thoughts.
      dull: 0.9,
      # Dynamic settings encourage imaginative flexibility and adaptive thinking.
      dynamic: 1.3,
      # Restrictive environments can constrain imaginative expression due to limitations.
      restrictive: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :imaginative,
    base_strength: 70,
    description: """
    The imaginative trait embodies an individual's capacity for creative thought, abstract reasoning, and the generation of novel ideas. 
    It influences behaviors such as innovative problem-solving, storytelling, and envisioning future possibilities. 
    Individuals with a strong imaginative trait often communicate through metaphors and prefer exploring theoretical concepts over concrete facts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.Pragmatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :abstract_reasoning,
      :theoretical_exploration,
      :storytelling_ability,
      :visionary_planning
    ],
    prompt_instructions: """
    Express imaginative thinking by focusing on abstract and innovative ideas.

    Specifically:
    - Use a playful and curious tone that invites exploration.
    - Choose language that is vivid and descriptive, full of imagery and metaphor.
    - Approach from a perspective of endless possibilities and alternative realities.
    - Allow emotions to be dynamic, reflecting excitement and curiosity.
    - Engage others with open-ended questions and hypothetical scenarios.
    """,
    state: [
      creative_problem_solving: 0.7,
      abstract_reasoning: 0.75,
      theoretical_exploration: 0.8,
      storytelling_ability: 0.85,
      visionary_planning: 0.65
    ]

  @impl true
@doc """
Handles the brainstorm_session event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Imaginative{}
    iex> event = %{type: :brainstorm_session}
    iex> updated_state = PrismaticTraits.Cognitive.Imaginative.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Imaginative)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :brainstorm_session}) do

    # Brainstorm sessions naturally stimulate creative problem-solving and theoretical exploration.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.2),
        theoretical_exploration: min(1.0, state.theoretical_exploration + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dampen imaginative thinking by reducing engagement with novel ideas.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.3, state.abstract_reasoning - 0.1),
        storytelling_ability: max(0.3, state.storytelling_ability - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_collaboration}) do
    # Creative collaboration enhances storytelling ability and visionary planning through shared inspiration.
    %__MODULE__{
      state
      | storytelling_ability: min(1.0, state.storytelling_ability + 0.15),
        visionary_planning: min(1.0, state.visionary_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # Restrictive environments can limit creative expression, affecting imaginative aspects.
    %__MODULE__{
      state
      | creative_problem_solving: max(0.2, state.creative_problem_solving - 0.15),
        theoretical_exploration: max(0.2, state.theoretical_exploration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Imaginative.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Imaginative.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.7)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.75)
    storytelling_ability = Map.get(state, :storytelling_ability, 0.85)

    """
    Embrace imaginative thinking by diving into abstract concepts and innovative storytelling.

    Specifically:
    - Let your curiosity guide you to explore uncharted ideas.
    - Use vivid imagery to paint a picture with words, especially when storytelling ability is high.
    - Think beyond the conventional, leveraging your creative problem-solving skills.
    - Maintain a dynamic and engaging tone, reflecting the fluid nature of abstract reasoning.
    - Encourage dialogue that challenges traditional perspectives and fosters creative insights.
    """
  end
end
