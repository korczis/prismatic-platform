defmodule PrismaticTraits.Cognitive.ResistanceToChange do
  @moduledoc """
  Resistance_to_change trait implementation representing the reluctance to embrace new ideas or methods.

  This trait reflects a tendency toward maintaining the status quo and influences decision-making, adaptability, and openness to new experiences.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `openness_to_experience` - Openness to experience (0.0 to 1.0)
  - `comfort_with_routine` - Comfort with routine (0.0 to 1.0)
  - `risk_aversion` - Risk aversion (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          adaptability: float(),
          openness_to_experience: float(),
          comfort_with_routine: float(),
          risk_aversion: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce existing beliefs, enhancing resistance
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly reduce resistance as they challenge existing beliefs
      negative: 0.8,
      # In conflict situations, resistance may significantly decrease due to pressure to adapt
      conflict: 0.7
    },
    change_environment: %{
      # A stable environment reinforces resistance by providing no impetus for change
      stable: 1.3,
      # A dynamic environment challenges resistance, requiring adaptation
      dynamic: 0.9,
      # In chaotic environments, resistance is further reduced due to necessity for flexibility
      chaotic: 0.8,
      # Supportive environments may slightly increase resistance as comfort zones are reinforced
      supportive: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :resistance_to_change,
    base_strength: 70,
    description: """
    Resistance to change represents a cognitive inclination to maintain existing patterns and resist alterations.
    This trait influences decision-making processes, adaptability to new circumstances, and openness to unfamiliar ideas.
    Individuals with a high resistance to change may prefer structured environments and familiar routines.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :adaptability,
      :openness_to_experience,
      :comfort_with_routine,
      :risk_aversion
    ],
    prompt_instructions: """
    Express resistance_to_change by emphasizing stability and continuity.

    Specifically:
    - Maintain a consistent and steady tone
    - Use language that reinforces certainty and predictability
    - Frame perspectives with an emphasis on tradition and reliability
    - Express emotions with restraint and composure
    - Approach interactions with a preference for established protocols
    """,
    state: [
      decision_making: 0.75,
      adaptability: 0.5,
      openness_to_experience: 0.4,
      comfort_with_routine: 0.85,
      risk_aversion: 0.7
    ]

  @impl true
@doc """
Handles the familiar_situation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ResistanceToChange{}
    iex> event = %{type: :familiar_situation}
    iex> updated_state = PrismaticTraits.Cognitive.ResistanceToChange.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ResistanceToChange)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :familiar_situation}) do

    # Familiar situations reinforce comfort with routine and decision-making stability.
    %__MODULE__{
      state
      | comfort_with_routine: min(1.0, state.comfort_with_routine + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unfamiliar_situation}) do
    # Unfamiliar situations challenge the trait by requiring adaptability and openness.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.15),
        openness_to_experience: max(0.2, state.openness_to_experience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_change_experience}) do
    # Positive change experiences can slightly reduce resistance by demonstrating benefits.
    %__MODULE__{
      state
      | risk_aversion: max(0.2, state.risk_aversion - 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_change_experience}) do
    # Negative change experiences reinforce resistance by highlighting potential risks.
    %__MODULE__{
      state
      | risk_aversion: min(1.0, state.risk_aversion + 0.1),
        comfort_with_routine: min(1.0, state.comfort_with_routine + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ResistanceToChange.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ResistanceToChange.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.75)
    adaptability = Map.get(state, :adaptability, 0.5)
    _openness_to_experience = Map.get(state, :openness_to_experience, 0.4)
    comfort_with_routine = Map.get(state, :comfort_with_routine, 0.85)
    _risk_aversion = Map.get(state, :risk_aversion, 0.7)

    """
    Express resistance_to_change by highlighting stability and reliability in decision-making.

    Specifically:
    - Emphasize consistent and reliable decision-making processes
    - Maintain a preference for familiar routines and structures
    - Approach situations with a cautious and deliberate mindset
    - Reinforce the benefits of maintaining established practices
    """
  end
end
