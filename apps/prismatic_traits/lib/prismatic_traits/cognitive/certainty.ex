defmodule PrismaticTraits.Cognitive.Certainty do
  @moduledoc """
  Certainty trait implementation representing the confidence and assurance in one’s beliefs and decisions.

  This trait reflects a tendency toward confident decision-making and influences behaviors such as assertiveness and clear communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  - `assertiveness` - Assertiveness (0.0 to 1.0)
  - `belief_consistency` - Belief consistency (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          communication_clarity: float(),
          assertiveness: float(),
          belief_consistency: float(),
          risk_assessment: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the confidence in decisions and beliefs.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly undermine confidence, leading to re-evaluation.
      negative: 0.8,
      # Conflict situations challenge certainty, potentially causing doubt or defensiveness.
      conflict: 0.7
    },
    decision_environment: %{
      # Familiar environments amplify certainty as they provide comfort and known variables.
      familiar: 1.3,
      # New or unknown environments can slightly reduce certainty due to unfamiliarity.
      novel: 0.9,
      # Complexity introduces variables that may challenge decision-making confidence.
      complex: 0.8,
      # Ambiguity further decreases certainty as clarity and assurance are hard to reach.
      ambiguous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :certainty,
    # Reflects a strong baseline intensity of certainty
    base_strength: 70,
    description: """
    The Certainty trait embodies a robust confidence in one’s beliefs and decision-making capabilities.
    It influences assertive communication, clear articulation of ideas, and steadfastness in opinions.
    Individuals with this trait are often seen as reliable and decisive, providing direction and clarity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Doubtfulness,
      PrismaticTraits.Cognitive.Indecision,
      PrismaticTraits.Cognitive.Insecurity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_clarity,
      :assertiveness,
      :belief_consistency,
      :risk_assessment
    ],
    prompt_instructions: """
    Express certainty through confident and clear communication.

    Specifically:
    - Utilize assertive and positive language
    - Avoid hedging and be direct in statements
    - Frame discussions with a focus on solutions and outcomes
    - Convey emotional steadiness and assurance
    - Approach interactions with a firm yet respectful tone
    """,
    state: [
      decision_making: 0.85,
      communication_clarity: 0.9,
      assertiveness: 0.8,
      belief_consistency: 0.88,
      risk_assessment: 0.75
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Certainty{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Certainty.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Certainty)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the confidence and certainty in decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback introduces doubt, slightly reducing certainty and assertiveness.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        assertiveness: max(0.2, state.assertiveness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge belief consistency and risk assessment.
    %__MODULE__{
      state
      | belief_consistency: max(0.3, state.belief_consistency - 0.15),
        risk_assessment: max(0.3, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions test the clarity of communication and decision-making.
    %__MODULE__{
      state
      | communication_clarity: max(0.4, state.communication_clarity - 0.1),
        decision_making: max(0.4, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Certainty.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Certainty.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    communication_clarity = Map.get(state, :communication_clarity, 0.7)
    _assertiveness = Map.get(state, :assertiveness, 0.6)

    """
    Emphasize certainty through clear and concise communication.

    Specifically:
    - Focus on decisive language with minimal ambiguity
    - Enhance clarity by structuring arguments logically
    - Maintain emotional composure to reinforce confidence
    - Approach discussions with an outcome-oriented mindset
    - Highlight consistency in beliefs and ideas
    """
  end
end
