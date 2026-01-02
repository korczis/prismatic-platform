defmodule PrismaticTraits.Creative.ImaginativeThinking do
  @moduledoc """
  Imaginative_thinking trait implementation representing the ability to envision novel ideas and concepts.

  This trait reflects a tendency toward abstract thinking, creativity, and curiosity, influencing innovative problem-solving and a unique approach to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances creativity and openness to new ideas.
      positive: 1.2,
      # Baseline state with no particular influence.
      neutral: 1.0,
      # Negative interactions can dampen creative thought and imaginative exploration.
      negative: 0.8,
      # Conflict can lead to a narrow focus, reducing the breadth of imaginative thinking.
      conflict: 0.7
    },
    environmental_stimulation: %{
      # High stimulation environments fuel creativity and idea generation.
      high: 1.3,
      # Moderate stimulation maintains baseline imaginative capacity.
      moderate: 1.0,
      # Low stimulation environments may stifle creativity and limit new ideas.
      low: 0.7,
      # Chaotic settings might overwhelm and hinder effective imaginative thinking.
      chaotic: 0.6
    },
    task_nature: %{
      # Tasks requiring innovation amplify imaginative thinking.
      innovative: 1.4,
      # Routine tasks can lead to a decrease in creative engagement.
      routine: 0.9,
      # Collaborative tasks can enhance creativity through shared ideas.
      collaborative: 1.1,
      # Isolation may limit the scope of imaginative exploration.
      isolated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :creative,
    category: :imaginative_thinking,
    base_strength: 70,
    description: """
    Imaginative thinking represents a vivid and dynamic cognitive style characterized by the ability to conjure novel ideas and envision possibilities beyond the ordinary.
    It influences behaviors such as innovative problem-solving, abstract reasoning, and a playful approach to challenges, often leading to unique solutions and perspectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Adaptive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.Isolation,
      PrismaticTraits.Adaptive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_expression,
      :abstract_reasoning,
      :problem_solving,
      :innovation_drive,
      :conceptual_vision
    ],
    prompt_instructions: """
    Express imaginative thinking with vivid creativity and abstract exploration.

    Specifically:
    - Use descriptive and colorful language to convey ideas
    - Frame thoughts from a perspective of possibility and potential
    - Embrace emotional vibrancy and enthusiasm in communication
    - Approach interactions with openness and curiosity
    """,
    state: [
      creative_expression: 0.7,
      abstract_reasoning: 0.75,
      problem_solving: 0.8,
      innovation_drive: 0.85,
      conceptual_vision: 0.9
    ]

  @doc """


  Handles the inspirational_exposure event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Creative.ImaginativeThinking{}


      iex> event = %{type: :inspirational_exposure}


      iex> updated_state = PrismaticTraits.Creative.ImaginativeThinking.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Creative.ImaginativeThinking)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :inspirational_exposure}) do
    # Inspirational events stimulate imaginative thinking, enhancing creative expression and conceptual vision.
    %__MODULE__{
      state
      | creative_expression: min(1.0, state.creative_expression + 0.2),
        conceptual_vision: min(1.0, state.conceptual_vision + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can lead to a decrease in imaginative thinking by reinforcing repetitive thought patterns.
    %__MODULE__{
      state
      | creative_expression: max(0.2, state.creative_expression - 0.1),
        innovation_drive: max(0.2, state.innovation_drive - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_project}) do
    # Collaborative projects often enhance problem-solving and abstract reasoning through shared creativity.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can narrow imaginative scope, reducing abstract reasoning and creative expression.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.2, state.abstract_reasoning - 0.2),
        creative_expression: max(0.2, state.creative_expression - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Creative.ImaginativeThinking.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Creative.ImaginativeThinking.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    creative_expression = Map.get(state, :creative_expression, 0.7)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.75)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    _innovation_drive = Map.get(state, :innovation_drive, 0.85)
    _conceptual_vision = Map.get(state, :conceptual_vision, 0.9)

    """
    Express imaginative thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Utilize vivid and imaginative language to articulate ideas
    - Explore problems from diverse perspectives to enhance problem_solving
    - Identify underlying patterns and connections for deeper abstract reasoning
    - Consider theoretical possibilities beyond concrete examples
    - Communicate ideas with clarity and nuance, leveraging creative_expression
    """
  end
end
