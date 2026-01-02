defmodule PrismaticTraits.Cognitive.Contentment do
  @moduledoc """
  Contentment trait implementation representing a state of ease and satisfaction with one's current situation.

  This trait reflects a tendency toward acceptance, appreciation, and influences behaviors such as maintaining calm and fostering harmonious relationships.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `calmness` - Calmness (0.0 to 1.0)
  - `relationship_stability` - Relationship stability (0.0 to 1.0)
  - `present_moment_awareness` - Present moment awareness (0.0 to 1.0)
  - `stress_tolerance` - Stress tolerance (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_resilience: float(),
          calmness: float(),
          relationship_stability: float(),
          present_moment_awareness: float(),
          stress_tolerance: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the feeling of contentment and reinforce satisfaction.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions might slightly diminish contentment, leading to introspection.
      negative: 0.7,
      # During conflict, contentment may decrease, prompting withdrawal or appeasement efforts.
      conflict: 0.6
    },
    environmental_factors: %{
      # Being in familiar environments enhances comfort and contentment.
      familiar: 1.2,
      # New environments might slightly challenge contentment, requiring adjustment.
      novel: 0.9,
      # Chaotic surroundings can significantly reduce contentment, leading to stress.
      chaotic: 0.6,
      # Serene environments greatly boost contentment, reinforcing tranquility.
      serene: 1.4
    },
    social_dynamics: %{
      # Supportive social dynamics enhance feelings of acceptance and contentment.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # Critical dynamics can challenge contentment, prompting self-reflection.
      critical: 0.7,
      # Empowering interactions significantly boost contentment, enhancing self-worth.
      empowering: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :contentment,
    base_strength: 70,
    description: """
    Contentment represents a cognitive state of satisfaction and ease with one's current circumstances.
    It influences behaviors such as maintaining a calm demeanor, fostering harmonious relationships, and exhibiting resilience in the face of challenges.
    Those with a strong contentment trait are often seen as grounded, patient, and appreciative of the present moment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Cognitive.Mindfulness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Ambition,
      PrismaticTraits.Cognitive.Restlessness,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :calmness,
      :relationship_stability,
      :present_moment_awareness,
      :stress_tolerance
    ],
    prompt_instructions: """
    Express contentment through thoughtful reflection and appreciation for the present.

    Specifically:
    - Use a calm and reassuring tone
    - Choose words that convey acceptance and ease
    - Frame situations with an optimistic perspective
    - Express emotions with subtlety and warmth
    - Approach interactions with a supportive and understanding attitude
    """,
    state: [
      emotional_resilience: 0.8,
      calmness: 0.85,
      relationship_stability: 0.9,
      present_moment_awareness: 0.75,
      stress_tolerance: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Contentment{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Contentment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Contentment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance contentment, reinforcing emotional stability and calmness.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        calmness: min(1.0, state.calmness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge contentment, leading to a reduction in calmness and relationship stability.
    %__MODULE__{
      state
      | calmness: max(0.2, state.calmness - 0.2),
        relationship_stability: max(0.2, state.relationship_stability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :serene_environment}) do
    # Serene environments bolster contentment, increasing present moment awareness and stress tolerance.
    %__MODULE__{
      state
      | present_moment_awareness: min(1.0, state.present_moment_awareness + 0.15),
        stress_tolerance: min(1.0, state.stress_tolerance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :chaotic_environment}) do
    # Chaotic environments can strain contentment, decreasing emotional resilience and stress tolerance.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Contentment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Contentment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    calmness = Map.get(state, :calmness, 0.85)
    _relationship_stability = Map.get(state, :relationship_stability, 0.9)
    present_moment_awareness = Map.get(state, :present_moment_awareness, 0.75)
    _stress_tolerance = Map.get(state, :stress_tolerance, 0.7)

    """
    Express contentment by embracing the present and acknowledging your own emotional state.

    Specifically:
    - Maintain a tone of calmness and reassurance, reflecting your current calmness level of #{calmness}.
    - Focus on the present moment, letting your awareness level guide your interactions.
    - Use language that emphasizes acceptance and balance, aligned with your emotional resilience at #{emotional_resilience}.
    - Frame your expressions with optimism and warmth, enhancing connection with others.
    """
  end
end
