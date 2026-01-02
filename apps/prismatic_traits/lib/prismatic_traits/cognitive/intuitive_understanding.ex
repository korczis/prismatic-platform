defmodule PrismaticTraits.Cognitive.IntuitiveUnderstanding do
  @moduledoc """
  Intuitive understanding trait implementation representing a deep, innate grasp of abstract concepts and connections.

  This trait reflects a tendency toward perceiving underlying patterns, recognizing interconnections, and influences creative problem-solving and innovative thinking.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `innovative_problem_solving` - Innovative problem solving (0.0 to 1.0)
  - `holistic_perception` - Holistic perception (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          abstract_reasoning: float(),
          innovative_problem_solving: float(),
          holistic_perception: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the openness to abstract ideas and complex connections.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to a temporary shutdown of intuitive insights.
      negative: 0.8,
      # During conflict, this trait might struggle to maintain its usual clarity and depth.
      conflict: 0.7
    },
    emotional_state: %{
      # A calm state enhances the ability to intuitively understand complex scenarios.
      calm: 1.3,
      # Stress can hinder intuitive clarity and pattern recognition.
      stressed: 0.9,
      # Excitement can boost creative intuition but might cause scattered focus.
      excited: 1.1,
      # Indifference may slightly dampen the depth of intuitive insights.
      indifferent: 0.95
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuitive_understanding,
    # Reflects a strong baseline for perceiving abstract patterns and connections.
    base_strength: 72,
    description: """
    Intuitive understanding represents an innate ability to perceive and synthesize patterns and meanings beyond surface-level information.
    It influences behaviors such as creative problem-solving, abstract thinking, and the ability to connect seemingly unrelated concepts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.EmpatheticInsight,
      PrismaticTraits.Cognitive.FlexibleAdaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidAnalysis,
      PrismaticTraits.Cognitive.DetailOrientedFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_reasoning,
      :innovative_problem_solving,
      :holistic_perception,
      :complexity_embrace
    ],
    prompt_instructions: """
    Express intuitive understanding with a focus on perceiving deeper meanings and patterns.

    Specifically:
    - Approach topics with a philosophical and open-minded tone
    - Use language that explores abstract concepts and potential connections
    - Frame ideas from a holistic perspective, integrating diverse viewpoints
    - Convey emotions subtly, emphasizing the depth of insight
    - Interact by encouraging exploration and questioning of established norms
    """,
    state: [
      pattern_recognition: 0.85,
      abstract_reasoning: 0.8,
      innovative_problem_solving: 0.75,
      holistic_perception: 0.9
    ]

  @impl true
@doc """
Handles the insightful_discussion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IntuitiveUnderstanding{}
    iex> event = %{type: :insightful_discussion}
    iex> updated_state = PrismaticTraits.Cognitive.IntuitiveUnderstanding.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IntuitiveUnderstanding)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :insightful_discussion}) do

    # Engaging in insightful discussions enhances the ability to recognize patterns and think abstractly.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can negatively impact abstract reasoning and holistic perception.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.6, state.abstract_reasoning - 0.2),
        holistic_perception: max(0.7, state.holistic_perception - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Facing creative challenges can stimulate innovative problem-solving and holistic perception.
    %__MODULE__{
      state
      | innovative_problem_solving: min(1.0, state.innovative_problem_solving + 0.15),
        holistic_perception: min(1.0, state.holistic_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveUnderstanding.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveUnderstanding.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.75)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.7)

    """
    Express intuitive understanding by delving into the nuances of abstract concepts and patterns.

    Specifically:
    - Analyze scenarios with a focus on recognizing deeper patterns
    - Employ abstract reasoning to explore the connections between disparate ideas
    - Foster innovative solutions by integrating holistic perspectives
    - Encourage open-ended dialogue to expand horizons and understanding
    - Maintain a calm and reflective tone to inspire thoughtful exploration
    """
  end
end
