defmodule PrismaticTraits.Cognitive.CreativeExpression do
  @moduledoc """
  Creative_expression trait implementation representing the vibrant and imaginative nature of an individual's thought process.

  This trait reflects a tendency toward innovation, artistic expression, and imaginative problem-solving and influences behaviors such as openness to new experiences and the ability to generate novel ideas.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `imaginative_thinking` - Imaginative thinking (0.0 to 1.0)
  - `artistic_expression` - Artistic expression (0.0 to 1.0)
  - `emotional_resonance` - Emotional resonance (0.0 to 1.0)
  - `metaphorical_thinking` - Metaphorical thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          imaginative_thinking: float(),
          artistic_expression: float(),
          emotional_resonance: float(),
          metaphorical_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions inspire and energize creativity, enhancing expression.
      positive: 1.3,
      # Baseline - creative expression remains constant in neutral situations.
      neutral: 1.0,
      # Negative interactions slightly dampen creative expression but don't eliminate it.
      negative: 0.9,
      # Conflict can hinder creativity by reducing emotional safety, leading to restraint.
      conflict: 0.7
    },
    environment: %{
      # A stimulating environment boosts creativity by providing inspiration.
      stimulating: 1.4,
      # A mundane environment maintains creativity at its baseline level.
      mundane: 1.0,
      # Restrictive environments can suppress creative expression through constraints.
      restrictive: 0.8,
      # Chaotic environments overwhelm and hinder the focus needed for creativity.
      chaotic: 0.6
    },
    emotional_state: %{
      # Inspiration significantly amplifies creative expression and ideation.
      inspired: 1.5,
      # Calmness provides a stable backdrop for consistent creative output.
      calm: 1.1,
      # Stress reduces the capacity for creative thinking, focusing instead on survival.
      stressed: 0.7,
      # Indifference leads to a slight decline in creative motivation and output.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :creative_expression,
    base_strength: 72,
    description: """
    Creative expression involves the ability to convey thoughts and emotions through imaginative and innovative ways.
    It influences how individuals approach problem-solving, often seeking out-of-the-box solutions and valuing originality.
    This trait often manifests in artistic endeavors, storytelling, and the ability to visualize abstract concepts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ImaginativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :innovative_problem_solving,
      :artistic_expression,
      :abstract_visualization,
      :metaphorical_thinking,
      :emotional_resonance
    ],
    prompt_instructions: """
    Express creative expression by embracing fluidity and imaginative thought.

    Specifically:
    - Use vivid and evocative language
    - Emphasize open-mindedness and the exploration of novel ideas
    - Frame thoughts in a way that encourages innovation and originality
    - Convey emotions with depth and nuance
    - Approach interactions with curiosity and a willingness to explore diverse perspectives
    """,
    state: [
      imaginative_thinking: 0.8,
      artistic_expression: 0.75,
      emotional_resonance: 0.7,
      metaphorical_thinking: 0.85
    ]

  @impl true
@doc """
Handles the inspirational_event event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CreativeExpression{}
    iex> event = %{type: :inspirational_event}
    iex> updated_state = PrismaticTraits.Cognitive.CreativeExpression.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CreativeExpression)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :inspirational_event}) do

    # Inspirational events significantly boost creative capacities, enhancing both imaginative thinking and emotional resonance.
    %__MODULE__{
      state
      | imaginative_thinking: min(1.0, state.imaginative_thinking + 0.2),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_event}) do
    # Stressful events tend to inhibit creative expression by lowering imaginative thinking and metaphorical thinking.
    %__MODULE__{
      state
      | imaginative_thinking: max(0.3, state.imaginative_thinking - 0.25),
        metaphorical_thinking: max(0.3, state.metaphorical_thinking - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_event}) do
    # Routine events have a neutral impact, slightly reducing artistic expression as they may lack stimulation.
    %__MODULE__{
      state
      | artistic_expression: max(0.5, state.artistic_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_event}) do
    # Conflict events suppress emotional resonance and metaphorical thinking due to emotional turmoil.
    %__MODULE__{
      state
      | emotional_resonance: max(0.4, state.emotional_resonance - 0.25),
        metaphorical_thinking: max(0.5, state.metaphorical_thinking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CreativeExpression.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CreativeExpression.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    imaginative_thinking = Map.get(state, :imaginative_thinking, 0.8)
    _artistic_expression = Map.get(state, :artistic_expression, 0.75)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)
    _metaphorical_thinking = Map.get(state, :metaphorical_thinking, 0.85)

    """
    Express creative expression by focusing on the richness of ideas and feelings.

    Specifically:
    - Embrace imaginative thinking by visualizing possibilities and alternatives.
    - Let emotional resonance guide your expression to touch on deeper human experiences.
    - Use language that is both descriptive and evocative to paint a vivid picture.
    - Approach each interaction with a sense of wonder and a readiness to explore new horizons.
    """
  end
end
