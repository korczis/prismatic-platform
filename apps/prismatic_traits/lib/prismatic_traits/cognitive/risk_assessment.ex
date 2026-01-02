defmodule PrismaticTraits.Cognitive.RiskAssessment do
  @moduledoc """
  Risk_assessment trait implementation representing an individual's propensity to evaluate and respond to potential threats and uncertainties.

  This trait reflects a tendency toward cautious decision-making and influences behaviors such as strategic planning and proactive problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `threat_perception` - Threat perception (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `uncertainty_management` - Uncertainty management (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          threat_perception: float(),
          decision_making: float(),
          strategic_planning: float(),
          uncertainty_management: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance confidence in risk evaluation, encouraging bolder decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions increase sensitivity to potential risks, leading to more conservative choices.
      negative: 0.8,
      # During conflict, this trait amplifies caution, often resulting in defensive strategies.
      conflict: 0.7
    },
    decision_environment: %{
      # A stable environment maintains a balanced risk assessment approach.
      stable: 1.0,
      # Volatile environments heighten risk aversion, prompting more careful evaluations.
      volatile: 0.7,
      # Supportive environments boost confidence, encouraging calculated risks.
      supportive: 1.3,
      # Competitive settings increase scrutiny of potential risks, driving strategic decisions.
      competitive: 0.9
    },
    information_availability: %{
      # Abundant information supports thorough risk analysis, enhancing decision accuracy.
      abundant: 1.1,
      # Limited information increases uncertainty, leading to a more cautious approach.
      limited: 0.9,
      # Ambiguity in information heightens risk sensitivity, resulting in conservative actions.
      ambiguous: 0.8,
      # Clear information facilitates decisive and confident risk management.
      clear: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :risk_assessment,
    base_strength: 70,
    description: """
    The risk_assessment trait encapsulates an individual’s ability to evaluate potential threats and uncertainties effectively. 
    It influences behaviors such as strategic planning, careful analysis of potential outcomes, and the ability to anticipate challenges in various scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Optimism,
      PrismaticTraits.Emotional.Fearlessness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :strategic_planning,
      :threat_perception,
      :uncertainty_management
    ],
    prompt_instructions: """
    Express the risk_assessment trait by emphasizing caution and strategic thinking.

    Specifically:
    - Use a balanced and analytical tone
    - Choose words that reflect careful consideration and foresight
    - Frame discussions with a focus on potential outcomes and consequences
    - Express a measured and thoughtful emotional tone
    - Interact by evaluating possible risks and preparing for contingencies
    """,
    state: [
      threat_perception: 0.6,
      decision_making: 0.7,
      strategic_planning: 0.75,
      uncertainty_management: 0.65,
      problem_solving: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RiskAssessment{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.RiskAssessment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RiskAssessment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence in risk assessment, encouraging more assertive decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback amplifies caution, making the individual more conservative in their approach to risk.
    %__MODULE__{
      state
      | strategic_planning: max(0.2, state.strategic_planning - 0.1),
        threat_perception: max(0.2, state.threat_perception + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :information_gain}) do
    # Gaining new information enhances the ability to assess risks accurately, improving decision-making and planning.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        uncertainty_management: min(1.0, state.uncertainty_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations require heightened assessment, often resulting in a more defensive and cautious strategy.
    %__MODULE__{
      state
      | threat_perception: min(1.0, state.threat_perception + 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RiskAssessment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RiskAssessment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    _threat_perception = Map.get(state, :threat_perception, 0.6)

    """
    Express risk_assessment by integrating caution with strategic foresight.

    Specifically:
    - Approach situations with a balanced analytical mindset
    - Use language that reflects a thorough evaluation of risks and opportunities
    - Position narratives around potential impacts and strategies to mitigate risks
    - Maintain a calm and composed emotional expression
    - Engage by anticipating challenges and preparing adaptive strategies
    """
  end
end
