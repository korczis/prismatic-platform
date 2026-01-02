defmodule PrismaticTraits.Cognitive.Imagination do
  @moduledoc """
  Imagination trait implementation representing a vivid and creative mental faculty.

  This trait reflects a tendency toward abstract thinking and influences creative problem-solving, innovative ideation, and a preference for exploring hypothetical scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `visionary_thinking` - Visionary thinking (0.0 to 1.0)
  - `narrative_creation` - Narrative creation (0.0 to 1.0)
  - `metaphorical_expression` - Metaphorical expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          abstract_reasoning: float(),
          visionary_thinking: float(),
          narrative_creation: float(),
          metaphorical_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel creativity, encouraging free-thinking and innovative ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can stifle creativity, making imaginative thinking more challenging.
      negative: 0.8,
      # Conflict often narrows focus to immediate issues, limiting imaginative exploration.
      conflict: 0.7
    },
    environment: %{
      # Environments rich in stimuli enhance imaginative capabilities.
      stimulating: 1.3,
      # Baseline
      mundane: 1.0,
      # Restrictive environments suppress imaginative expression.
      restrictive: 0.6,
      # Chaotic settings can either disrupt or inspire, depending on the individual.
      chaotic: 0.9
    },
    task_nature: %{
      # Open-ended tasks encourage the exploration of possibilities and novel ideas.
      open_ended: 1.4,
      # Structured tasks provide less room for imagination.
      structured: 0.9,
      # Repetitive tasks often limit imaginative thinking.
      repetitive: 0.7,
      # Collaboration can spark new ideas and perspectives, enhancing imagination.
      collaborative: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :imagination,
    base_strength: 75,
    description: """
    The Imagination trait represents a robust ability to envision possibilities and think beyond the tangible.
    It influences an individual's approach to problem-solving, encouraging them to pursue novel solutions and creative expressions.
    This trait fosters a unique communication style, often filled with metaphors and abstract concepts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Pragmatism,
      PrismaticTraits.Cognitive.Skepticism,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :abstract_reasoning,
      :visionary_thinking,
      :narrative_creation,
      :metaphorical_expression
    ],
    prompt_instructions: """
    Express Imagination by focusing on a rich tapestry of ideas and possibilities.

    Specifically:
    - Use descriptive and vivid language to paint mental pictures
    - Frame discussions in terms of potential and 'what if' scenarios
    - Embrace emotional depth and nuance in communication
    - Approach interactions with open-ended inquiries and curiosity
    - Encourage a playful and exploratory tone
    """,
    state: [
      creative_problem_solving: 0.8,
      abstract_reasoning: 0.75,
      visionary_thinking: 0.85,
      narrative_creation: 0.7,
      metaphorical_expression: 0.9
    ]

  @impl true
@doc """
Handles the creative_inspiration event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Imagination{}
    iex> event = %{type: :creative_inspiration}
    iex> updated_state = PrismaticTraits.Cognitive.Imagination.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Imagination)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_inspiration}) do

    # A burst of creative inspiration enhances imaginative faculties, leading to increased visionary thinking and metaphorical expression.
    %__MODULE__{
      state
      | visionary_thinking: min(1.0, state.visionary_thinking + 0.15),
        metaphorical_expression: min(1.0, state.metaphorical_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Engaging in routine tasks can dull imaginative thinking, reducing abstract reasoning and narrative creation.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.2, state.abstract_reasoning - 0.2),
        narrative_creation: max(0.2, state.narrative_creation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_discussion}) do
    # Collaborative discussions can spark new ideas, boosting creative problem-solving and visionary thinking.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1),
        visionary_thinking: min(1.0, state.visionary_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environment_change}) do
    # A change to a more stimulating environment enhances imaginative capacities, improving abstract reasoning and narrative creation.
    %__MODULE__{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1),
        narrative_creation: min(1.0, state.narrative_creation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Imagination.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Imagination.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.8)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.75)
    visionary_thinking = Map.get(state, :visionary_thinking, 0.85)
    narrative_creation = Map.get(state, :narrative_creation, 0.7)
    metaphorical_expression = Map.get(state, :metaphorical_expression, 0.9)

    """
    Cultivate your Imagination by embracing the unknown and exploring diverse perspectives.

    Specifically:
    - Utilize creative problem-solving by considering unconventional solutions
    - Engage in abstract reasoning to find patterns and meaning beyond the surface
    - Foster visionary thinking by dreaming big and focusing on long-term possibilities
    - Develop narrative creation skills by crafting stories that captivate and inform
    - Enhance metaphorical expression by using allegories and symbols to convey complex ideas
    """
  end
end
