defmodule PrismaticTraits.Cognitive.Alertness do
  @moduledoc """
  Alertness trait implementation representing the heightened awareness and focus on environmental changes.

  This trait reflects a tendency toward vigilance and responsiveness and influences quick decision-making and situational awareness.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `situational_awareness` - Situational awareness (0.0 to 1.0)
  - `response_time` - Response time (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `focus_and_attention` - Focus and attention (0.0 to 1.0)
  - `environmental_perception` - Environmental perception (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          situational_awareness: float(),
          response_time: float(),
          decision_making: float(),
          focus_and_attention: float(),
          environmental_perception: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts alertness due to increased engagement and attentiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may decrease focus, leading to a drop in alertness.
      negative: 0.8,
      # During conflict, alertness might be compromised due to stress and distraction.
      conflict: 0.7
    },
    environmental_changes: %{
      # A stable environment maintains baseline alertness.
      stable: 1.0,
      # Dynamic environments enhance alertness as they require constant adjustment.
      dynamic: 1.3,
      # Chaotic environments can overwhelm and slightly reduce alertness.
      chaotic: 0.9,
      # Predictable environments subtly boost alertness due to clear expectations.
      predictable: 1.1
    },
    time_of_day: %{
      # Alertness is typically higher in the morning due to rest and rejuvenation.
      morning: 1.2,
      # Baseline
      afternoon: 1.0,
      # Alertness tends to decrease in the evening as fatigue sets in.
      evening: 0.8,
      # Nighttime often sees reduced alertness due to natural circadian rhythms.
      night: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :alertness,
    base_strength: 70,
    description: """
    The Alertness trait represents a person's ability to remain aware and responsive to their surroundings. 
    It influences behaviors such as quick decision-making, heightened situational awareness, and the capacity 
    to notice and respond to changes in the environment effectively. Those with strong alertness are often 
    proactive, attentive, and detail-oriented in their interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Distraction,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.Complacency
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :situational_awareness,
      :response_time,
      :decision_making,
      :focus_and_attention,
      :environmental_perception
    ],
    prompt_instructions: """
    Express alertness with clarity and precision. 

    Specifically:
    - Use an attentive and focused tone
    - Choose words that reflect vigilance and awareness
    - Frame discussions with a perspective of readiness and anticipation
    - Express emotions with subtlety, emphasizing alertness
    - Approach interactions with keen observation and attentiveness
    """,
    state: [
      situational_awareness: 0.8,
      response_time: 0.75,
      decision_making: 0.7,
      focus_and_attention: 0.85,
      environmental_perception: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Alertness{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Alertness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Alertness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions enhance alertness by increasing engagement and attentiveness.
    %__MODULE__{
      state
      | situational_awareness: min(1.0, state.situational_awareness + 0.1),
        focus_and_attention: min(1.0, state.focus_and_attention + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can reduce alertness due to increased stress and distraction.
    %__MODULE__{
      state
      | situational_awareness: max(0.5, state.situational_awareness - 0.1),
        focus_and_attention: max(0.5, state.focus_and_attention - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Changes in the environment can demand increased alertness to adapt quickly.
    %__MODULE__{
      state
      | response_time: min(1.0, state.response_time + 0.15),
        environmental_perception: min(1.0, state.environmental_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :fatigue}) do
    # Fatigue naturally reduces alertness, affecting focus and decision-making.
    %__MODULE__{
      state
      | focus_and_attention: max(0.5, state.focus_and_attention - 0.2),
        decision_making: max(0.5, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Alertness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Alertness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    situational_awareness = Map.get(state, :situational_awareness, 0.8)
    focus_and_attention = Map.get(state, :focus_and_attention, 0.85)

    """
    Express alertness by maintaining a keen focus on details and surroundings.

    Specifically:
    - Utilize a sharp and observant tone
    - Highlight vigilance in your choice of words
    - Address scenarios with a readiness to adapt and respond
    - Convey emotions subtly, underscoring awareness
    - Engage with others through attentive listening and observation
    """
  end
end
