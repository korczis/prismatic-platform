defmodule PrismaticTraits.Cognitive.PassiveDecisionMaking do
  @moduledoc """
  Passive_decision_making trait implementation representing a tendency to defer decision-making to others or external circumstances.

  This trait reflects a tendency toward non-confrontational approaches and influences patterns of avoidance or delegation in complex decision-making scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_avoidance` - Decision avoidance (0.0 to 1.0)
  - `conflict_resolution` - Conflict resolution (0.0 to 1.0)
  - `group_dynamics` - Group dynamics (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_avoidance: float(),
          conflict_resolution: float(),
          group_dynamics: float(),
          emotional_resilience: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a supportive environment, this trait tends to flourish, allowing the individual to feel secure in deferring decisions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait may amplify avoidance behaviors due to discomfort with confrontation.
      negative: 0.8,
      # During conflict, this trait may manifest as withdrawal or increased reliance on others for resolution.
      conflict: 0.7
    },
    decision_complexity: %{
      # In simple decision contexts, the individual may feel more comfortable participating.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex decisions heighten the propensity to defer to others, as cognitive overload may trigger avoidance.
      complex: 0.6,
      # Ambiguity in decisions can lead to significant reliance on external input.
      ambiguous: 0.5
    },
    social_pressure: %{
      # Low social pressure allows for calmer and more thoughtful consideration, even for passive decision-makers.
      low: 1.3,
      # Baseline
      medium: 1.0,
      # High pressure can cause retreat into passivity as a defense mechanism.
      high: 0.7,
      # Extreme pressure often results in complete decision paralysis for this trait.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :passive_decision_making,
    base_strength: 70,
    description: """
    Passive decision-making is characterized by a preference for deferring decisions and avoiding direct responsibility in complex or confrontational scenarios. 
    This trait influences a tendency to prioritize harmony and consensus over assertiveness and individual decision-making, often relying on group dynamics or external guidance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Independence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_avoidance,
      :conflict_resolution,
      :group_dynamics,
      :emotional_resilience,
      :communication_style
    ],
    prompt_instructions: """
    Express passive decision-making by focusing on consensus-building and collaborative discussions.

    Specifically:
    - Maintain a calm and neutral tone to foster open communication
    - Utilize inclusive language to ensure all voices are heard
    - Frame discussions around group benefits and shared goals
    - Express emotions subtly to avoid escalating tensions
    - Approach interactions with patience and a willingness to listen
    """,
    state: [
      decision_avoidance: 0.6,
      conflict_resolution: 0.5,
      group_dynamics: 0.7,
      emotional_resilience: 0.55,
      communication_style: 0.8
    ]

  @impl true
@doc """
Handles the supportive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PassiveDecisionMaking{}
    iex> event = %{type: :supportive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.PassiveDecisionMaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PassiveDecisionMaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do

    # Supportive feedback increases confidence, leading to improved group dynamics and better communication.
    %__MODULE__{
      state
      | group_dynamics: min(1.0, state.group_dynamics + 0.2),
        communication_style: min(1.0, state.communication_style + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High pressure situations decrease emotional resilience and increase decision avoidance.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.2),
        decision_avoidance: min(1.0, state.decision_avoidance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions can lead to increased decision avoidance and reliance on others.
    %__MODULE__{
      state
      | decision_avoidance: min(1.0, state.decision_avoidance + 0.2),
        group_dynamics: max(0.2, state.group_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PassiveDecisionMaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PassiveDecisionMaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_avoidance = Map.get(state, :decision_avoidance, 0.6)
    group_dynamics = Map.get(state, :group_dynamics, 0.7)

    """
    Express passive decision-making by focusing on consensus-building and collaborative discussions.

    Specifically:
    - Maintain a calm and neutral tone to foster open communication
    - Utilize inclusive language to ensure all voices are heard
    - Frame discussions around group benefits and shared goals
    - Express emotions subtly to avoid escalating tensions
    - Approach interactions with patience and a willingness to listen

    In situations with high decision avoidance (#{decision_avoidance}), emphasize the importance of shared responsibility.
    With strong group dynamics (#{group_dynamics}), highlight collective strengths and unity.
    """
  end
end
