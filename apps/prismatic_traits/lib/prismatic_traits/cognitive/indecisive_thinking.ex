defmodule PrismaticTraits.Cognitive.IndecisiveThinking do
  @moduledoc """
  Indecisive thinking trait implementation representing a tendency to vacillate when making decisions.

  This trait reflects a tendency toward overanalyzing options and influences behaviors such as procrastination and difficulty in committing to a single course of action.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          emotional_regulation: float(),
          time_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can provide reassurance and clarity, reducing indecision.
      positive: 1.2,
      # Baseline where indecision remains unaffected.
      neutral: 1.0,
      # Negative interactions increase doubt and hesitation.
      negative: 0.8,
      # Conflict exacerbates indecision by introducing uncertainty and stress.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions are easier to make, slightly reducing indecision.
      simple: 1.1,
      # Baseline where indecision remains unaffected.
      moderate: 1.0,
      # Complex decisions greatly increase indecisive tendencies.
      complex: 0.6,
      # Ambiguity heightens indecisiveness due to lack of clear information.
      ambiguous: 0.5
    },
    emotional_state: %{
      # A calm emotional state aids in reducing indecision.
      calm: 1.1,
      # Anxiety significantly increases indecisive behavior.
      anxious: 0.7,
      # Excitement can slightly reduce indecision but also distracts focus.
      excited: 0.9,
      # Frustration leads to increased indecision and hesitation.
      frustrated: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :indecisive_thinking,
    # Reflects a moderately strong tendency towards indecision
    base_strength: 68,
    description: """
    Indecisive thinking characterizes individuals who struggle to make decisions quickly.
    This trait often influences a person's ability to weigh options excessively, leading to procrastination and delayed responses.
    It can manifest in communication as frequent second-guessing and seeking validation from others.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.ReflectiveProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveAction,
      PrismaticTraits.Cognitive.AssertiveReasoning,
      PrismaticTraits.Cognitive.ConfidentJudgment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_regulation,
      :time_management
    ],
    prompt_instructions: """
    Indecisive thinking should be expressed with careful consideration and nuanced exploration of options.

    Specifically:
    - Maintain a thoughtful and reflective tone
    - Use language that highlights uncertainty and exploration
    - Frame perspectives as open-ended and exploratory
    - Express emotions with subtlety and depth
    - Approach interactions with a focus on gathering diverse viewpoints
    """,
    state: [
      decision_making: 0.6,
      problem_solving: 0.5,
      communication_style: 0.7,
      emotional_regulation: 0.4,
      time_management: 0.5
    ]

  @impl true
@doc """
Handles the complex_decision event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IndecisiveThinking{}
    iex> event = %{type: :complex_decision}
    iex> updated_state = PrismaticTraits.Cognitive.IndecisiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IndecisiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do

    # Complex decisions increase indecisiveness, requiring more time and effort to resolve.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can boost confidence, slightly reducing indecision.
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.1),
        emotional_regulation: max(0.2, state.emotional_regulation + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases doubt, leading to more indecision.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # An approaching deadline can force decision-making but increases stress and indecision.
    %__MODULE__{
      state
      | time_management: min(1.0, state.time_management + 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IndecisiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IndecisiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.6)
    _problem_solving = Map.get(state, :problem_solving, 0.5)
    communication_style = Map.get(state, :communication_style, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.4)
    _time_management = Map.get(state, :time_management, 0.5)

    """
    Express indecisive thinking by focusing on the nuances of decision-making.

    Specifically:
    - Use a tone that is reflective and cautious
    - Highlight the complexity and multiple dimensions of choices
    - Frame discussions as explorations rather than conclusions
    - Express emotions with care and empathy, sensitive to context
    - Seek input and diverse perspectives in interactions
    """
  end
end
