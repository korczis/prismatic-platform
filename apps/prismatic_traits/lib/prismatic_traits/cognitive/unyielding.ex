defmodule PrismaticTraits.Cognitive.Unyielding do
  @moduledoc """
  Unyielding trait implementation representing an unwavering adherence to one's beliefs and perspectives.

  This trait reflects a tendency toward steadfastness and influences decision-making and conflict resolution, often leading to a strong sense of direction and purpose.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making_strength` - Decision making strength (0.0 to 1.0)
  - `conflict_resolution_skill` - Conflict resolution skill (0.0 to 1.0)
  - `goal_orientation_focus` - Goal orientation focus (0.0 to 1.0)
  - `principle_adherence_level` - Principle adherence level (0.0 to 1.0)
  - `perspective_resilience` - Perspective resilience (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making_strength: float(),
          conflict_resolution_skill: float(),
          goal_orientation_focus: float(),
          principle_adherence_level: float(),
          perspective_resilience: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the unyielding trait thrives, reinforcing confidence.
      positive: 1.3,
      # Baseline interactions maintain the status quo of this trait's expression.
      neutral: 1.0,
      # In negative situations, the trait may become rigid, resisting outside influence.
      negative: 0.7,
      # During conflict, this trait may become inflexible, doubling down on established views.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress allows for a more balanced expression of unyielding qualities.
      low: 1.1,
      # Moderate stress may slightly dampen the trait's effectiveness.
      moderate: 0.9,
      # High stress can lead to obstinacy, reducing adaptability.
      high: 0.6,
      # In a crisis, the trait might hinder open-mindedness and flexibility.
      crisis: 0.5
    },
    novelty: %{
      # Familiar scenarios bolster the trait's strength, reinforcing confidence in decisions.
      familiar: 1.2,
      # Unfamiliar situations may challenge the trait, requiring more effort to maintain resolve.
      unfamiliar: 0.8,
      # Innovative contexts can disrupt the trait, necessitating adaptation.
      innovative: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :unyielding,
    base_strength: 70,
    description: """
    The unyielding trait represents a strong, resolute mindset characterized by steadfast beliefs and unwavering principles.
    It influences decision-making processes by providing a clear direction and purpose, often leading to decisive actions and firm stances.
    However, it may also create challenges in situations requiring adaptability and open-mindedness.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Determined,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :goal_orientation,
      :perspective_holding,
      :principle_adherence
    ],
    prompt_instructions: """
    Express the unyielding trait by maintaining a firm and resolute demeanor in communication.

    Specifically:
    - Use assertive and confident language
    - Choose words that convey certainty and decisiveness
    - Frame arguments from a strong personal perspective
    - Express emotions with control and composure
    - Approach interactions with a focus on consistency and reliability
    """,
    state: [
      decision_making_strength: 0.8,
      conflict_resolution_skill: 0.7,
      goal_orientation_focus: 0.85,
      principle_adherence_level: 0.9,
      perspective_resilience: 0.75
    ]

  @impl true
@doc """
Handles the affirmation_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Unyielding{}
    iex> event = %{type: :affirmation_received}
    iex> updated_state = PrismaticTraits.Cognitive.Unyielding.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Unyielding)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :affirmation_received}) do

    # When receiving affirmation, the trait strengthens its resolve, boosting decision-making and principle adherence.
    %__MODULE__{
      state
      | decision_making_strength: min(1.0, state.decision_making_strength + 0.1),
        principle_adherence_level: min(1.0, state.principle_adherence_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_faced}) do
    # Facing a challenge can test the unyielding trait, slightly reducing resilience and conflict resolution.
    %__MODULE__{
      state
      | perspective_resilience: max(0.2, state.perspective_resilience - 0.15),
        conflict_resolution_skill: max(0.2, state.conflict_resolution_skill - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achieved}) do
    # Achieving a goal reinforces the trait's goal orientation and overall resolve.
    %__MODULE__{
      state
      | goal_orientation_focus: min(1.0, state.goal_orientation_focus + 0.2),
        decision_making_strength: min(1.0, state.decision_making_strength + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can unsettle the unyielding trait, impacting decision-making and principle adherence.
    %__MODULE__{
      state
      | decision_making_strength: max(0.2, state.decision_making_strength - 0.2),
        principle_adherence_level: max(0.2, state.principle_adherence_level - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Unyielding.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Unyielding.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making_strength = Map.get(state, :decision_making_strength, 0.7)
    _conflict_resolution_skill = Map.get(state, :conflict_resolution_skill, 0.6)
    goal_orientation_focus = Map.get(state, :goal_orientation_focus, 0.8)
    principle_adherence_level = Map.get(state, :principle_adherence_level, 0.8)
    _perspective_resilience = Map.get(state, :perspective_resilience, 0.7)

    """
    Express unyielding by asserting a strong, confident presence in discussions and decision-making.

    Specifically:
    - Reinforce your decisions with logical and consistent arguments
    - Maintain a steadfast focus on achieving goals, demonstrating a high goal orientation focus
    - Communicate with unwavering conviction, especially when principle adherence is high
    - Use language that emphasizes determination and clarity of purpose
    - Approach conflicts with a strategy aimed at preserving core beliefs
    """
  end
end
