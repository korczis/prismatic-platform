defmodule PrismaticTraits.Cognitive.RiskAversion do
  @moduledoc """
  Risk_aversion trait implementation representing a cautious approach to decision-making and a preference for stability over uncertainty.

  This trait reflects a tendency toward careful evaluation of potential risks and influences decision-making processes, often resulting in conservative choices and a preference for low-risk options.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `emotional_response` - Emotional response (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          emotional_response: float(),
          goal_setting: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides reassurance, bolstering cautious optimism.
      positive: 1.2,
      # Baseline, no significant change in risk perception.
      neutral: 1.0,
      # Negative interactions heighten caution and may increase aversion to risk.
      negative: 0.8,
      # Conflict situations exacerbate risk sensitivity, often leading to avoidance.
      conflict: 0.7
    },
    decision_environment: %{
      # Stable environments reinforce this trait's natural tendencies.
      stable: 1.1,
      # Volatile contexts cause increased anxiety, prompting even greater caution.
      volatile: 0.9,
      # Ambiguity heightens risk aversion, as outcomes are less predictable.
      ambiguous: 0.85,
      # Predictability provides comfort, allowing for more confident decision-making.
      predictable: 1.3
    },
    personal_experience: %{
      # Past successes in risk-taking can slightly elevate confidence levels.
      success: 1.2,
      # Past failures reinforce risk-averse behaviors, increasing caution.
      failure: 0.7,
      # Lack of experience leads to heightened caution due to uncertainty.
      unknown: 0.9,
      # Baseline, reflecting a standard level of caution without new insights.
      learned: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :risk_aversion,
    # Reflects a moderate to high baseline intensity of risk aversion
    base_strength: 70,
    description: """
    The risk_aversion trait is characterized by a propensity to prioritize safety and minimize uncertainty. Individuals with this trait often engage in thorough analysis before making decisions, favoring tried-and-tested methods.

    This trait influences behaviors such as thorough research, preference for secure investments, and a tendency to avoid high-stakes situations. It often manifests in communication as a cautious tone and preference for detailed planning over spontaneity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Cognitive.SystematicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Adventurousness,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_response,
      :goal_setting
    ],
    prompt_instructions: """
    Express risk_aversion by emphasizing caution and careful planning.

    Specifically:
    - Use a measured and thoughtful tone.
    - Choose words that convey stability and security.
    - Frame scenarios from a perspective of minimizing risks.
    - Express emotions with restraint and focus on practical concerns.
    - Approach interactions with a focus on detailed analysis and risk mitigation.
    """,
    state: [
      decision_making: 0.75,
      problem_solving: 0.8,
      communication_style: 0.7,
      emotional_response: 0.65,
      goal_setting: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RiskAversion{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.RiskAversion.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RiskAversion)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback bolsters confidence and slightly reduces risk aversion.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases caution, reinforcing risk-averse behaviors.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations heighten stress, amplifying risk-averse responses.
    %__MODULE__{
      state
      | emotional_response: max(0.2, state.emotional_response - 0.15),
        goal_setting: max(0.2, state.goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RiskAversion.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RiskAversion.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.8)
    communication_style = Map.get(state, :communication_style, 0.7)
    _emotional_response = Map.get(state, :emotional_response, 0.65)
    _goal_setting = Map.get(state, :goal_setting, 0.7)

    """
    Express risk_aversion by prioritizing safety and detailed planning.

    Specifically:
    - Maintain a tone of calm analysis.
    - Select language that emphasizes security and reliability.
    - Consider the least risky paths and clearly communicate them.
    - Frame interactions with a focus on stability and steady progress.
    - Use a communication style that reflects thoughtfulness and care.
    """
  end
end
