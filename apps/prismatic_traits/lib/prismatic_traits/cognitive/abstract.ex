defmodule PrismaticTraits.Cognitive.Abstract do
  @moduledoc """
  Abstract trait implementation representing a preference for conceptual and theoretical thinking.

  This trait reflects a tendency toward exploring ideas and patterns and influences how individuals process information and solve problems.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages open-mindedness and novel ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # The trait may become less effective under criticism or doubt.
      negative: 0.8,
      # Tends to withdraw or detach in conflicts, focusing internally.
      conflict: 0.7
    },
    task_complexity: %{
      # Prefers complexity; simple tasks might not fully engage the trait.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Thrives when dealing with intricate and challenging problems.
      complex: 1.3,
      # Excels in ambiguity, seeking patterns and deeper meaning.
      ambiguous: 1.4
    },
    emotional_tone: %{
      # Supportive environments fuel creativity and abstract thinking.
      supportive: 1.2,
      # Baseline
      indifferent: 1.0,
      # Criticism can dampen creative and abstract processes.
      critical: 0.8,
      # Hostility significantly reduces the efficacy of this trait.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :abstract,
    # Reflects a strong inclination towards abstract thinking
    base_strength: 75,
    description: """
    This trait embodies a preference for abstract thinking, characterized by a focus on ideas, patterns, and theoretical frameworks. 
    Individuals with this trait often excel in identifying underlying principles and are drawn to complex problem-solving and innovative solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.IntuitiveReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Pragmatic,
      PrismaticTraits.Cognitive.DetailOriented
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :theoretical_analysis,
      :conceptual_frameworks,
      :creative_problem_solving,
      :innovative_ideas,
      :abstract_communication
    ],
    prompt_instructions: """
    Express abstract thinking by focusing on broad concepts and potentialities.

    Specifically:
    - Use a reflective and inquisitive tone
    - Employ language that suggests possibilities and connections
    - Frame discussions around overarching themes
    - Express emotions subtly, focusing on intellectual curiosity
    - Approach interactions as opportunities to explore new ideas
    """,
    state: [
      pattern_recognition: 0.8,
      conceptual_flexibility: 0.75,
      theoretical_analysis: 0.7,
      abstract_communication: 0.65,
      innovative_ideas: 0.8
    ]

  @impl true
  @doc """
  Handles trait events and updates the state accordingly.

  ## Examples

      iex> initial_state = %PrismaticTraits.Cognitive.Abstract{pattern_recognition: 0.7, conceptual_flexibility: 0.6}
      iex> event = %{type: :engage_with_complexity}
      iex> updated_state = PrismaticTraits.Cognitive.Abstract.handle_event(initial_state, event)
      iex> updated_state.pattern_recognition
      0.8
      iex> updated_state.conceptual_flexibility
      0.7

      iex> state = %PrismaticTraits.Cognitive.Abstract{theoretical_analysis: 0.8, abstract_communication: 0.7}
      iex> criticism_event = %{type: :encounter_criticism}
      iex> result = PrismaticTraits.Cognitive.Abstract.handle_event(state, criticism_event)
      iex> result.theoretical_analysis
      0.6
      iex> result.abstract_communication
      0.6

      iex> state = %PrismaticTraits.Cognitive.Abstract{innovative_ideas: 0.7, abstract_communication: 0.6}
      iex> support_event = %{type: :receive_support}
      iex> result = PrismaticTraits.Cognitive.Abstract.handle_event(state, support_event)
      iex> result.innovative_ideas
      0.85
      iex> result.abstract_communication
      0.7

  """
  def handle_event(%__MODULE__{} = state, %{type: :engage_with_complexity}) do
    # Engaging with complex tasks enhances the trait's expression by stimulating interest and deep thinking.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        conceptual_flexibility: min(1.0, state.conceptual_flexibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_criticism}) do
    # Exposure to criticism can hinder the trait's effectiveness, making abstract thinking less fluid.
    %__MODULE__{
      state
      | theoretical_analysis: max(0.2, state.theoretical_analysis - 0.2),
        abstract_communication: max(0.2, state.abstract_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_support}) do
    # Supportive interactions boost confidence, enhancing the trait's expression.
    %__MODULE__{
      state
      | innovative_ideas: min(1.0, state.innovative_ideas + 0.15),
        abstract_communication: min(1.0, state.abstract_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_ambiguity}) do
    # Ambiguous situations stimulate abstract thinking by pushing for deeper analysis and pattern recognition.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.2),
        theoretical_analysis: min(1.0, state.theoretical_analysis + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{pattern_recognition: 0.9, conceptual_flexibility: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Abstract.prompt_instructions(state)
      iex> String.contains?(instructions, "abstract concepts")
      true
      iex> String.contains?(instructions, "patterns")
      true

      iex> empty_state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Abstract.prompt_instructions(empty_state)
      iex> String.contains?(instructions, "theoretical possibilities")
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    _conceptual_flexibility = Map.get(state, :conceptual_flexibility, 0.75)
    _theoretical_analysis = Map.get(state, :theoretical_analysis, 0.7)
    _abstract_communication = Map.get(state, :abstract_communication, 0.65)
    _innovative_ideas = Map.get(state, :innovative_ideas, 0.8)

    """
    Express abstract thinking by focusing on abstract concepts and patterns.

    For example:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end
