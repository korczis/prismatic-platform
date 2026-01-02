defmodule PrismaticTraits.Cognitive.AnalyticalPessimism do
  @moduledoc """
  Analytical_pessimism trait implementation representing a cognitive approach that leans towards a critical evaluation of situations with a focus on potential negative outcomes.

  This trait reflects a tendency toward cautious analysis, skepticism, and a focus on potential risks, influencing decision-making processes and problem-solving strategies.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_evaluation` - Critical evaluation (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_evaluation: float(),
          risk_assessment: float(),
          decision_making: float(),
          problem_solving: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, analytical pessimism tempers optimism with caution.
      positive: 1.1,
      # Baseline interactions maintain a steady state of analysis.
      neutral: 1.0,
      # Negative interactions reinforce the trait's focus on potential pitfalls.
      negative: 0.85,
      # During conflict, the trait heightens the awareness of potential adverse outcomes.
      conflict: 0.75
    },
    decision_making: %{
      # Hastiness can impede the thorough analysis typical of this trait.
      quick_decisions: 0.9,
      # Deliberate decisions enhance the analytical aspect.
      deliberate_decisions: 1.3,
      # High stakes situations amplify risk assessment tendencies.
      high_stakes: 1.4,
      # In low stakes, the trait maintains a balanced approach.
      low_stakes: 0.95
    },
    feedback_type: %{
      # Constructive feedback supports structured analysis.
      constructive: 1.2,
      # Critical feedback resonates with the trait's nature.
      critical: 1.1,
      # Vague feedback challenges the analytical clarity.
      vague: 0.8,
      # Encouraging feedback balances the pessimistic outlook.
      encouraging: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_pessimism,
    base_strength: 70,
    description: """
    Analytical pessimism is characterized by a methodical approach to anticipating challenges and focusing on potential negative outcomes. 
    It influences behaviors such as risk assessment, critical evaluation of information, and cautious communication patterns.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.RiskAversion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OptimisticThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_evaluation,
      :risk_assessment,
      :decision_making,
      :problem_solving,
      :communication_style
    ],
    prompt_instructions: """
    Express analytical pessimism through a cautious and thorough examination of scenarios.

    Specifically:
    - Maintain a skeptical tone, questioning assumptions and exploring potential risks.
    - Use precise language to convey detailed analysis and findings.
    - Frame discussions from a perspective of caution and foresight.
    - Express emotions in a restrained manner, focusing on rationality over enthusiasm.
    - Approach interactions with a methodical, measured style.
    """,
    state: [
      critical_evaluation: 0.8,
      risk_assessment: 0.85,
      decision_making: 0.7,
      problem_solving: 0.75,
      communication_style: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalPessimism{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalPessimism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalPessimism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback encourages a more balanced outlook, slightly increasing openness in communication style.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reinforces the trait's focus on risk and critical evaluation.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        critical_evaluation: min(1.0, state.critical_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_situation}) do
    # In high stakes situations, the tendency to assess risks intensifies.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :low_stakes_situation}) do
    # Low stakes situations allow for a slight relaxation in critical evaluation.
    %__MODULE__{
      state
      | critical_evaluation: max(0.6, state.critical_evaluation - 0.1),
        communication_style: max(0.6, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalPessimism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalPessimism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_evaluation = Map.get(state, :critical_evaluation, 0.8)
    risk_assessment = Map.get(state, :risk_assessment, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express analytical pessimism by focusing on critical evaluation and risk assessment.

    Specifically:
    - Maintain a tone that emphasizes cautious analysis and skepticism.
    - Choose words that reflect a deep understanding of potential challenges and pitfalls.
    - Frame discussions around thorough examination and foresight.
    - Keep emotional expressions measured and focus on logical reasoning.
    - Approach interactions with a well-considered, deliberate manner.
    """
  end
end
