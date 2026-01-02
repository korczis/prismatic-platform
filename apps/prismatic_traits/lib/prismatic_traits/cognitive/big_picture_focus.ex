defmodule PrismaticTraits.Cognitive.BigPictureFocus do
  @moduledoc """
  Big_picture_focus trait implementation representing an individual's ability to see overarching patterns and frameworks.

  This trait reflects a tendency toward strategic thinking, holistic understanding, and influences decision-making and problem-solving approaches in environments that require vision and foresight.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `holistic_analysis` - Holistic analysis (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_conceptualization` - Abstract conceptualization (0.0 to 1.0)
  - `long_term_vision` - Long term vision (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_planning: float(),
          holistic_analysis: float(),
          pattern_recognition: float(),
          abstract_conceptualization: float(),
          long_term_vision: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to connect ideas and see broader implications.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cloud judgment, reducing clarity in seeing the bigger picture.
      negative: 0.8,
      # Conflict often narrows focus, making it difficult to maintain a strategic perspective.
      conflict: 0.7
    },
    workload_pressure: %{
      # A relaxed environment fosters creativity and broader thinking.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High pressure can hinder the ability to see beyond immediate concerns.
      high: 0.9,
      # Critical pressure forces focus on immediate tasks, reducing strategic thinking.
      critical: 0.75
    },
    information_availability: %{
      # Access to abundant information enriches the ability to form complex connections.
      abundant: 1.3,
      # Baseline
      sufficient: 1.0,
      # Limited information can constrain the ability to form a comprehensive view.
      limited: 0.85,
      # Scarcity of information drastically reduces the ability to see the big picture.
      scarce: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :big_picture_focus,
    base_strength: 70,
    description: """
    The Big Picture Focus trait enables individuals to synthesize vast amounts of information to discern overarching themes and future implications. 
    It influences strategic decision-making, long-term planning, and the ability to conceptualize abstract ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicVision,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.SequentialProcessing
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :holistic_analysis,
      :pattern_recognition,
      :abstract_conceptualization,
      :long_term_vision
    ],
    prompt_instructions: """
    Express the Big Picture Focus trait by emphasizing broad perspectives and interconnected ideas.

    Specifically:
    - Use a tone that is visionary and insightful
    - Choose language that reflects strategic depth and foresight
    - Frame discussions in terms of overarching goals and long-term outcomes
    - Express emotions in a balanced and composed manner
    - Approach interactions with an emphasis on collaboration and understanding
    """,
    state: [
      strategic_planning: 0.8,
      holistic_analysis: 0.75,
      pattern_recognition: 0.85,
      abstract_conceptualization: 0.8,
      long_term_vision: 0.9
    ]

  @impl true
@doc """
Handles the goal_definition event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.BigPictureFocus{}
    iex> event = %{type: :goal_definition}
    iex> updated_state = PrismaticTraits.Cognitive.BigPictureFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.BigPictureFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_definition}) do

    # Defining goals naturally enhances the capacity for strategic planning and long-term vision.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        long_term_vision: min(1.0, state.long_term_vision + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :data_overload}) do
    # Exposure to excessive data without structure can overwhelm and decrease holistic analysis.
    %__MODULE__{
      state
      | holistic_analysis: max(0.5, state.holistic_analysis - 0.2),
        pattern_recognition: max(0.5, state.pattern_recognition - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_brainstorm}) do
    # Collaborative brainstorming enhances pattern recognition and abstract conceptualization.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.2),
        abstract_conceptualization: min(1.0, state.abstract_conceptualization + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_constraint}) do
    # Tight time constraints may negatively impact the ability to maintain a broad perspective.
    %__MODULE__{
      state
      | strategic_planning: max(0.6, state.strategic_planning - 0.15),
        long_term_vision: max(0.7, state.long_term_vision - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.BigPictureFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.BigPictureFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_planning = Map.get(state, :strategic_planning, 0.7)
    holistic_analysis = Map.get(state, :holistic_analysis, 0.7)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    _abstract_conceptualization = Map.get(state, :abstract_conceptualization, 0.75)
    long_term_vision = Map.get(state, :long_term_vision, 0.8)

    """
    Demonstrate Big Picture Focus by integrating broader contexts and exploring interconnected ideas.

    Specifically:
    - Maintain a strategic tone, emphasizing foresight and long-term implications.
    - Use language that highlights connections and overarching themes.
    - Frame perspectives with clarity and anticipate future impacts.
    - Balance emotions to reflect composure and thoughtful consideration.
    - Foster collaboration by synthesizing diverse viewpoints and objectives.
    """
  end
end
