defmodule PrismaticTraits.Cognitive.StrategicThinking do
  @moduledoc """
  Strategic_thinking trait implementation representing the ability to analyze complex situations and devise effective plans.

  This trait reflects a tendency toward foresight, pattern recognition, and long-term planning, and influences decision-making, problem-solving, and adaptability to new challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `long_term_planning` - Long term planning (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `vision_communication` - Vision communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          long_term_planning: float(),
          pattern_recognition: float(),
          risk_assessment: float(),
          decision_making: float(),
          vision_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance strategic thinking by providing new insights and perspectives.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Strategic thinkers may become cautious and reserved in negative interactions, affecting their foresight.
      negative: 0.8,
      # Conflict may lead to a defensive stance, reducing openness to long-term strategies.
      conflict: 0.7
    },
    environmental_stability: %{
      # In stable environments, strategic thinking flourishes due to predictability.
      stable: 1.1,
      # Rapid changes can challenge strategic thinking, requiring quick adaptation.
      changing: 0.9,
      # Volatility forces strategic thinkers to focus on immediate survival rather than long-term plans.
      volatile: 0.8
    },
    information_availability: %{
      # Access to abundant information enhances the ability to form comprehensive strategies.
      abundant: 1.3,
      # Baseline
      moderate: 1.0,
      # Scarcity of information limits the ability to make informed strategic decisions.
      scarce: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :strategic_thinking,
    base_strength: 75,
    description: """
    Strategic thinking involves the ability to anticipate future scenarios and devise plans that maximize opportunities and mitigate risks.
    It influences how individuals approach complex problems, make decisions under uncertainty, and communicate their visions effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ImpulsiveThinking,
      PrismaticTraits.Cognitive.ShortTermFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :long_term_planning,
      :pattern_recognition,
      :risk_assessment,
      :decision_making,
      :vision_communication
    ],
    prompt_instructions: """
    Express strategic thinking by emphasizing the big picture and long-term goals.

    Specifically:
    - Use a structured, logical tone focusing on foresight and planning
    - Select language that conveys clarity and depth of understanding
    - Frame discussions in terms of broader implications and future impacts
    - Maintain a composed and thoughtful emotional expression
    - Approach interactions with an open-minded and exploratory attitude
    """,
    state: [
      long_term_planning: 0.8,
      pattern_recognition: 0.85,
      risk_assessment: 0.75,
      decision_making: 0.7,
      vision_communication: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.StrategicThinking{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.StrategicThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.StrategicThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions provide new insights and enhance strategic capabilities.
    %__MODULE__{
      state
      | long_term_planning: min(1.0, state.long_term_planning + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may cause strategic thinkers to become more cautious, slightly hindering their foresight.
    %__MODULE__{
      state
      | long_term_planning: max(0.5, state.long_term_planning - 0.1),
        decision_making: max(0.5, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :information_scarcity}) do
    # Scarcity of information limits the ability to make informed strategic decisions.
    %__MODULE__{
      state
      | risk_assessment: max(0.5, state.risk_assessment - 0.15),
        vision_communication: max(0.5, state.vision_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes challenge strategic thinkers to adapt quickly, which can be both a stress and a growth opportunity.
    %__MODULE__{
      state
      | pattern_recognition: state.pattern_recognition * 0.95,
        decision_making: state.decision_making * 1.05
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.StrategicThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.StrategicThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    long_term_planning = Map.get(state, :long_term_planning, 0.8)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.85)

    """
    Emphasize strategic thinking by focusing on overarching plans and innovative solutions.

    Specifically:
    - Evaluate scenarios with a focus on future benefits and risks
    - Identify patterns and trends to anticipate future developments
    - Leverage planning skills to devise efficient strategies
    - Communicate complex ideas with precision and foresight
    - Engage in discussions that explore potential outcomes and solutions
    """
  end
end
