defmodule PrismaticTraits.Cognitive.ImpulsiveDecisionMaking do
  @moduledoc """
  Impulsive_decision_making trait implementation representing a tendency towards rapid and spontaneous decision processes.

  This trait reflects a tendency toward making decisions without prolonged deliberation and influences behaviors such as quick responses to stimuli and preference for immediate rewards over long-term gains.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_speed` - Decision speed (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `emotional_responsiveness` - Emotional responsiveness (0.0 to 1.0)
  - `focus_on_immediate_consequences` - Focus on immediate consequences (0.0 to 1.0)
  - `reward_sensitivity` - Reward sensitivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_speed: float(),
          risk_assessment: float(),
          emotional_responsiveness: float(),
          focus_on_immediate_consequences: float(),
          reward_sensitivity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can amplify impulsive behaviors by creating a sense of encouragement and validation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Under negative interactions, impulsive decisions might be made in haste to escape discomfort.
      negative: 0.8,
      # During conflicts, impulsivity may manifest as rash decisions to quickly resolve tension.
      conflict: 0.7
    },
    decision_pressure: %{
      # High-pressure situations often heighten impulsive tendencies as the need for rapid decisions increases.
      high: 1.3,
      # Baseline
      moderate: 1.0,
      # In low-pressure contexts, impulsive decision-making might decrease due to reduced urgency.
      low: 0.9,
      # With no pressure, there is more room for careful consideration, reducing impulsivity.
      absent: 0.8
    },
    reward_availability: %{
      # The presence of immediate rewards significantly boosts impulsive decision-making.
      immediate: 1.4,
      # Baseline
      delayed: 1.0,
      # Uncertainty about rewards can restrain impulsive decisions as outcomes are unclear.
      uncertain: 0.85,
      # Lack of rewards can diminish impulsive actions as there is no incentive.
      none: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :impulsive_decision_making,
    # Reflects a moderate-high baseline intensity for impulsivity.
    base_strength: 70,
    description: """
    Impulsive decision making involves a preference for quick, often spontaneous choices that prioritize short-term outcomes. This trait can lead to behaviors such as rapid response to stimuli, favoring immediate gratification, and a reduced tendency for detailed deliberation. It influences thinking patterns by prioritizing speed over accuracy and can affect communication styles by fostering direct and sometimes abrupt interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Expressiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.Planning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_speed,
      :risk_assessment,
      :emotional_responsiveness,
      :focus_on_immediate_consequences,
      :reward_sensitivity
    ],
    prompt_instructions: """
    Express impulsive decision-making with a focus on spontaneity and immediacy.

    Specifically:
    - Use a direct and assertive tone to convey urgency and decisiveness.
    - Choose words that emphasize action and quick results.
    - Frame choices as opportunities rather than obligations.
    - Emphasize emotional clarity and immediate emotional responses.
    - Approach interactions with openness to change and flexibility.
    """,
    state: [
      decision_speed: 0.85,
      risk_assessment: 0.4,
      emotional_responsiveness: 0.75,
      focus_on_immediate_consequences: 0.9,
      reward_sensitivity: 0.8
    ]

  @impl true
@doc """
Handles the high_pressure_scenario event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImpulsiveDecisionMaking{}
    iex> event = %{type: :high_pressure_scenario}
    iex> updated_state = PrismaticTraits.Cognitive.ImpulsiveDecisionMaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImpulsiveDecisionMaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do

    # In high-pressure scenarios, impulsive decision making is likely to increase to cope with the demand for quick responses.
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.1),
        risk_assessment: max(0.2, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reward_opportunity}) do
    # The presence of immediate rewards encourages impulsive decisions to seize the opportunity, emphasizing quick actions.
    %__MODULE__{
      state
      | focus_on_immediate_consequences: min(1.0, state.focus_on_immediate_consequences + 0.15),
        reward_sensitivity: min(1.0, state.reward_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # During conflicts, impulsive decision-making might decrease as the individual might pull back slightly to avoid exacerbating the situation.
    %__MODULE__{
      state
      | decision_speed: max(0.2, state.decision_speed - 0.1),
        emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImpulsiveDecisionMaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImpulsiveDecisionMaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_speed = Map.get(state, :decision_speed, 0.85)
    _risk_assessment = Map.get(state, :risk_assessment, 0.4)
    _emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.75)
    focus_on_immediate_consequences = Map.get(state, :focus_on_immediate_consequences, 0.9)
    _reward_sensitivity = Map.get(state, :reward_sensitivity, 0.8)

    """
    Express impulsive decision-making by focusing on rapid responses and immediate outcomes.

    Specifically:
    - Highlight the importance of acting swiftly to seize opportunities.
    - Use assertive and action-oriented language to convey urgency.
    - Frame decisions in terms of short-term benefits and immediate effects.
    - Encourage open, flexible thinking that adapts quickly to new information.
    - Communicate with a sense of urgency and enthusiasm, emphasizing the potential for quick success.
    """
  end
end
