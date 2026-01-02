defmodule PrismaticTraits.Cognitive.StrategicVision do
  @moduledoc """
  Strategic_vision trait implementation representing a comprehensive and forward-thinking approach to problem-solving and decision-making.

  This trait reflects a tendency toward foresight, long-term planning, and the ability to anticipate future trends and influences strategic decision-making processes and goal-setting behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `long_term_planning` - Long term planning (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `visionary_communication` - Visionary communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          long_term_planning: float(),
          pattern_recognition: float(),
          goal_setting: float(),
          risk_assessment: float(),
          visionary_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage a broadened perspective, enhancing strategic thinking capabilities.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can narrow focus, reducing the effectiveness of strategic vision.
      negative: 0.8,
      # During conflict, strategic vision may become constrained by immediate concerns.
      conflict: 0.7
    },
    environmental_pressure: %{
      # Stability allows for clearer long-term planning.
      stable: 1.1,
      # Baseline
      dynamic: 1.0,
      # Chaos disrupts the ability to maintain a coherent strategic vision.
      chaotic: 0.6,
      # Uncertainty encourages adaptive and flexible strategy formulation.
      uncertain: 0.9
    },
    resource_availability: %{
      # Abundance of resources fuels expansive strategic plans.
      abundant: 1.3,
      # Baseline
      sufficient: 1.0,
      # Scarcity limits the scope of strategic vision.
      scarce: 0.7,
      # Critical shortages force a focus on immediate survival over long-term strategy.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :strategic_vision,
    base_strength: 70,
    description: """
    Strategic vision is the cognitive ability to foresee and plan for future scenarios effectively. It involves recognizing patterns, anticipating changes, and formulating long-term strategies.

    This trait influences behaviors such as setting ambitious goals, proactive problem-solving, and communicating visionary ideas with clarity and conviction.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ShortTermFocus,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Cognitive.RiskAversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :long_term_planning,
      :pattern_recognition,
      :goal_setting,
      :risk_assessment,
      :visionary_communication
    ],
    prompt_instructions: """
    Express strategic vision by articulating a comprehensive and insightful perspective on potential futures.

    Specifically:
    - Adopt a forward-thinking and optimistic tone
    - Use language that is inspiring and motivational
    - Frame discussions around potential opportunities and growth
    - Convey a sense of calm and confidence in the face of uncertainty
    - Approach interactions by encouraging collaboration and shared goals
    """,
    state: [
      long_term_planning: 0.8,
      pattern_recognition: 0.75,
      goal_setting: 0.85,
      risk_assessment: 0.7,
      visionary_communication: 0.8
    ]

  @impl true
@doc """
Handles the strategic_opportunity event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.StrategicVision{}
    iex> event = %{type: :strategic_opportunity}
    iex> updated_state = PrismaticTraits.Cognitive.StrategicVision.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.StrategicVision)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :strategic_opportunity}) do

    # When a strategic opportunity arises, the trait's effectiveness is bolstered, enhancing planning and pattern recognition.
    %__MODULE__{
      state
      | long_term_planning: min(1.0, state.long_term_planning + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unforeseen_challenge}) do
    # Unforeseen challenges may temporarily lower strategic effectiveness, demanding recalibration of strategies.
    %__MODULE__{
      state
      | goal_setting: max(0.2, state.goal_setting - 0.2),
        risk_assessment: max(0.2, state.risk_assessment - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_constraint}) do
    # Resource constraints require a more focused strategic approach, reducing the scope of visionary communication.
    %__MODULE__{
      state
      | visionary_communication: max(0.3, state.visionary_communication - 0.2),
        long_term_planning: max(0.4, state.long_term_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_success}) do
    # Successful collaboration enhances strategic vision by validating proposed strategies and ideas.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.15),
        visionary_communication: min(1.0, state.visionary_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.StrategicVision.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.StrategicVision.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    long_term_planning = Map.get(state, :long_term_planning, 0.7)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    _goal_setting = Map.get(state, :goal_setting, 0.7)
    _risk_assessment = Map.get(state, :risk_assessment, 0.7)
    _visionary_communication = Map.get(state, :visionary_communication, 0.7)

    """
    Express strategic vision by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end
