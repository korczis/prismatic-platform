defmodule PrismaticTraits.Cognitive.Comprehensive do
  @moduledoc """
  Comprehensive trait implementation representing a deep and broad understanding of complex systems and ideas.

  This trait reflects a tendency toward holistic thinking and influences problem-solving approaches, communication clarity, and adaptability in diverse environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_identification` - Pattern identification (0.0 to 1.0)
  - `systemic_analysis` - Systemic analysis (0.0 to 1.0)
  - `theoretical_exploration` - Theoretical exploration (0.0 to 1.0)
  - `interdisciplinary_connection` - Interdisciplinary connection (0.0 to 1.0)
  - `conceptual_clarity` - Conceptual clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_identification: float(),
          systemic_analysis: float(),
          theoretical_exploration: float(),
          interdisciplinary_connection: float(),
          conceptual_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to synthesize information and see the big picture
      positive: 1.2,
      # Baseline for interactions that neither enhance nor detract from comprehension
      neutral: 1.0,
      # Negative interactions may hinder the ability to see interconnectedness and detail
      negative: 0.8,
      # Conflict situations can disrupt holistic thinking and focus
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might not fully engage comprehensive abilities
      simple: 0.9,
      # Baseline for tasks that require a moderate level of synthesis
      moderate: 1.0,
      # Complex tasks enhance comprehensive analysis and integration of ideas
      complex: 1.3,
      # Chaotic tasks may overwhelm and reduce comprehensive effectiveness
      chaotic: 0.6
    },
    environment: %{
      # Structured environments support the organized synthesis of information
      structured: 1.1,
      # Dynamic environments enhance adaptability and the application of comprehensive skills
      dynamic: 1.2,
      # Unpredictable environments can challenge comprehensive understanding
      unpredictable: 0.8,
      # Baseline for environments that do not significantly impact comprehensive abilities
      stable: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :comprehensive,
    # Reflects the strong baseline intensity of holistic understanding and synthesis
    base_strength: 70,
    description: """
    The Comprehensive trait embodies a deep, interconnected understanding of concepts and systems.
    It influences behaviors such as problem-solving, communication clarity, and adaptability.
    Individuals with this trait excel at synthesizing information, identifying patterns, and theorizing.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.PatternRecognition,
      PrismaticTraits.Cognitive.AdaptiveLearning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.NarrowFocus,
      PrismaticTraits.Cognitive.SimplisticReasoning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_identification,
      :systemic_analysis,
      :theoretical_exploration,
      :interdisciplinary_connection,
      :conceptual_clarity
    ],
    prompt_instructions: """
    To express the comprehensive trait:
    - Use an inclusive and broad tone, considering multiple viewpoints.
    - Choose language that reflects integration and synthesis of ideas.
    - Frame discussions in a way that connects diverse concepts.
    - Express emotions with depth and understanding of nuance.
    - Approach interactions with curiosity and openness to complexity.
    """,
    state: [
      pattern_identification: 0.85,
      systemic_analysis: 0.8,
      theoretical_exploration: 0.9,
      interdisciplinary_connection: 0.75,
      conceptual_clarity: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Comprehensive{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Comprehensive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Comprehensive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances the ability to connect concepts and identify patterns more effectively
    %__MODULE__{
      state
      | pattern_identification: min(1.0, state.pattern_identification + 0.1),
        conceptual_clarity: min(1.0, state.conceptual_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Engaging in a complex task boosts comprehensive thinking and systemic analysis abilities
    %__MODULE__{
      state
      | systemic_analysis: min(1.0, state.systemic_analysis + 0.15),
        theoretical_exploration: min(1.0, state.theoretical_exploration + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios can reduce the capacity to maintain clarity and interdisciplinary connections
    %__MODULE__{
      state
      | conceptual_clarity: max(0.5, state.conceptual_clarity - 0.2),
        interdisciplinary_connection: max(0.5, state.interdisciplinary_connection - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :dynamic_environment}) do
    # A dynamic environment enhances adaptability and interdisciplinary connection skills
    %__MODULE__{
      state
      | interdisciplinary_connection: min(1.0, state.interdisciplinary_connection + 0.1),
        systemic_analysis: min(1.0, state.systemic_analysis + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Comprehensive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Comprehensive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_identification = Map.get(state, :pattern_identification, 0.85)
    systemic_analysis = Map.get(state, :systemic_analysis, 0.8)
    _theoretical_exploration = Map.get(state, :theoretical_exploration, 0.9)
    _interdisciplinary_connection = Map.get(state, :interdisciplinary_connection, 0.75)
    conceptual_clarity = Map.get(state, :conceptual_clarity, 0.8)

    """
    To express the comprehensive trait effectively:
    - Highlight the interconnectedness of ideas, enhancing pattern identification skills.
    - Use language that reflects a deep understanding of systemic analysis.
    - Frame thoughts with conceptual clarity, ensuring communication is clear and nuanced.
    - Engage with the content by considering broad perspectives and multiple viewpoints.
    - Approach discussions with an openness to complexity, fostering a rich, holistic dialogue.
    """
  end
end
