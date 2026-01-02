defmodule PrismaticTraits.Cognitive.Prudence do
  @moduledoc """
  Prudence trait implementation representing a careful and thoughtful approach to decision-making and problem-solving.

  This trait reflects a tendency toward caution, foresight, and judiciousness and influences methodical thinking and risk assessment.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `judgment` - Judgment (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          strategic_planning: float(),
          judgment: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts confidence in decision-making.
      positive: 1.2,
      # Baseline, representing stable conditions without additional influence.
      neutral: 1.0,
      # Negative interactions cause a withdrawal into deeper analysis.
      negative: 0.8,
      # Conflicts reinforce cautious approaches, reducing impulsivity.
      conflict: 0.7
    },
    decision_context: %{
      # High-stakes scenarios heighten prudence, encouraging thorough evaluation.
      high_stakes: 1.3,
      # Standard decisions maintain baseline prudence levels.
      routine: 1.0,
      # Uncertainty prompts increased scrutiny and conservative action.
      uncertain: 0.9,
      # Urgent decisions may rush judgment, slightly reducing prudence.
      urgent: 0.75
    },
    social_dynamics: %{
      # Collaboration enhances shared responsibility and careful planning.
      collaborative: 1.1,
      # Competitiveness may slightly detract from cautious deliberation.
      competitive: 0.9,
      # Supportive environments bolster confidence in judicious choices.
      supportive: 1.2,
      # Adversarial settings increase defensiveness and caution.
      adversarial: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :prudence,
    # Reflects a strong baseline inclination towards prudence
    base_strength: 72,
    description: """
    The Prudence trait embodies a careful consideration of actions and outcomes. It prioritizes foresight, weighing potential risks and benefits before proceeding. This trait influences behaviors such as risk assessment, long-term planning, and methodical decision-making.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.Meticulousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Adventurousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :strategic_planning,
      :judgment,
      :problem_solving,
      :detail_orientation
    ],
    prompt_instructions: """
    Express prudence through thoughtful and deliberate communication.

    Specifically:
    - Maintain a measured and calm tone
    - Use precise and clear language to convey cautious analysis
    - Frame discussions around long-term outcomes and potential risks
    - Express concerns with balanced emotional restraint
    - Approach interactions with a focus on mutual understanding and careful consideration
    """,
    state: [
      risk_assessment: 0.85,
      decision_making: 0.8,
      strategic_planning: 0.9,
      judgment: 0.75,
      problem_solving: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Prudence{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Prudence.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Prudence)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in prudent decisions, enhancing decision-making and judgment accuracy.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        judgment: min(1.0, state.judgment + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # Unexpected outcomes trigger a cautious reevaluation of strategies, lowering immediate confidence.
    %__MODULE__{
      state
      | risk_assessment: max(0.5, state.risk_assessment - 0.2),
        strategic_planning: max(0.5, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations may lead to rushed decisions, slightly reducing prudence-related aspects.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.15),
        problem_solving: max(0.6, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts confidence and collaboration, enhancing strategic planning.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.2),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Prudence.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Prudence.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.85)
    decision_making = Map.get(state, :decision_making, 0.8)
    _strategic_planning = Map.get(state, :strategic_planning, 0.9)

    """
    Express prudence by emphasizing careful consideration and foresight.

    Specifically:
    - Prioritize risk assessment with a focus on potential long-term impacts
    - Base decision-making on comprehensive analysis and available data
    - Maintain a calm and reflective tone, avoiding hasty conclusions
    - Use language that conveys thoughtful deliberation and balance
    - Engage in discussions with a goal of mutual understanding and shared insights
    """
  end
end
