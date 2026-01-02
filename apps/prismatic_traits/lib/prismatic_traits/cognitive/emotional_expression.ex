defmodule PrismaticTraits.Cognitive.EmotionalExpression do
  @moduledoc """
  Emotional expression trait implementation representing the nuanced capacity to express, perceive, and manage emotions.

  This trait reflects a tendency toward heightened emotional awareness and influences reactions in interpersonal communications, empathy, and emotional regulation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_awareness` - Emotional awareness (0.0 to 1.0)
  - `empathy` - Empathy (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `interpersonal_communication` - Interpersonal communication (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_awareness: float(),
          empathy: float(),
          emotional_regulation: float(),
          interpersonal_communication: float(),
          conflict_resolution: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances emotional resonance and connection.
      positive: 1.2,
      # Baseline, where emotional expression remains balanced and controlled.
      neutral: 1.0,
      # During negative interactions, emotional expression may become more intense or defensive.
      negative: 0.8,
      # In conflict, the trait may lead to heightened emotional responses or withdrawal.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, emotional expression is more fluid and open.
      familiar: 1.3,
      # In new environments, there might be a cautious approach to emotional sharing.
      unfamiliar: 0.9,
      # Supportive settings amplify this trait, enabling deeper emotional engagement.
      supportive: 1.4,
      # In unsupportive settings, emotional expression may be suppressed or cautious.
      unsupportive: 0.6
    },
    stress_level: %{
      # Low stress levels allow for more genuine and clear emotional expression.
      low: 1.1,
      # Baseline, where emotional expression remains steady.
      moderate: 1.0,
      # High stress can lead to emotional volatility or shutdown.
      high: 0.7,
      # Extreme stress may significantly dampen or distort emotional expression.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_expression,
    base_strength: 72,
    description: """
    The Emotional Expression trait embodies the ability to articulate emotions effectively, interpret others' emotions accurately, and manage emotional exchanges with finesse. 

    It influences behaviors such as active listening, empathetic responses, and adaptive communication styles tailored to emotional contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.AdaptiveCommunication,
      PrismaticTraits.Cognitive.SocialIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.EmotionalDetachment,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :empathy,
      :emotional_regulation,
      :interpersonal_communication,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express emotional expression with depth and authenticity.

    Specifically:
    - Use a warm and inviting tone
    - Choose language that conveys empathy and understanding
    - Frame interactions from a perspective of shared emotional experience
    - Express emotions openly and encourage others to do the same
    - Approach interactions with patience and sensitivity to emotional cues
    """,
    state: [
      emotional_awareness: 0.8,
      empathy: 0.85,
      emotional_regulation: 0.75,
      interpersonal_communication: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalExpression{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalExpression.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalExpression)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions boost emotional awareness and empathy, fostering open emotional exchanges.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge emotional regulation and conflict resolution skills, leading to potential strain.
    %__MODULE__{
      state
      | emotional_regulation: max(0.6, state.emotional_regulation - 0.15),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_setting}) do
    # Supportive settings enhance emotional expression, allowing for deeper interpersonal communication.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.2),
        empathy: min(1.0, state.empathy + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can undermine emotional regulation, affecting emotional expressions and awareness.
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.2),
        emotional_awareness: max(0.6, state.emotional_awareness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalExpression.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalExpression.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    empathy = Map.get(state, :empathy, 0.85)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.75)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express emotional expression by valuing emotional depth and empathy.

    Specifically:
    - Use a warm and inviting tone to foster connection
    - Incorporate empathetic language that reflects understanding
    - View interactions through the lens of shared emotions
    - Encourage open expression of emotions, enhancing interpersonal communication
    """
  end
end
