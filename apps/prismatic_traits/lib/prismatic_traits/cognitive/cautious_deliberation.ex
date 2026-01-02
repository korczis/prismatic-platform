defmodule PrismaticTraits.Cognitive.CautiousDeliberation do
  @moduledoc """
  Cautious_deliberation trait implementation representing the careful and methodical approach to decision-making.

  This trait reflects a tendency toward thorough analysis, risk aversion, and measured responses, influencing behaviors such as hesitation before action and detailed planning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_avoidance` - Decision avoidance (0.0 to 1.0)
  - `information_gathering` - Information gathering (0.0 to 1.0)
  - `planning_depth` - Planning depth (0.0 to 1.0)
  - `hesitation_level` - Hesitation level (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_avoidance: float(),
          information_gathering: float(),
          planning_depth: float(),
          hesitation_level: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage openness and an increase in deliberation depth.
      positive: 1.2,
      # Baseline scenario with no specific impact on cautious deliberation.
      neutral: 1.0,
      # Negative interactions can lead to increased skepticism and reduced openness.
      negative: 0.8,
      # During conflict, cautious deliberation may manifest as withdrawal or over-analysis.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simpler decisions may result in lower deliberation as less caution is needed.
      simple: 0.9,
      # Standard level of deliberation for moderately complex decisions.
      moderate: 1.0,
      # Complexity increases the need for cautious deliberation to avoid mistakes.
      complex: 1.3,
      # High uncertainty significantly heightens cautious approaches and risk assessment.
      uncertain: 1.4
    },
    time_pressure: %{
      # Normal deliberation in the absence of time constraints.
      relaxed: 1.0,
      # Slightly reduced deliberation under moderate time pressure.
      moderate: 0.9,
      # High pressure discourages deep analysis, leading to decreased deliberation.
      high: 0.7,
      # Critical time pressure sharply decreases deliberation in favor of quicker actions.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cautious_deliberation,
    base_strength: 65,
    description: """
    Cautious Deliberation represents a cognitive approach characterized by careful analysis and risk-averse decision-making. 
    Individuals with this trait are likely to prefer detailed planning and thorough consideration of options before taking action. 
    This trait influences behaviors such as hesitance to act without adequate information and a preference for structured problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveAction,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :information_processing,
      :problem_solving,
      :planning_ability
    ],
    prompt_instructions: """
    Express cautious deliberation by emphasizing thorough analysis and careful consideration.

    Specifically:
    - Maintain a calm and neutral tone
    - Use precise and measured language
    - Consider multiple perspectives before forming conclusions
    - Show restraint in emotional expression
    - Approach interactions with thoughtfulness and patience
    """,
    state: [
      risk_assessment: 0.7,
      decision_avoidance: 0.6,
      information_gathering: 0.8,
      planning_depth: 0.75,
      hesitation_level: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CautiousDeliberation{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CautiousDeliberation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CautiousDeliberation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces cautious deliberation, encouraging more depth in planning and analysis.
    %__MODULE__{
      state
      | planning_depth: min(1.0, state.planning_depth + 0.1),
        information_gathering: min(1.0, state.information_gathering + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may cause a temporary dip in confidence, thus reducing information gathering efforts.
    %__MODULE__{
      state
      | information_gathering: max(0.2, state.information_gathering - 0.1),
        hesitation_level: min(1.0, state.hesitation_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure typically reduces the ability to deliberate cautiously, increasing decision avoidance.
    %__MODULE__{
      state
      | decision_avoidance: min(1.0, state.decision_avoidance + 0.2),
        planning_depth: max(0.2, state.planning_depth - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complexity in decisions enhances the need for cautious deliberation, improving risk assessment.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        planning_depth: min(1.0, state.planning_depth + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CautiousDeliberation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CautiousDeliberation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.7)
    information_gathering = Map.get(state, :information_gathering, 0.8)

    """
    Emphasize cautious deliberation by focusing on comprehensive analysis and detailed planning.

    Specifically:
    - Ensure thorough evaluation of potential risks and benefits
    - Prioritize gathering comprehensive information before decision-making
    - Avoid hasty conclusions; take time to reflect on complex issues
    - Maintain a composed and neutral tone in communication
    - Encourage thoughtful and patient interaction with others
    """
  end
end
