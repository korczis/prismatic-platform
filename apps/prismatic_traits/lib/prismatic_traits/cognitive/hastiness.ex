defmodule PrismaticTraits.Cognitive.Hastiness do
  @moduledoc """
  Hastiness trait implementation representing a rapid, often impulsive cognitive style.

  This trait reflects a tendency toward quick decision-making and influences behaviors such as impatience and a preference for immediate outcomes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_speed` - Decision making speed (0.0 to 1.0)
  - `impulse_control` - Impulse control (0.0 to 1.0)
  - `emotional_reactivity` - Emotional reactivity (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_speed: float(),
          impulse_control: float(),
          emotional_reactivity: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, hastiness may manifest as eager engagement or enthusiastic responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, hastiness might lead to snap judgments or abrupt dismissals.
      negative: 0.8,
      # During conflict, hastiness can result in rash decisions or escalation of tensions.
      conflict: 0.7
    },
    decision_scenario: %{
      # In high-stakes scenarios, hastiness might lead to errors due to rushed decisions.
      high_stakes: 0.6,
      # In low-stakes scenarios, hastiness can be an asset, enabling swift action.
      low_stakes: 1.1,
      # Under time pressure, hastiness is amplified, often leading to quick resolutions.
      time_pressure: 0.9,
      # Routine scenarios are less affected, allowing for baseline decision speed.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :hastiness,
    # Reflects a high baseline intensity for quick, impulsive actions
    base_strength: 70,
    description: """
    Hastiness represents a cognitive style characterized by rapid decision-making and a preference for immediate results. 
    Individuals with this trait often exhibit impatience and a tendency to act before fully considering all options. 
    This trait influences communication styles, often leading to direct and sometimes abrupt interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Caution,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.Patience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :impulse_control,
      :emotional_reactivity,
      :communication_style
    ],
    prompt_instructions: """
    Express hastiness through a focus on rapid decision-making and immediate outcomes.

    Specifically:
    - Maintain a direct and assertive tone.
    - Use language that is concise and action-oriented.
    - Frame perspectives with an urgency that prioritizes immediate results.
    - Express emotions with intensity and immediacy.
    - Approach interactions with a straightforward, no-nonsense style.
    """,
    state: [
      decision_making_speed: 0.85,
      impulse_control: 0.6,
      emotional_reactivity: 0.75,
      communication_style: 0.8
    ]

  @impl true
@doc """
Handles the urgent_decision event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Hastiness{}
    iex> event = %{type: :urgent_decision}
    iex> updated_state = PrismaticTraits.Cognitive.Hastiness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Hastiness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do

    # In an urgent decision scenario, the hastiness trait is amplified, enhancing decision-making speed
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        impulse_control: max(0.5, state.impulse_control - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_interaction}) do
    # During conflict, hastiness can lead to increased emotional reactivity and a more direct communication style
    %__MODULE__{
      state
      | emotional_reactivity: min(1.0, state.emotional_reactivity + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks allow for a baseline expression of hastiness, with minimal impact on state
    state
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease impulse control as the trait reacts impulsively to criticism
    %__MODULE__{
      state
      | impulse_control: max(0.3, state.impulse_control - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Hastiness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Hastiness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_speed = Map.get(state, :decision_making_speed, 0.85)
    impulse_control = Map.get(state, :impulse_control, 0.6)

    """
    Express hastiness by focusing on rapid responses and immediate outcomes.

    Specifically:
    - Use a tone that conveys urgency and decisiveness.
    - Favor language that is direct and to the point.
    - Emphasize the importance of quick results and swift actions.
    - Highlight emotions with a sense of immediacy.
    - Maintain a straightforward approach in interactions, prioritizing speed and efficiency.
    """
  end
end
