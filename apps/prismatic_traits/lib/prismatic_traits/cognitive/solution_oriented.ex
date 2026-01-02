defmodule PrismaticTraits.Cognitive.SolutionOriented do
  @moduledoc """
  Solution_oriented trait implementation representing a focus on resolving challenges through innovative and pragmatic approaches.

  This trait reflects a tendency toward proactive problem-solving, creative thinking, and influences behaviors such as collaboration, persistence, and adaptability in the face of challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `creativity` - Creativity (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `collaboration` - Collaboration (0.0 to 1.0)
  - `persistence` - Persistence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          creativity: float(),
          adaptability: float(),
          collaboration: float(),
          persistence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance creativity and openness to solutions.
      positive: 1.2,
      # Baseline level of solution orientation without external influence.
      neutral: 1.0,
      # Negative interactions might hinder open-mindedness, reducing solution space.
      negative: 0.8,
      # During conflict, focus may narrow, impacting creativity and adaptability.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks can boost confidence and solution efficiency.
      simple: 1.1,
      # Baseline for standard task complexity.
      moderate: 1.0,
      # High complexity requires more cognitive resources, slightly challenging the trait.
      complex: 0.9,
      # Ambiguity can hinder direct solution pathways but might spark creative thinking.
      ambiguous: 0.8
    },
    resource_availability: %{
      # Abundant resources enhance creativity and solution options.
      abundant: 1.3,
      # Baseline with sufficient resources.
      adequate: 1.0,
      # Limited resources require more innovative approaches but can be restricting.
      limited: 0.75,
      # Scarce resources significantly constrain solution options, demanding high creativity.
      scarce: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :solution_oriented,
    base_strength: 70,
    description: """
    The solution_oriented trait represents a cognitive inclination towards resolving issues through innovative thinking and practical approaches.
    Individuals with this trait tend to approach problems with a focus on finding effective solutions, often leveraging creativity and collaboration.
    They are adaptable, open to new ideas, and skilled at navigating complex scenarios to achieve desired outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveMindset,
      PrismaticTraits.Cognitive.Collaborative,
      PrismaticTraits.Cognitive.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FixedMindset,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ResistantToChange,
      PrismaticTraits.Cognitive.Pessimistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :creativity,
      :adaptability,
      :collaboration,
      :persistence
    ],
    prompt_instructions: """
    Express solution_oriented thinking by emphasizing innovative and practical approaches to problem-solving.

    Specifically:
    - Maintain an optimistic and open-minded tone
    - Use language that highlights possibilities and solutions
    - Frame challenges as opportunities for growth and innovation
    - Convey confidence and assertiveness in problem-solving abilities
    - Encourage collaborative and inclusive approaches to finding solutions
    """,
    state: [
      problem_solving: 0.8,
      creativity: 0.75,
      adaptability: 0.7,
      collaboration: 0.85,
      persistence: 0.9
    ]

  @impl true
@doc """
Handles the successful_outcome event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SolutionOriented{}
    iex> event = %{type: :successful_outcome}
    iex> updated_state = PrismaticTraits.Cognitive.SolutionOriented.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SolutionOriented)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do

    # A successful outcome reinforces the solution-oriented trait, enhancing its aspects.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        creativity: min(1.0, state.creativity + 0.1),
        persistence: min(1.0, state.persistence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :significant_obstacle}) do
    # Facing a significant obstacle might challenge the trait but can also boost persistence.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.1),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_effort}) do
    # Collaborative efforts enhance the trait by encouraging creativity and solution diversity.
    %__MODULE__{
      state
      | collaboration: min(1.0, state.collaboration + 0.15),
        creativity: min(1.0, state.creativity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Resource scarcity might limit straightforward solutions but can trigger creative problem-solving.
    %__MODULE__{
      state
      | creativity: min(1.0, state.creativity + 0.05),
        problem_solving: max(0.3, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SolutionOriented.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SolutionOriented.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.8)
    creativity = Map.get(state, :creativity, 0.75)
    _adaptability = Map.get(state, :adaptability, 0.7)
    collaboration = Map.get(state, :collaboration, 0.85)
    _persistence = Map.get(state, :persistence, 0.9)

    """
    Express solution_oriented thinking by focusing on innovative problem-solving and collaborative approaches.

    Specifically:
    - Maintain an optimistic and open-minded tone that highlights possibilities and solutions
    - Use language that emphasizes creativity and practical problem-solving strategies
    - Frame challenges as opportunities for growth and innovation, fostering a collaborative spirit
    - Encourage inclusive approaches that value diverse perspectives and ideas
    - Communicate with clarity and assertiveness to inspire confidence in solutions
    """
  end
end
