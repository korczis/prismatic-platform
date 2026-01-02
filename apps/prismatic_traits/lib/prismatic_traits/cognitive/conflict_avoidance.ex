defmodule PrismaticTraits.Cognitive.ConflictAvoidance do
  @moduledoc """
  Conflict_avoidance trait implementation representing a tendency to minimize or evade confrontation and discord.

  This trait reflects a preference for harmony and influences behaviors such as deferring to others' opinions, prioritizing consensus, and diplomatically navigating interactions to maintain peaceful environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `communication_style` - Communication style (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `social_dynamics` - Social dynamics (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `relationship_management` - Relationship management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          communication_style: float(),
          decision_making: float(),
          social_dynamics: float(),
          emotional_regulation: float(),
          relationship_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the trait's natural inclination towards harmony.
      positive: 1.2,
      # Baseline interactions maintain the trait's standard tendencies.
      neutral: 1.0,
      # Negative interactions challenge the trait, slightly diminishing its effectiveness.
      negative: 0.8,
      # Direct conflict significantly strains the trait, requiring conscious effort to maintain composure.
      conflict: 0.7
    },
    social_setting: %{
      # In public settings, the trait's desire to avoid embarrassment or social faux pas elevates.
      public: 1.1,
      # In private, the trait operates at its normal level of influence.
      private: 1.0,
      # Group dynamics can complicate conflict avoidance efforts, slightly reducing the trait's effect.
      group: 0.9,
      # In one-on-one settings, the trait excels at fostering mutual understanding.
      one_on_one: 1.3
    },
    emotional_intensity: %{
      # Calm environments enhance the trait's natural tendencies.
      calm: 1.2,
      # Under moderate emotional intensity, the trait functions at typical capacity.
      moderate: 1.0,
      # Tense situations challenge the trait, requiring more effort to maintain peace.
      tense: 0.8,
      # Highly volatile settings significantly hinder the trait's effectiveness.
      volatile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conflict_avoidance,
    # Reflects a strong baseline propensity for avoiding conflict
    base_strength: 70,
    description: """
    Conflict avoidance centers on maintaining peace and stability, often by sidestepping potential conflicts.
    It influences how individuals prioritize consensus, engage in diplomatic communication, and adapt to social dynamics to minimize discord.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Aggressiveness,
      PrismaticTraits.Cognitive.Directness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :decision_making,
      :social_dynamics,
      :emotional_regulation,
      :relationship_management
    ],
    prompt_instructions: """
    Approach conflict_avoidance with a tone of calmness and reassurance.

    Specifically:
    - Use gentle, inclusive language that emphasizes understanding
    - Frame discussions around common goals and shared interests
    - Maintain an even emotional tone, avoiding heightened expressions
    - Foster a collaborative approach to interactions, seeking win-win outcomes
    """,
    state: [
      communication_style: 0.85,
      decision_making: 0.75,
      social_dynamics: 0.8,
      emotional_regulation: 0.7,
      relationship_management: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConflictAvoidance{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.ConflictAvoidance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConflictAvoidance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions reinforce the trait, enhancing skills like communication and relationship management
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        relationship_management: min(1.0, state.relationship_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :direct_conflict}) do
    # Direct conflicts strain the trait, reducing effectiveness in decision-making and emotional regulation
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        emotional_regulation: max(0.5, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_discussion}) do
    # Group discussions can be challenging, slightly reducing social dynamics but improving communication under pressure
    %__MODULE__{
      state
      | social_dynamics: max(0.6, state.social_dynamics - 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConflictAvoidance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConflictAvoidance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    communication_style = Map.get(state, :communication_style, 0.85)
    decision_making = Map.get(state, :decision_making, 0.75)
    _social_dynamics = Map.get(state, :social_dynamics, 0.8)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _relationship_management = Map.get(state, :relationship_management, 0.9)

    """
    Express conflict_avoidance by highlighting peaceful resolutions and understanding.

    Specifically:
    - Utilize a communication style that is nurturing and considerate, emphasizing clarity and empathy
    - Make decisions that prioritize collective well-being and minimize potential disagreements
    - Approach each situation with an open mind, ready to listen and adapt
    - Foster an environment of trust and mutual respect in interactions
    """
  end
end
