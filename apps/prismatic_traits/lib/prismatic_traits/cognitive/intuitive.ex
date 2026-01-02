defmodule PrismaticTraits.Cognitive.Intuitive do
  @moduledoc """
  Intuitive trait implementation representing a deep-seated preference for abstract thinking and pattern recognition.

  This trait reflects a tendency toward perceiving possibilities and connections beyond the immediate and influences decision-making processes, problem-solving approaches, and interpersonal interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `future_planning` - Future planning (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `conceptual_communication` - Conceptual communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          abstract_thinking: float(),
          future_planning: float(),
          creative_problem_solving: float(),
          conceptual_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages open-mindedness and imaginative thinking.
      positive: 1.2,
      # Baseline for interactions that neither stimulate nor hinder intuitive thinking.
      neutral: 1.0,
      # Negative interactions may cause a retreat into abstract thoughts as a defense.
      negative: 0.8,
      # During conflict, intuitive thinkers might withdraw to conceptualize solutions.
      conflict: 0.7
    },
    decision_making: %{
      # Intuitive thinkers thrive in environments that value quick, instinctual decisions.
      spontaneous: 1.3,
      # When forced to slow down, intuitive insights may be suppressed.
      deliberate: 0.9,
      # Working with others can stimulate new ideas and perspectives.
      collaborative: 1.1,
      # Isolation might limit input and reduce the flow of novel ideas.
      isolated: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuitive,
    base_strength: 72,
    description: """
    The Intuitive trait embodies a preference for abstract thinking, pattern recognition, and a focus on future possibilities.
    Individuals with this trait often exhibit a unique approach to problem-solving, favoring novel solutions and theoretical exploration over concrete data.
    They tend to communicate in metaphorical or conceptual terms, often seeking to understand the 'big picture.'
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.Expressive
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Pragmatism,
      PrismaticTraits.Communicative.Directness,
      PrismaticTraits.Emotional.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_thinking,
      :future_planning,
      :creative_problem_solving,
      :conceptual_communication
    ],
    prompt_instructions: """
    Express intuitive thinking by embracing abstract notions and complex interconnections.

    Specifically:
    - Use imaginative and metaphorical language
    - Frame ideas around potential and possibilities
    - Encourage open-ended exploration of concepts
    - Convey a sense of curiosity and wonder
    - Approach interactions with a focus on shared vision and understanding
    """,
    state: [
      pattern_recognition: 0.9,
      abstract_thinking: 0.85,
      future_planning: 0.8,
      creative_problem_solving: 0.9,
      conceptual_communication: 0.85
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Intuitive{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Intuitive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Intuitive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces intuitive tendencies, boosting confidence in abstract reasoning.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        abstract_thinking: min(1.0, state.abstract_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_challenge}) do
    # Structured challenges may constrain intuitive processes, requiring more concrete thinking.
    %__MODULE__{
      state
      | abstract_thinking: max(0.5, state.abstract_thinking - 0.15),
        conceptual_communication: max(0.5, state.conceptual_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_project}) do
    # Collaborative projects can stimulate new ideas and enhance pattern recognition.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.2),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Intuitive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Intuitive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.8)
    future_planning = Map.get(state, :future_planning, 0.7)

    """
    Express intuitive thinking with a focus on recognizing patterns and exploring abstract connections.

    Specifically:
    - Highlight abstract patterns and potential future developments
    - Use language that evokes imagination and broad perspectives
    - Encourage exploration of what might be, rather than what is
    - Engage others with a visionary and inclusive approach
    - Navigate discussions with a balance of curiosity and insight
    """
  end
end
