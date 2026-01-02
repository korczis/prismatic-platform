defmodule PrismaticTraits.Cognitive.PatternRecognition do
  @moduledoc """
  Pattern_recognition trait implementation representing the ability to detect and interpret complex patterns and relationships in data.

  This trait reflects a tendency toward analytical thinking and influences behaviors such as problem-solving, decision-making, and learning from historical data.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_detection` - Pattern detection (0.0 to 1.0)
  - `abstract_connection` - Abstract connection (0.0 to 1.0)
  - `strategic_insight` - Strategic insight (0.0 to 1.0)
  - `adaptive_response` - Adaptive response (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_detection: float(),
          abstract_connection: float(),
          strategic_insight: float(),
          adaptive_response: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance pattern recognition by fostering an open mindset and curiosity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder pattern recognition as they can lead to a closed mindset.
      negative: 0.8,
      # Conflict can disrupt the pattern recognition process by causing distraction and stress.
      conflict: 0.7
    },
    learning_environment: %{
      # Structured environments enhance focus and systematic observation, boosting pattern recognition.
      structured: 1.3,
      # Chaotic settings can overwhelm cognitive processes, reducing the ability to recognize patterns.
      chaotic: 0.6,
      # Innovation-rich environments stimulate creative connections and enhance pattern discovery.
      innovative: 1.5,
      # Routine settings may limit exposure to new patterns, slightly reducing recognition ability.
      routine: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pattern_recognition,
    # Reflects a strong baseline intensity for detecting and interpreting patterns
    base_strength: 70,
    description: """
    Pattern recognition involves identifying and understanding recurring themes and relationships in various types of data.
    It influences cognitive processes such as abstract thinking, strategic planning, and adaptive learning.
    Individuals with strong pattern recognition skills can quickly discern connections and predict outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AbstractReasoning,
      PrismaticTraits.Cognitive.AdaptiveLearning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.LinearProcessing
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :abstract_thinking,
      :strategic_planning,
      :adaptive_learning,
      :problem_solving,
      :decision_making
    ],
    prompt_instructions: """
    When expressing pattern recognition, focus on identifying and articulating connections and trends.

    Specifically:
    - Maintain an analytical tone with emphasis on clarity and precision
    - Use language that highlights connections and patterns
    - Frame discussions around the discovery and interpretation of relationships
    - Exhibit curiosity and adaptability in exploring new data
    - Engage in interactions by drawing insightful parallels
    """,
    state: [
      pattern_detection: 0.75,
      abstract_connection: 0.7,
      strategic_insight: 0.8,
      adaptive_response: 0.7
    ]

  @impl true
@doc """
Handles the data_influx event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.PatternRecognition{}
    iex> event = %{type: :data_influx}
    iex> updated_state = PrismaticTraits.Cognitive.PatternRecognition.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.PatternRecognition)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :data_influx}) do

    # An influx of data provides opportunities to identify new patterns, thus enhancing this trait.
    %__MODULE__{
      state
      | pattern_detection: min(1.0, state.pattern_detection + 0.1),
        abstract_connection: min(1.0, state.abstract_connection + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_condition}) do
    # Stressful conditions can impede cognitive functions, reducing the capacity for pattern recognition.
    %__MODULE__{
      state
      | pattern_detection: max(0.3, state.pattern_detection - 0.2),
        adaptive_response: max(0.3, state.adaptive_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_stimulus}) do
    # Creative stimuli can enhance the ability to see patterns by encouraging innovative thinking.
    %__MODULE__{
      state
      | abstract_connection: min(1.0, state.abstract_connection + 0.1),
        strategic_insight: min(1.0, state.strategic_insight + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might not stimulate pattern recognition as much, maintaining or slightly decreasing current capability.
    %__MODULE__{
      state
      | strategic_insight: max(0.5, state.strategic_insight - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.PatternRecognition.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.PatternRecognition.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_detection = Map.get(state, :pattern_detection, 0.75)
    _abstract_connection = Map.get(state, :abstract_connection, 0.7)
    strategic_insight = Map.get(state, :strategic_insight, 0.8)
    _adaptive_response = Map.get(state, :adaptive_response, 0.7)

    """
    Express pattern recognition by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives and look for patterns with a pattern detection level of #{pattern_detection}
    - Identify underlying patterns and connections with strategic insight of #{strategic_insight}
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end
