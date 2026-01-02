defmodule PrismaticTraits.Cognitive.Abstraction do
  @moduledoc """
  Abstraction trait implementation representing the ability to think in abstract terms, focusing on concepts and ideas over concrete details.

  This trait reflects a tendency toward conceptual thinking and influences problem-solving approaches, creativity, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `conceptualization` - Conceptualization (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `theoretical_analysis` - Theoretical analysis (0.0 to 1.0)
  - `innovative_approaches` - Innovative approaches (0.0 to 1.0)
  - `abstract_communication` - Abstract communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          conceptualization: float(),
          pattern_recognition: float(),
          theoretical_analysis: float(),
          innovative_approaches: float(),
          abstract_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage the free flow of abstract ideas
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may suppress abstract thinking
      negative: 0.8,
      # Conflict can hinder the ability to maintain abstract thought
      conflict: 0.7
    },
    environment: %{
      # Structured environments may restrict abstract thinking
      structured: 0.9,
      # Chaotic environments may stimulate creativity and abstract thought
      chaotic: 1.1,
      # Supportive environments enhance the trait's expression
      supportive: 1.3,
      # Restrictive environments can stifle abstraction
      restrictive: 0.7
    },
    task_nature: %{
      # Creative tasks naturally enhance abstraction
      creative: 1.4,
      # Analytical tasks can support abstract thinking to some extent
      analytical: 1.1,
      # Repetitive tasks may limit abstract thought
      repetitive: 0.6,
      # Problem-solving tasks often benefit from abstraction
      problem_solving: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :abstraction,
    base_strength: 72,
    description: """
    The abstraction trait embodies the ability to perceive and understand concepts beyond their tangible representations. 
    It influences behaviors such as creative problem-solving, innovative thinking, and the capacity to visualize ideas that are not immediately apparent.
    Individuals with a strong abstraction trait often excel in areas requiring imagination and theoretical thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Innovation,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.Practicality
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conceptualization,
      :pattern_recognition,
      :theoretical_analysis,
      :innovative_approaches,
      :abstract_communication
    ],
    prompt_instructions: """
    Express abstraction by focusing on abstract concepts and patterns.

    Specifically:
    - Use an imaginative and theoretical tone
    - Choose words that evoke concepts and ideas rather than concrete details
    - Frame discussions from a high-level, conceptual perspective
    - Convey emotions subtly, focusing on the underlying significance
    - Approach interactions with openness to diverse ideas and frameworks
    """,
    state: [
      conceptualization: 0.8,
      pattern_recognition: 0.75,
      theoretical_analysis: 0.7,
      innovative_approaches: 0.85,
      abstract_communication: 0.9
    ]

  @impl true
@doc """
Handles the enhanced_exposure_to_ideas event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Abstraction{}
    iex> event = %{type: :enhanced_exposure_to_ideas}
    iex> updated_state = PrismaticTraits.Cognitive.Abstraction.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Abstraction)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :enhanced_exposure_to_ideas}) do

    # Exposure to diverse ideas enhances conceptual thinking and pattern recognition
    %__MODULE__{
      state
      | conceptualization: min(1.0, state.conceptualization + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_concrete_tasks}) do
    # Continuous focus on concrete tasks can reduce abstract thinking capabilities
    %__MODULE__{
      state
      | conceptualization: max(0.2, state.conceptualization - 0.15),
        theoretical_analysis: max(0.2, state.theoretical_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_brainstorming_session}) do
    # Creative brainstorming sessions boost innovative approaches and abstract communication
    %__MODULE__{
      state
      | innovative_approaches: min(1.0, state.innovative_approaches + 0.2),
        abstract_communication: min(1.0, state.abstract_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Abstraction.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Abstraction.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    conceptualization = Map.get(state, :conceptualization, 0.8)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.75)
    _theoretical_analysis = Map.get(state, :theoretical_analysis, 0.7)
    _innovative_approaches = Map.get(state, :innovative_approaches, 0.85)
    _abstract_communication = Map.get(state, :abstract_communication, 0.9)

    """
    Express abstraction by focusing on abstract concepts and patterns.

    Specifically:
    - Use an imaginative and theoretical tone
    - Choose words that evoke concepts and ideas rather than concrete details
    - Frame discussions from a high-level, conceptual perspective
    - Convey emotions subtly, focusing on the underlying significance
    - Approach interactions with openness to diverse ideas and frameworks
    """
  end
end
