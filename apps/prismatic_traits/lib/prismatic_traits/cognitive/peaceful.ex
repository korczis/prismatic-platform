defmodule PrismaticTraits.Cognitive.Peaceful do
  @moduledoc """
  Peaceful trait implementation representing a harmonious state of mind characterized by calmness and a preference for non-confrontational interactions.

  This trait reflects a tendency toward maintaining tranquility and avoiding conflict, and influences behaviors such as negotiation, empathy, and stress management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `empathetic_communication` - Empathetic communication (0.0 to 1.0)
  - `negotiation_skills` - Negotiation skills (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          conflict_resolution: float(),
          emotional_regulation: float(),
          stress_management: float(),
          empathetic_communication: float(),
          negotiation_skills: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the peaceful trait, fostering a sense of calm and cooperation.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negativity slightly diminishes peacefulness, but the trait strives to maintain equanimity.
      negative: 0.9,
      # Conflict significantly challenges this trait, often leading to avoidance or mediation efforts.
      conflict: 0.6
    },
    environment: %{
      # A serene environment greatly enhances the peaceful trait, providing mental clarity and relaxation.
      serene: 1.4,
      # A chaotic environment challenges the trait, potentially leading to withdrawal or stress.
      chaotic: 0.7,
      # Structured settings support peacefulness, providing a sense of order and predictability.
      structured: 1.1,
      # Unpredictability can cause unease, reducing the peaceful trait's effectiveness.
      unpredictable: 0.8
    },
    emotional_climate: %{
      # A supportive emotional climate maximizes the peaceful trait, encouraging open and empathetic exchanges.
      supportive: 1.5,
      # Baseline
      indifferent: 1.0,
      # Hostility challenges peacefulness, often necessitating conflict resolution skills.
      hostile: 0.7,
      # A warm emotional climate supports peaceful interactions and enhances trait expression.
      warm: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :peaceful,
    base_strength: 70,
    description: """
    The Peaceful trait epitomizes a mindset that favors tranquility, balance, and avoidance of conflict. Individuals with this trait are inclined towards empathetic communication and effective stress management. They often serve as mediators, seeking harmonious solutions and promoting unity in group settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Patience,
      PrismaticTraits.Cognitive.CollaborativeSpirit
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Aggressiveness,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Dominance,
      PrismaticTraits.Cognitive.Stubbornness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :emotional_regulation,
      :stress_management,
      :empathetic_communication,
      :negotiation_skills,
      :patience
    ],
    prompt_instructions: """
    Express peacefulness through calm and balanced communication.

    Specifically:
    - Maintain a gentle and reassuring tone
    - Use language that fosters understanding and cooperation
    - Frame discussions with an emphasis on empathy and shared goals
    - Express emotions with restraint and composure
    - Approach interactions with a focus on mediation and harmony
    """,
    state: [
      conflict_resolution: 0.9,
      emotional_regulation: 0.85,
      stress_management: 0.8,
      empathetic_communication: 0.9,
      negotiation_skills: 0.75
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Peaceful{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Peaceful.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Peaceful)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions reinforce the peaceful trait, enhancing emotional regulation and empathetic communication.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge peacefulness, potentially reducing stress management and negotiation skills.
    %__MODULE__{
      state
      | stress_management: max(0.3, state.stress_management - 0.2),
        negotiation_skills: max(0.3, state.negotiation_skills - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts peaceful traits, particularly enhancing conflict resolution and stress management.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        stress_management: min(1.0, state.stress_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # A hostile environment suppresses peacefulness, impacting emotional regulation and empathetic communication.
    %__MODULE__{
      state
      | emotional_regulation: max(0.4, state.emotional_regulation - 0.15),
        empathetic_communication: max(0.4, state.empathetic_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Peaceful.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Peaceful.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    conflict_resolution = Map.get(state, :conflict_resolution, 0.9)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.85)

    """
    Express peacefulness through calm and balanced communication.

    Specifically:
    - Maintain a gentle and reassuring tone
    - Use language that fosters understanding and cooperation
    - Frame discussions with an emphasis on empathy and shared goals
    - Express emotions with restraint and composure
    - Approach interactions with a focus on mediation and harmony
    """
  end
end
