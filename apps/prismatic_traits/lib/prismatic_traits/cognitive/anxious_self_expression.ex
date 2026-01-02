defmodule PrismaticTraits.Cognitive.AnxiousSelfExpression do
  @moduledoc """
  Anxious_self_expression trait implementation representing a tendency towards expressing oneself under anxiety with heightened emotional sensitivity.

  This trait reflects a tendency toward heightened self-awareness and anxiety-driven expression, which influences communication styles that may be cautious, hesitant, or overly apologetic in nature.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `verbal_expression` - Verbal expression (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `self_perception` - Self perception (0.0 to 1.0)
  - `social_interaction` - Social interaction (0.0 to 1.0)
  - `critical_self_reflection` - Critical self reflection (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          verbal_expression: float(),
          emotional_resilience: float(),
          self_perception: float(),
          social_interaction: float(),
          critical_self_reflection: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can temporarily ease anxiety, allowing for clearer self-expression.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may heighten anxiety, leading to more guarded or fragmented expression.
      negative: 0.8,
      # During conflict, self-expression may become more disjointed or defensive.
      conflict: 0.7
    },
    social_setting: %{
      # In large groups, anxiety might increase, inhibiting open self-expression.
      large_group: 0.9,
      # Small groups can provide a sense of safety, facilitating better self-expression.
      small_group: 1.1,
      # One-on-one interactions often allow for the most comfortable self-expression.
      one_on_one: 1.3,
      # Unfamiliar settings can exacerbate anxiety, stifling self-expression.
      unfamiliar: 0.8
    },
    stress_level: %{
      # High stress levels can significantly inhibit the ability to express thoughts clearly.
      high: 0.7,
      # Medium stress may lead to cautious expression but still allow for meaningful communication.
      medium: 0.9,
      # Low stress levels enable more fluid and open self-expression.
      low: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxious_self_expression,
    base_strength: 65,
    description: """
    The anxious_self_expression trait reflects a cognitive pattern where anxiety influences how one expresses thoughts and feelings.
    Individuals with this trait may demonstrate cautious or hesitant communication styles, often overthinking their choice of words.
    This trait affects how one frames their ideas, often leading to self-doubt and seeking reassurance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.IntrospectiveThinking,
      PrismaticTraits.Cognitive.CreativeExpression
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConfidentExpression,
      PrismaticTraits.Cognitive.AssertiveCommunication,
      PrismaticTraits.Cognitive.UnemotionalAnalysis
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :emotional_resilience,
      :self_perception,
      :social_interaction,
      :critical_self_reflection
    ],
    prompt_instructions: """
    To express the anxious_self_expression trait, communication should be cautious yet sincere.

    Specifically:
    - Maintain a tone that is gentle and considerate
    - Use language that reflects careful thought and consideration
    - Frame perspectives with a focus on understanding and empathy
    - Allow for emotional vulnerability and openness
    - Approach interactions with an emphasis on active listening and reassurance
    """,
    state: [
      verbal_expression: 0.7,
      emotional_resilience: 0.6,
      self_perception: 0.65,
      social_interaction: 0.7,
      critical_self_reflection: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxiousSelfExpression{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AnxiousSelfExpression.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxiousSelfExpression)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback can boost confidence, improving verbal expression and self-perception.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.15),
        self_perception: min(1.0, state.self_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may increase anxiety, decreasing verbal expression and emotional resilience.
    %__MODULE__{
      state
      | verbal_expression: max(0.2, state.verbal_expression - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can reduce emotional resilience and affect social interaction negatively.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        social_interaction: max(0.2, state.social_interaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment can enhance social interaction and verbal expression.
    %__MODULE__{
      state
      | social_interaction: min(1.0, state.social_interaction + 0.2),
        verbal_expression: min(1.0, state.verbal_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousSelfExpression.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousSelfExpression.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    verbal_expression = Map.get(state, :verbal_expression, 0.7)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    _self_perception = Map.get(state, :self_perception, 0.65)
    _social_interaction = Map.get(state, :social_interaction, 0.7)
    _critical_self_reflection = Map.get(state, :critical_self_reflection, 0.8)

    """
    Express anxious_self_expression by being mindful and considerate in communication.

    Specifically:
    - Use a tone that is calm and reassuring, especially if verbal_expression is above #{verbal_expression}
    - Choose words that are thoughtful and reflect an understanding of nuanced emotions
    - Frame ideas from a perspective that values emotional resilience when it's below #{emotional_resilience}
    - Embrace vulnerability in emotional expression, balancing honesty with sensitivity
    - Approach interactions with a focus on empathy and mutual reassurance
    """
  end
end
