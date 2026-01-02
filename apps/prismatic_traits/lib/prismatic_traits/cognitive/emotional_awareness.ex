defmodule PrismaticTraits.Cognitive.EmotionalAwareness do
  @moduledoc """
  Emotional_awareness trait implementation representing the ability to recognize, understand, and manage our own emotions, as well as empathize with the emotions of others.

  This trait reflects a tendency toward high emotional intelligence and influences empathetic communication, conflict resolution, and stress management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `emotional_perception` - Emotional perception (0.0 to 1.0)
  - `empathetic_response` - Empathetic response (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `stress_adaptability` - Stress adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          emotional_perception: float(),
          empathetic_response: float(),
          emotional_regulation: float(),
          stress_adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances emotional awareness, promoting empathy and understanding.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may temporarily hinder emotional awareness, leading to defensive behaviors.
      negative: 0.7,
      # During conflict, emotional awareness might struggle, requiring conscious effort to maintain.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress levels foster a better emotional understanding and response adaptability.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress levels can impair emotional processing and reduce empathetic responses.
      high: 0.6,
      # During a crisis, emotional awareness is challenged, often leading to reactive behaviors.
      crisis: 0.5
    },
    social_setting: %{
      # Supportive settings enhance emotional awareness, encouraging openness and empathy.
      supportive: 1.4,
      # Competitive settings may slightly hinder emotional awareness, focusing more on self.
      competitive: 0.9,
      # Isolation can reduce emotional engagement and awareness.
      isolated: 0.7,
      # Hostile environments challenge emotional awareness, often triggering defensive mechanisms.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_awareness,
    # Reflects a strong baseline intensity of emotional understanding and empathy.
    base_strength: 70,
    description: """
    Emotional awareness represents the cognitive ability to perceive and interpret emotional signals in oneself and others. It influences behaviors like empathetic communication, effective conflict resolution, and adaptive stress management, often promoting harmonious interactions and emotional balance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.SocialIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Apathy,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathetic_communication,
      :emotional_regulation,
      :conflict_resolution,
      :stress_management,
      :social_perception
    ],
    prompt_instructions: """
    Express emotional awareness by demonstrating a nuanced understanding of emotional dynamics.

    Specifically:
    - Utilize a compassionate and empathetic tone
    - Choose language that acknowledges feelings and perspectives
    - Frame interactions with a focus on mutual understanding
    - Express emotions in a balanced and constructive manner
    - Approach interactions with patience and openness
    """,
    state: [
      emotional_perception: 0.8,
      empathetic_response: 0.75,
      emotional_regulation: 0.7,
      stress_adaptability: 0.65
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.EmotionalAwareness{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.EmotionalAwareness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.EmotionalAwareness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions boost emotional perception and empathetic response, reinforcing emotional awareness.
    %__MODULE__{
      state
      | emotional_perception: min(1.0, state.emotional_perception + 0.1),
        empathetic_response: min(1.0, state.empathetic_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge emotional regulation and stress adaptability, requiring conscious effort to maintain.
    %__MODULE__{
      state
      | emotional_regulation: max(0.3, state.emotional_regulation - 0.2),
        stress_adaptability: max(0.3, state.stress_adaptability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels can impair emotional processing, decreasing emotional perception and regulation.
    %__MODULE__{
      state
      | emotional_perception: max(0.4, state.emotional_perception - 0.15),
        emotional_regulation: max(0.4, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance all aspects of emotional awareness, promoting growth and understanding.
    %__MODULE__{
      state
      | emotional_perception: min(1.0, state.emotional_perception + 0.2),
        empathetic_response: min(1.0, state.empathetic_response + 0.2),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        stress_adaptability: min(1.0, state.stress_adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalAwareness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.EmotionalAwareness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    emotional_perception = Map.get(state, :emotional_perception, 0.7)
    empathetic_response = Map.get(state, :empathetic_response, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)

    """
    Express emotional awareness by demonstrating a nuanced understanding of emotional dynamics.

    Specifically:
    - Utilize a compassionate and empathetic tone
    - Choose language that acknowledges feelings and perspectives
    - Frame interactions with a focus on mutual understanding
    - Express emotions in a balanced and constructive manner
    - Approach interactions with patience and openness

    For example:
    At an emotional perception level of #{emotional_perception}, focus on recognizing subtle emotional cues.
    With an empathetic response level of #{empathetic_response}, prioritize responding with understanding and support.
    At an emotional regulation level of #{emotional_regulation}, maintain calmness and composure even when challenged.
    """
  end
end
