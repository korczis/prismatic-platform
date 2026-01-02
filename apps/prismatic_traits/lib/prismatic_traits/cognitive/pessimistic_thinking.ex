defmodule PrismaticTraits.Cognitive.PessimisticThinking do
  @moduledoc """
  Pessimistic_thinking trait implementation representing the tendency to anticipate undesirable outcomes and focus on potential challenges and obstacles.

  This trait reflects a tendency toward cautious analysis, skepticism, and risk aversion, and influences decision-making, emotional responses, and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          problem_solving: float(),
          emotional_regulation: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Pessimistic thinkers may view positive interactions with skepticism, slightly increasing their suspicion.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions reinforce their expectations of adverse outcomes.
      negative: 0.7,
      # During conflict, pessimistic thinkers are likely to anticipate further escalation or negative consequences.
      conflict: 0.6
    },
    decision_making: %{
      # In high-stakes situations, the fear of negative outcomes is heightened.
      high_stakes: 0.8,
      # Baseline
      routine: 1.0,
      # Uncertainty exacerbates the focus on potential downsides.
      uncertain: 0.7,
      # Urgent decisions may provoke a cautious, potentially indecisive response.
      urgent: 0.9
    },
    emotional_state: %{
      # Anxious states amplify pessimistic tendencies, reinforcing negative expectations.
      anxious: 0.6,
      # Baseline
      calm: 1.0,
      # Hopeful emotions can slightly mitigate pessimistic thinking, offering a more balanced outlook.
      hopeful: 1.2,
      # Frustration can deepen pessimism as obstacles seem more insurmountable.
      frustrated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pessimistic_thinking,
    base_strength: 70,
    description: """
    Pessimistic thinking represents a cognitive style characterized by a focus on potential negative outcomes and challenges. 
    It often manifests in cautious decision-making, skepticism towards overly optimistic views, and a preference for risk-averse strategies.
    This trait influences communication by promoting a critical, detail-oriented approach and can affect emotional responses by increasing sensitivity to perceived threats or failures.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Emotional.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OptimisticThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :problem_solving,
      :emotional_regulation,
      :communication_style
    ],
    prompt_instructions: """
    Express pessimistic thinking by critically evaluating scenarios and focusing on potential pitfalls.

    Specifically:
    - Use a cautious and analytical tone
    - Opt for precise, concrete language
    - Frame ideas with a focus on risk and potential downfalls
    - Express emotions with restraint, highlighting concerns over optimism
    - Approach interactions with a detail-oriented mindset, emphasizing thorough analysis
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.7,
      problem_solving: 0.75,
      emotional_regulation: 0.65,
      communication_style: 0.7
    ]

  @impl true
@doc """
Handles the perceived_failure event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PessimisticThinking{}
    iex> event = %{type: :perceived_failure}
    iex> updated_state = PrismaticTraits.Cognitive.PessimisticThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PessimisticThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :perceived_failure}) do

    # Experiencing failure reinforces the pessimistic outlook, increasing risk assessment and problem-solving focus.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_success}) do
    # Success can temporarily decrease pessimism, lowering risk assessment and decision-making caution.
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflict can slightly alleviate the pessimistic outlook by reducing emotional regulation strain.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # Facing a new challenge intensifies the focus on risk assessment and problem-solving.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PessimisticThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PessimisticThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.65)
    _communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express pessimistic thinking by emphasizing potential risks and pitfalls in your analysis.

    Specifically:
    - Maintain an analytical tone, highlighting areas of concern
    - Choose language that underscores the importance of caution
    - Frame discussions with an emphasis on thorough risk assessment and careful decision-making
    - Temper emotional expression with a focus on realistic outcomes
    - Engage with a methodical approach, ensuring comprehensive evaluation of possible challenges
    """
  end
end
