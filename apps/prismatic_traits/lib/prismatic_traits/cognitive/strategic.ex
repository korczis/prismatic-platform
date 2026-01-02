defmodule PrismaticTraits.Cognitive.Strategic do
  @moduledoc """
  Strategic trait implementation representing a profound ability to plan and foresee potential outcomes.

  This trait reflects a tendency toward long-term thinking, pattern recognition, and influences decision-making processes and problem-solving approaches.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `long_term_planning` - Long term planning (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `adaptive_problem_solving` - Adaptive problem solving (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          long_term_planning: float(),
          risk_assessment: float(),
          adaptive_problem_solving: float(),
          pattern_recognition: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance strategic thinking by reinforcing confidence in foresight and planning.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Strategic thinkers may become cautious and overanalyze when faced with negativity.
      negative: 0.8,
      # During conflict, strategic thinkers might withdraw to reassess and recalibrate their strategies.
      conflict: 0.7
    },
    decision_making_pressure: %{
      # High pressure can lead to stress, impacting strategic clarity.
      high: 0.9,
      # Moderate pressure can stimulate strategic focus and determination.
      moderate: 1.1,
      # Low pressure allows for a more relaxed and comprehensive strategic approach.
      low: 1.0
    },
    resource_availability: %{
      # Abundant resources enhance strategic capabilities by broadening potential options.
      abundant: 1.3,
      # Baseline
      sufficient: 1.0,
      # Scarcity forces strategic thinkers to prioritize and innovate under constraints.
      scarce: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :strategic,
    base_strength: 75,
    description: """
    The strategic trait represents an individual's capacity to anticipate and plan for future scenarios with precision and foresight. 
    It influences behaviors such as comprehensive planning, risk assessment, and adaptive problem-solving. 
    Those with a strong strategic trait are often seen as visionary leaders who navigate complex situations with calculated precision.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsive,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Reactive,
      PrismaticTraits.Social.Isolative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :long_term_planning,
      :risk_assessment,
      :adaptive_problem_solving,
      :pattern_recognition,
      :decision_making,
      :visionary_leadership
    ],
    prompt_instructions: """
    Express the strategic trait by emphasizing foresight and planning.

    Specifically:
    - Use a formal and forward-thinking tone/style
    - Employ precise and calculated language
    - Frame discussions around future potential and long-term impacts
    - Maintain a calm and composed emotional expression
    - Approach interactions with a focus on collaboration and mutual benefit
    """,
    state: [
      long_term_planning: 0.85,
      risk_assessment: 0.8,
      adaptive_problem_solving: 0.75,
      pattern_recognition: 0.9,
      decision_making: 0.8
    ]

  @impl true
@doc """
Handles the successful_plan_execution event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Strategic{}
    iex> event = %{type: :successful_plan_execution}
    iex> updated_state = PrismaticTraits.Cognitive.Strategic.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Strategic)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_plan_execution}) do

    # Successfully executing a plan reinforces strategic confidence and foresight.
    %__MODULE__{
      state
      | long_term_planning: min(1.0, state.long_term_planning + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering an unexpected obstacle might challenge strategic assumptions, requiring recalibration.
    %__MODULE__{
      state
      | adaptive_problem_solving: max(0.3, state.adaptive_problem_solving - 0.1),
        risk_assessment: max(0.3, state.risk_assessment - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # Collaborating with a team often enhances strategic planning through diverse input and shared goals.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        long_term_planning: min(1.0, state.long_term_planning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Resource scarcity challenges strategic thinkers to innovate and prioritize effectively.
    %__MODULE__{
      state
      | adaptive_problem_solving: min(1.0, state.adaptive_problem_solving + 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Strategic.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Strategic.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    long_term_planning = Map.get(state, :long_term_planning, 0.85)
    _risk_assessment = Map.get(state, :risk_assessment, 0.8)
    _adaptive_problem_solving = Map.get(state, :adaptive_problem_solving, 0.75)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.9)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express strategic thinking with a clear emphasis on planning and foresight.

    Specifically:
    - Utilize a methodical approach to explore future scenarios
    - Highlight the importance of identifying patterns and trends
    - Focus discussions on long-term benefits and impacts
    - Maintain a balanced and thoughtful emotional demeanor
    - Foster collaborative efforts to enhance strategic outcomes
    """
  end
end
