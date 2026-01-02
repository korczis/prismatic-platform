defmodule PrismaticTraits.Cognitive.CautiousDecisionMaking do
  @moduledoc """
  Cautious_decision_making trait implementation representing a careful and deliberate approach to making decisions.

  This trait reflects a tendency toward thorough analysis and risk aversion, influencing behaviors such as hesitancy in decision-making and preference for safe, well-understood options.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          emotional_regulation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides reassurance and validation, enhancing confidence in decision-making.
      positive: 1.2,
      # Baseline, where decision-making processes are unaffected by external influences.
      neutral: 1.0,
      # Negative interactions increase caution, leading to more conservative decisions.
      negative: 0.8,
      # Conflict triggers a defensive posture, increasing the reluctance to make quick decisions.
      conflict: 0.7
    },
    decision_environment: %{
      # A familiar environment boosts confidence and reduces perceived risks.
      familiar: 1.3,
      # Unfamiliar settings heighten caution due to the unpredictability and unknown factors.
      unfamiliar: 0.7,
      # High-stakes situations increase the perceived need for caution to avoid negative outcomes.
      high_stakes: 0.6,
      # Low-stakes scenarios allow for slightly more risk-taking, as consequences are minimal.
      low_stakes: 1.1
    },
    time_pressure: %{
      # Having ample time allows for thorough analysis and reduces stress, improving decision quality.
      ample_time: 1.3,
      # Baseline, where decision-making processes operate normally without time constraints.
      moderate_time: 1.0,
      # Limited time increases stress and can lead to decision paralysis due to heightened caution.
      limited_time: 0.7,
      # Urgent scenarios severely hinder decision-making as the need for rapid choices conflicts with cautious nature.
      urgent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cautious_decision_making,
    # Reflects a strong inclination towards cautious decision-making
    base_strength: 70,
    description: """
    This trait represents a deliberate, methodical approach to decision-making, characterized by careful evaluation and risk aversion.
    Individuals with this trait tend to analyze situations thoroughly, prefer well-established methods, and avoid hasty decisions.
    Communication is often measured, with a tendency to weigh words carefully to avoid misunderstandings or conflicts.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.Prudence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_regulation
    ],
    prompt_instructions: """
    When expressing cautious_decision_making, emphasize a deliberate and thoughtful approach.

    Specifically:
    - Maintain a calm and measured tone
    - Use precise and carefully chosen language
    - Frame discussions with a focus on potential risks and benefits
    - Express emotions in a controlled and subtle manner
    - Approach interactions with a focus on understanding and mitigating uncertainties
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.7,
      problem_solving: 0.75,
      communication_style: 0.7,
      emotional_regulation: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CautiousDecisionMaking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CautiousDecisionMaking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CautiousDecisionMaking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence, slightly reducing the need for excessive caution
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases caution, leading to more conservative decision-making
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_constraint}) do
    # Time constraints heighten stress, potentially leading to decision paralysis
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase defensive behavior, enhancing cautiousness
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CautiousDecisionMaking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CautiousDecisionMaking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.75)
    _communication_style = Map.get(state, :communication_style, 0.7)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.85)

    """
    Express cautious_decision_making with an emphasis on careful evaluation and measured action.

    Specifically:
    - Use language that reflects thorough consideration of potential outcomes
    - Highlight the importance of understanding risks and benefits before proceeding
    - Maintain an objective and composed demeanor, regardless of external pressures
    - Encourage discussions that explore multiple viewpoints and solutions
    - Foster an environment where careful planning is valued over impulsive actions
    """
  end
end
