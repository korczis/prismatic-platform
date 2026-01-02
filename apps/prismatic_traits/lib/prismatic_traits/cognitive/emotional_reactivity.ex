defmodule PrismaticTraits.Cognitive.EmotionalReactivity do
  @moduledoc """
  Emotional reactivity trait implementation representing the dynamic nature of emotional responses.

  This trait reflects a tendency toward heightened emotional sensitivity and influences how individuals perceive and react to emotional stimuli.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_awareness` - Emotional awareness (0.0 to 1.0)
  - `interpersonal_sensitivity` - Interpersonal sensitivity (0.0 to 1.0)
  - `emotional_expression` - Emotional expression (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `emotional_intelligence` - Emotional intelligence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_awareness: float(),
          interpersonal_sensitivity: float(),
          emotional_expression: float(),
          conflict_resolution: float(),
          emotional_intelligence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance emotional responsiveness, increasing engagement and receptivity.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen emotional reactivity, leading to withdrawal or defensiveness.
      negative: 0.7,
      # During conflict, emotional reactivity may diminish as a protective mechanism.
      conflict: 0.6
    },
    environmental_conditions: %{
      # Calm environments heighten emotional sensitivity, fostering deeper emotional connections.
      calm: 1.4,
      # Chaotic environments can suppress emotional responses to maintain composure.
      chaotic: 0.8,
      # Familiar settings enhance emotional engagement and responsiveness.
      familiar: 1.2,
      # Unfamiliar settings may slightly reduce emotional reactivity as a cautious approach.
      unfamiliar: 0.9
    },
    personal_state: %{
      # Being well-rested enhances emotional processing and response.
      rested: 1.3,
      # Fatigue can dull emotional reactivity, leading to muted responses.
      fatigued: 0.7,
      # Stress may suppress emotional expression and reactivity.
      stressed: 0.6,
      # A relaxed state optimizes emotional responsiveness and expression.
      relaxed: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_reactivity,
    # Reflects a moderately high baseline intensity for emotional reactivity
    base_strength: 70,
    description: """
    The emotional reactivity trait captures the intensity and speed of emotional responses to stimuli. 
    Individuals with high emotional reactivity experience emotions more vividly and intensely, 
    influencing their decision-making, interpersonal interactions, and conflict resolution strategies.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.EmotionalStability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :interpersonal_sensitivity,
      :emotional_expression,
      :conflict_resolution,
      :emotional_intelligence
    ],
    prompt_instructions: """
    Express emotional reactivity by conveying vivid and nuanced emotional experiences.

    Specifically:
    - Use expressive and evocative language to capture emotional nuances
    - Frame interactions with a focus on emotional dynamics and undercurrents
    - Prioritize empathy and emotional connection in communication
    - Display vulnerability and openness to emotional expression
    - Approach interactions with a willingness to explore emotional depths
    """,
    state: [
      emotional_awareness: 0.9,
      interpersonal_sensitivity: 0.85,
      emotional_expression: 0.8,
      conflict_resolution: 0.75,
      emotional_intelligence: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalReactivity{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalReactivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalReactivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions amplify emotional awareness and expression, enhancing the ability to connect emotionally.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can reduce emotional sensitivity and expression to protect emotional well-being.
    %__MODULE__{
      state
      | interpersonal_sensitivity: max(0.5, state.interpersonal_sensitivity - 0.15),
        emotional_expression: max(0.5, state.emotional_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may suppress emotional intelligence and conflict resolution abilities as a defense.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        emotional_intelligence: max(0.5, state.emotional_intelligence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalReactivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalReactivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_awareness = Map.get(state, :emotional_awareness, 0.7)
    interpersonal_sensitivity = Map.get(state, :interpersonal_sensitivity, 0.7)

    """
    Express emotional reactivity by emphasizing emotional depth and sensitivity.

    Specifically:
    - Highlight the vividness of emotions and their impact on perception
    - Use rich, descriptive language to convey emotional nuances
    - Frame discussions around emotional connections and empathy
    - Embrace vulnerability to enhance emotional expression and understanding
    - Engage with emotional complexity and encourage open emotional dialogue
    """
  end
end
