defmodule PrismaticTraits.Cognitive.Empathy do
  @moduledoc """
  Empathy trait implementation representing the cognitive ability to understand and share the feelings of others.

  This trait reflects a tendency toward understanding diverse perspectives and influences compassionate communication, conflict resolution, and cooperative behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_perception` - Emotional perception (0.0 to 1.0)
  - `perspective_taking` - Perspective taking (0.0 to 1.0)
  - `compassionate_communication` - Compassionate communication (0.0 to 1.0)
  - `social_sensitivity` - Social sensitivity (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_perception: float(),
          perspective_taking: float(),
          compassionate_communication: float(),
          social_sensitivity: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathetic responses, increasing understanding and connection.
      positive: 1.2,
      # Baseline for empathetic engagement without additional influence.
      neutral: 1.0,
      # Negative interactions can challenge empathy, requiring more effort to maintain understanding.
      negative: 0.8,
      # During conflict, empathy can decrease, making it harder to navigate disagreements without bias.
      conflict: 0.7
    },
    emotional_climate: %{
      # A supportive environment bolsters empathetic engagement and responsiveness.
      supportive: 1.3,
      # An indifferent climate maintains baseline empathy but does not enhance it.
      indifferent: 1.0,
      # Hostility significantly reduces empathetic capacity, as self-defense mechanisms activate.
      hostile: 0.6,
      # Harmony boosts empathy, fostering deep connections and mutual understanding.
      harmonious: 1.4
    },
    personal_state: %{
      # Being well-rested enhances cognitive empathy, improving perspective-taking abilities.
      well_rest: 1.2,
      # Stress diminishes empathetic capabilities, making perspective-taking more challenging.
      stressed: 0.7,
      # Distractions reduce focus on empathetic engagement, leading to potential misunderstandings.
      distracted: 0.8,
      # Focus increases empathetic clarity, aiding in accurate emotional assessments.
      focused: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :empathy,
    base_strength: 70,
    description: """
    The Cognitive Empathy trait represents the mental capacity to understand and relate to the emotional states of others. 
    It influences behaviors such as active listening, compassionate communication, and effective conflict resolution.
    Individuals with strong cognitive empathy are able to navigate social contexts with sensitivity and insight.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AnalyticalDetachment,
      PrismaticTraits.Cognitive.EgocentricBias,
      PrismaticTraits.Cognitive.CriticalSkepticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_perception,
      :perspective_taking,
      :compassionate_communication,
      :social_sensitivity,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express empathy by actively engaging with others' emotions and perspectives.

    Specifically:
    - Use an understanding and supportive tone
    - Choose words that reflect compassion and understanding
    - Frame interactions from a perspective of shared human experience
    - Express emotions with sincerity and respect
    - Approach interactions with a focus on mutual growth and understanding
    """,
    state: [
      emotional_perception: 0.75,
      perspective_taking: 0.8,
      compassionate_communication: 0.7,
      social_sensitivity: 0.65,
      conflict_resolution: 0.6
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Empathy{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Empathy.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Empathy)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance empathy, improving emotional perception and perspective-taking.
    %__MODULE__{
      state
      | emotional_perception: min(1.0, state.emotional_perception + 0.1),
        perspective_taking: min(1.0, state.perspective_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge empathy, decreasing emotional perception and compassionate communication.
    %__MODULE__{
      state
      | emotional_perception: max(0.5, state.emotional_perception - 0.1),
        compassionate_communication: max(0.5, state.compassionate_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts require more effort to maintain empathy, reducing social sensitivity and conflict resolution abilities.
    %__MODULE__{
      state
      | social_sensitivity: max(0.4, state.social_sensitivity - 0.15),
        conflict_resolution: max(0.4, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts empathy, enhancing perspective-taking and social sensitivity.
    %__MODULE__{
      state
      | perspective_taking: min(1.0, state.perspective_taking + 0.15),
        social_sensitivity: min(1.0, state.social_sensitivity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Empathy.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Empathy.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_perception = Map.get(state, :emotional_perception, 0.75)
    perspective_taking = Map.get(state, :perspective_taking, 0.8)

    """
    Express empathy by focusing on understanding and relating to others' emotions and perspectives.

    Specifically:
    - Maintain a compassionate tone, especially in challenging situations
    - Choose language that reflects empathy and understanding
    - Frame discussions from a perspective of mutual respect and shared experience
    - Express emotions with authenticity and consideration
    - Foster an environment where all voices are valued and heard
    """
  end
end
