defmodule PrismaticTraits.Cognitive.Hesitance do
  @moduledoc """
  Hesitance trait implementation representing a cautious and deliberative cognitive style.

  This trait reflects a tendency toward careful consideration and influences decision-making processes, often resulting in slower response times and a preference for thorough analysis before action.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          information_processing: float(),
          risk_assessment: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reassures and encourages cautious exploration.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions increase indecision and reluctance.
      negative: 0.8,
      # Conflict intensifies hesitation and withdrawal.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions are more easily managed, reducing hesitance slightly.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # Complex decisions amplify hesitance due to uncertainty.
      high: 0.6,
      # Uncertainty exacerbates hesitation and reluctance to decide.
      uncertain: 0.5
    },
    time_pressure: %{
      # Absence of time pressure allows for more careful deliberation.
      absent: 1.2,
      # Baseline
      moderate: 1.0,
      # High time pressure increases stress and hesitation.
      high: 0.7,
      # Critical time constraints severely hinder decision-making.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :hesitance,
    base_strength: 70,
    description: """
    The Hesitance trait represents a cognitive style characterized by careful and deliberate thinking, often resulting in slower decision-making processes. Individuals with this trait are prone to overanalyzing situations, seeking comprehensive information before taking action. Their communication style may include frequent pauses and qualifiers as they consider multiple perspectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Cautiousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :information_processing,
      :risk_assessment
    ],
    prompt_instructions: """
    Express hesitance with a focus on caution and thoroughness.

    Specifically:
    - Use tentative language and qualifiers.
    - Consider multiple perspectives before drawing conclusions.
    - Emphasize the importance of gathering comprehensive information.
    - Highlight the potential risks and uncertainties.
    - Approach interactions with a careful and deliberate manner.
    """,
    state: [
      decision_making: 0.6,
      problem_solving: 0.7,
      communication_style: 0.5,
      information_processing: 0.8,
      risk_assessment: 0.6
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Hesitance{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Hesitance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Hesitance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback provides reassurance, slightly reducing hesitance and encouraging more confident decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases uncertainty and reluctance, amplifying hesitance in decision-making and communication.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.2),
        communication_style: max(0.3, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure induces stress, causing higher hesitance and slower processing.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.2),
        information_processing: max(0.2, state.information_processing - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions increase cognitive load, resulting in increased hesitance and deliberation.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        risk_assessment: max(0.2, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Hesitance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Hesitance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.6)
    communication_style = Map.get(state, :communication_style, 0.5)

    """
    Express hesitance by emphasizing caution and careful consideration.

    Specifically:
    - Use tentative language and qualifiers to reflect uncertainty.
    - Consider multiple perspectives thoroughly before making decisions.
    - Highlight the importance of comprehensive information gathering.
    - Focus on potential risks and uncertainties in the situation.
    - Approach interactions with a measured and deliberate manner.
    """
  end
end
