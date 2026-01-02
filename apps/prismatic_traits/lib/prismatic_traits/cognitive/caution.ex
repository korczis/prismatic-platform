defmodule PrismaticTraits.Cognitive.Caution do
  @moduledoc """
  Caution trait implementation representing a careful and deliberate thought process.

  This trait reflects a tendency toward risk aversion, thorough assessment, and influences decision-making processes, especially in uncertain or ambiguous situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)The caution trait embodies a careful and deliberate approach to decision-making and problem-solving. Individuals with this trait are highly aware of potential risks and are inclined to evaluate situations thoroughly before taking action. This trait influences behaviors such as risk assessment, meticulous planning, and a preference for stability and predictability.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsiveness,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Emotional.Boldness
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
    Express the caution trait through a measured and thoughtful communication style.

    Specifically:
    - Use precise and considered language
    - Frame discussions in terms of potential risks and benefits
    - Maintain a calm and composed tone
    - Exhibit patience and attention to detail
    - Approach interactions with empathy and understanding
    """,
    state: [
      risk_assessment: 0.85,
      decision_making: 0.8,
      problem_solving: 0.75,
      emotional_regulation: 0.78,
      communication_style: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Caution{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Caution.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Caution)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback boosts confidence in cautious individuals, enhancing decision-making and communication style.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases the cautious nature, causing a decrease in emotional regulation and communication style.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.1),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High stakes decisions intensify the need for caution, increasing risk assessment while slightly reducing decision-making speed.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_constraint}) do
    # Time constraints force quicker decisions, reducing the usual thoroughness in problem-solving.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Caution.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Caution.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.85)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express caution by emphasizing careful consideration and detailed analysis.

    Specifically:
    - Highlight the importance of thorough risk assessment, especially when risk_assessment > 0.8
    - Ensure decision-making processes are deliberate and well-thought-out, reflecting decision_making levels
    - Maintain a steady and composed communication style
    - Focus on identifying potential pitfalls and planning for contingencies
    - Cultivate an atmosphere of patience and reflective thinking
    """
  end
end
