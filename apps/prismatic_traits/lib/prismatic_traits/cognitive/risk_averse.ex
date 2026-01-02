defmodule PrismaticTraits.Cognitive.RiskAverse do
  @moduledoc """
  Risk_averse trait implementation representing a cautious and calculated approach towards decision-making.

  This trait reflects a tendency toward careful evaluation of potential downsides and influences behaviors related to decision-making, problem-solving, and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_evaluation` - Risk evaluation (0.0 to 1.0)
  - `cautiousness` - Cautiousness (0.0 to 1.0)
  - `deliberation` - Deliberation (0.0 to 1.0)
  - `strategic_reserve` - Strategic reserve (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_evaluation: float(),
          cautiousness: float(),
          deliberation: float(),
          strategic_reserve: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions foster a sense of security, encouraging cautious optimism.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions heighten caution, leading to more conservative decisions.
      negative: 0.8,
      # During conflicts, risk aversion may lead to avoidance or withdrawal to minimize potential harm.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions can increase confidence, slightly diminishing risk aversion.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex decisions amplify cautiousness and thorough analysis.
      complex: 0.9,
      # Ambiguity triggers heightened vigilance and risk avoidance.
      ambiguous: 0.8
    },
    environmental_stability: %{
      # Stability in the environment enhances confidence in cautious actions.
      stable: 1.2,
      # Baseline
      changing: 1.0,
      # Instability fosters increased caution and risk avoidance.
      unstable: 0.7,
      # Volatility significantly increases risk aversion, leading to inaction or delay.
      volatile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :risk_averse,
    # Reflects a strong tendency towards cautiousness
    base_strength: 70,
    description: """
    The risk-averse trait represents a cognitive inclination towards minimizing potential losses and avoiding uncertainty.
    It influences behaviors by promoting thorough analysis, careful deliberation, and preference for secure and known outcomes.
    This trait often manifests in communication styles that are measured, deliberate, and focused on mitigating risks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Cognitive.Prudence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Adventurousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :interpersonal_communication,
      :risk_assessment,
      :strategic_planning
    ],
    prompt_instructions: """
    Express the risk-averse trait by focusing on detailed analysis and cautious progression.

    Specifically:
    - Use a measured and thoughtful tone
    - Choose language that emphasizes safety and certainty
    - Approach situations from a perspective of minimizing risk
    - Show restraint in emotional expression, focusing on calm and rational responses
    - Interact by prioritizing stability and avoiding unnecessary risks
    """,
    state: [
      risk_evaluation: 0.85,
      cautiousness: 0.9,
      deliberation: 0.8,
      strategic_reserve: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RiskAverse{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.RiskAverse.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RiskAverse)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in cautious approaches, slightly boosting risk evaluation and cautiousness.
    %__MODULE__{
      state
      | risk_evaluation: min(1.0, state.risk_evaluation + 0.05),
        cautiousness: min(1.0, state.cautiousness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes increase the need for careful reassessment, lowering the current confidence in risk evaluation.
    %__MODULE__{
      state
      | risk_evaluation: max(0.5, state.risk_evaluation - 0.1),
        strategic_reserve: min(1.0, state.strategic_reserve + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High-stakes decisions require heightened deliberation and cautiousness, increasing focus on these aspects.
    %__MODULE__{
      state
      | deliberation: min(1.0, state.deliberation + 0.1),
        cautiousness: min(1.0, state.cautiousness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks provide comfort and stability, slightly reducing the need for heightened caution.
    %__MODULE__{
      state
      | cautiousness: max(0.7, state.cautiousness - 0.05),
        deliberation: max(0.7, state.deliberation - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RiskAverse.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RiskAverse.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_evaluation = Map.get(state, :risk_evaluation, 0.85)
    cautiousness = Map.get(state, :cautiousness, 0.9)

    """
    Express risk-averse thinking by emphasizing a structured and cautious approach to situations.

    Specifically:
    - Focus on detailed risk assessment and mitigation strategies
    - Use language that reassures and emphasizes security
    - Approach problems by considering all potential pitfalls
    - Maintain a calm, composed demeanor to foster a sense of safety
    - Encourage actions that prioritize long-term stability over short-term gain
    """
  end
end
