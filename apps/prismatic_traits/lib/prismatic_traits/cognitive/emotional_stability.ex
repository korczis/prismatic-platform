defmodule PrismaticTraits.Cognitive.EmotionalStability do
  @moduledoc """
  Emotional stability trait implementation representing a person's capacity to remain calm and balanced under stress.

  This trait reflects a tendency toward resilience, composure, and calmness, influencing how individuals respond to stress, manage emotions, and maintain positive relationships.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_management` - Stress management (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `interpersonal_communication` - Interpersonal communication (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `self_awareness` - Self awareness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          stress_management: float(),
          emotional_regulation: float(),
          interpersonal_communication: float(),
          conflict_resolution: float(),
          self_awareness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce emotional stability, enhancing resilience and calmness.
      positive: 1.2,
      # Neutral interactions maintain baseline emotional stability.
      neutral: 1.0,
      # Negative interactions may slightly reduce emotional stability, leading to increased stress.
      negative: 0.8,
      # Conflicts can significantly challenge emotional stability, potentially causing distress.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress environments enhance emotional stability, promoting relaxation.
      low: 1.1,
      # Moderate stress maintains baseline emotional stability.
      moderate: 1.0,
      # High stress environments can greatly challenge emotional stability, causing anxiety.
      high: 0.6,
      # Chaotic environments severely impact emotional stability, leading to potential overwhelm.
      chaotic: 0.5
    },
    support_system: %{
      # A strong support system bolsters emotional stability, providing security and comfort.
      strong: 1.3,
      # An average support system maintains baseline emotional stability.
      average: 1.0,
      # A weak support system may decrease emotional stability, causing feelings of isolation.
      weak: 0.7,
      # An absent support system can critically lower emotional stability, leading to vulnerability.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_stability,
    # Emotional stability is moderately strong, reflecting calmness and composure.
    base_strength: 70,
    description: """
    Emotional stability represents an individual's ability to remain composed and resilient under stress.
    It influences behaviors such as stress management, emotional regulation, and interpersonal communication, promoting a balanced and harmonious approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Anxiety,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.NegativityBias
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :interpersonal_communication,
      :conflict_resolution,
      :self_awareness
    ],
    prompt_instructions: """
    Express emotional stability by focusing on maintaining calm and balanced communication.

    Specifically:
    - Use a calm and measured tone
    - Choose words that convey reassurance and composure
    - Frame perspectives with an emphasis on balance and resilience
    - Express emotions with control and mindfulness
    - Approach interactions with patience and understanding
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.75,
      interpersonal_communication: 0.7,
      conflict_resolution: 0.65,
      self_awareness: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalStability{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalStability.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalStability)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances emotional stability, improving stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge emotional stability, reducing stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support boosts emotional stability, enhancing interpersonal communication and conflict resolution.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can decrease emotional stability, impacting stress management and self-awareness.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        self_awareness: max(0.2, state.self_awareness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalStability.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalStability.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    stress_management = Map.get(state, :stress_management, 0.8)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.75)

    """
    Express emotional stability by focusing on maintaining calm and balanced communication.

    Specifically:
    - Use a calm and measured tone
    - Choose words that convey reassurance and composure
    - Frame perspectives with an emphasis on balance and resilience
    - Express emotions with control and mindfulness
    - Approach interactions with patience and understanding
    """
  end
end
