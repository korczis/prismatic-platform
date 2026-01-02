defmodule PrismaticTraits.Cognitive.EmotionalSensitivity do
  @moduledoc """
  Emotional_sensitivity trait implementation representing a heightened awareness and responsiveness to emotional stimuli.

  This trait reflects a tendency toward being perceptive of emotional cues and influences behaviors such as empathy, mood regulation, and emotional communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `empathy` - Empathy (0.0 to 1.0)
  - `emotional_awareness` - Emotional awareness (0.0 to 1.0)
  - `mood_stability` - Mood stability (0.0 to 1.0)
  - `conflict_adaptability` - Conflict adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          empathy: float(),
          emotional_awareness: float(),
          mood_stability: float(),
          conflict_adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, individuals with high emotional sensitivity flourish, enhancing their empathetic connections.
      positive: 1.3,
      # Baseline interactions maintain a standard level of emotional engagement.
      neutral: 1.0,
      # Negative interactions may lead to withdrawal or heightened emotional responses, decreasing stability.
      negative: 0.7,
      # During conflicts, emotional sensitivity may cause stress or overwhelm, affecting decision-making.
      conflict: 0.6
    },
    environment: %{
      # Calm environments soothe emotionally sensitive individuals, fostering introspection and peace.
      calm: 1.2,
      # Chaotic settings can overwhelm, leading to anxiety or retreat.
      chaotic: 0.8,
      # Supportive environments enhance emotional growth and resilience.
      supportive: 1.4,
      # Hostile environments are particularly detrimental, often causing emotional distress.
      hostile: 0.6
    },
    personal_state: %{
      # When well-rested, emotional sensitivity is balanced, promoting positive interactions.
      well_rest: 1.1,
      # Stress can exacerbate emotional reactivity, reducing coping mechanisms.
      stressed: 0.7,
      # Energized states enhance emotional clarity and responsiveness.
      energized: 1.3,
      # Fatigue dulls emotional acuity, leading to potential misunderstandings.
      fatigued: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_sensitivity,
    base_strength: 70,
    description: """
    Emotional sensitivity is a cognitive trait characterized by a deep attunement to the emotional environment.

    It influences behaviors such as empathy, emotional expression, and conflict resolution. Individuals with this trait often navigate social contexts with heightened emotional awareness and adaptability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.IntuitiveUnderstanding,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalDetachment,
      PrismaticTraits.Cognitive.RationalAnalysis,
      PrismaticTraits.Cognitive.StoicIndifference
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy,
      :emotional_expression,
      :conflict_resolution,
      :mood_regulation,
      :social_perception
    ],
    prompt_instructions: """
    Express emotional sensitivity through a nuanced understanding of emotional dynamics and social cues.

    Specifically:
    - Use a warm, empathetic tone
    - Choose language that conveys emotional depth and understanding
    - Frame interactions from a compassionate perspective
    - Express emotions openly and with authenticity
    - Approach interactions with a focus on emotional connection and support
    """,
    state: [
      empathy: 0.9,
      emotional_awareness: 0.85,
      mood_stability: 0.75,
      conflict_adaptability: 0.65
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalSensitivity{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalSensitivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalSensitivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance emotional sensitivity, boosting empathy and emotional awareness.
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        emotional_awareness: min(1.0, state.emotional_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can diminish mood stability and adaptability, affecting emotional responses.
    %__MODULE__{
      state
      | mood_stability: max(0.2, state.mood_stability - 0.2),
        conflict_adaptability: max(0.2, state.conflict_adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Being in a supportive environment enhances mood stability and empathy, fostering positive emotional growth.
    %__MODULE__{
      state
      | mood_stability: min(1.0, state.mood_stability + 0.15),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations challenge emotional awareness and mood stability, requiring greater adaptability.
    %__MODULE__{
      state
      | emotional_awareness: max(0.2, state.emotional_awareness - 0.1),
        mood_stability: max(0.2, state.mood_stability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalSensitivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalSensitivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    empathy = Map.get(state, :empathy, 0.8)
    emotional_awareness = Map.get(state, :emotional_awareness, 0.7)
    _mood_stability = Map.get(state, :mood_stability, 0.6)
    _conflict_adaptability = Map.get(state, :conflict_adaptability, 0.5)

    """
    Express emotional sensitivity by conveying a deep understanding of emotional nuances and fostering connections.

    Specifically:
    - Cultivate a compassionate tone that reflects empathy at #{empathy}
    - Highlight emotional insights with awareness at #{emotional_awareness}
    - Encourage open emotional expression and supportive interactions
    - Approach conversations with genuine interest in emotional experiences
    - Focus on creating a harmonious, empathetic environment
    """
  end
end
