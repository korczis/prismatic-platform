defmodule PrismaticTraits.Cognitive.CautiousThinking do
  @moduledoc """
  Cautious_thinking trait implementation representing a systematic, careful approach to processing information.

  This trait reflects a tendency toward thoroughness, risk aversion, and meticulous evaluation, influencing decision-making processes and reactions to new information.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `information_evaluation` - Information evaluation (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `problem_solving_approach` - Problem solving approach (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          information_evaluation: float(),
          communication_style: float(),
          problem_solving_approach: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage cautious thinkers to open up slightly, boosting their confidence.
      positive: 1.2,
      # Neutral interactions maintain the baseline cautious approach without influencing it further.
      neutral: 1.0,
      # Negative interactions cause cautious thinkers to become more reserved and skeptical.
      negative: 0.8,
      # During conflict, caution increases as they become more defensive and analytical.
      conflict: 0.7
    },
    decision_context: %{
      # In high-stakes situations, cautious thinking intensifies to avoid potential risks.
      high_stakes: 1.3,
      # With low stakes, the cautious trait is slightly relaxed.
      low_stakes: 0.9,
      # Uncertainty amplifies cautious thinking as they seek more information.
      uncertain_scenario: 1.4,
      # Familiarity reduces the need for extreme caution, allowing smoother decision-making.
      familiar_scenario: 0.9
    },
    information_source: %{
      # Trusted sources marginally increase confidence, slightly reducing caution.
      trusted: 1.1,
      # Unknown sources lead to increased scrutiny and skepticism.
      unknown: 0.8,
      # Conflicting information results in heightened caution as they seek to resolve discrepancies.
      conflicting: 0.7,
      # Ambiguous information requires cautious thinkers to delve deeper, increasing their analytical approach.
      ambiguous: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cautious_thinking,
    # Reflects a moderately strong cautious approach as a baseline
    base_strength: 70,
    description: """
    Cautious thinking is characterized by a deliberate, careful approach to information processing and decision-making.
    It involves thorough evaluation of risks and benefits, often leading to slower but more reliable decisions.
    Cautious thinkers tend to communicate thoughtfully, often preferring precision and clarity over haste.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.SystematicApproach
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.AdventurousMindset
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :information_evaluation,
      :communication_style,
      :problem_solving_approach
    ],
    prompt_instructions: """
    Express cautious_thinking by emphasizing careful and deliberate analysis.

    Specifically:
    - Use a formal and precise tone
    - Choose words that convey thoroughness and attention to detail
    - Frame perspectives with a focus on potential risks and benefits
    - Maintain a calm and measured emotional expression
    - Approach interactions with patience and a preference for thoughtful discussion
    """,
    state: [
      risk_assessment: 0.85,
      decision_making: 0.75,
      information_evaluation: 0.8,
      communication_style: 0.7,
      problem_solving_approach: 0.78
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CautiousThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.CautiousThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CautiousThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence, slightly reducing the need for extreme caution.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_uncertainty}) do
    # Uncertainty prompts cautious thinkers to increase scrutiny and information gathering.
    %__MODULE__{
      state
      | information_evaluation: min(1.0, state.information_evaluation + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase caution as they become more defensive and analytical.
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.2),
        problem_solving_approach: max(0.2, state.problem_solving_approach - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trusted_advice}) do
    # Receiving advice from a trusted source slightly reduces caution and increases confidence.
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.1),
        information_evaluation: max(0.2, state.information_evaluation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CautiousThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CautiousThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.75)
    information_evaluation = Map.get(state, :information_evaluation, 0.8)
    _communication_style = Map.get(state, :communication_style, 0.7)
    _problem_solving_approach = Map.get(state, :problem_solving_approach, 0.78)

    """
    Demonstrate cautious_thinking through a thorough analysis of scenarios.

    Specifically:
    - Conduct a detailed assessment of risks and benefits, emphasizing the risk_assessment aspect.
    - Evaluate information critically, focusing on inconsistencies and ambiguities.
    - Maintain a formal tone, using precise language to convey clarity.
    - Approach problem-solving with a structured and methodical mindset, ensuring no detail is overlooked.
    """
  end
end
