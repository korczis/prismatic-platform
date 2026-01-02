defmodule PrismaticTraits.Personality.Adaptability do
  @moduledoc """
  Adaptability trait implementation representing the capacity to adjust effectively to new conditions and environments.

  This trait reflects a tendency toward flexibility, openness to change, and influences behaviors such as problem-solving, resilience in the face of obstacles, and the ability to thrive in dynamic situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance adaptability by encouraging openness and flexibility.
      positive: 1.2,
      # Neutral interactions maintain baseline adaptability.
      neutral: 1.0,
      # Adaptability may decrease slightly in response to negativity, due to stress or defensiveness.
      negative: 0.8,
      # During conflict, adaptability is challenged, requiring effort to remain flexible.
      conflict: 0.7
    },
    environment_stability: %{
      # In stable environments, adaptability remains at baseline.
      stable: 1.0,
      # Frequent changes enhance adaptability as it thrives on variety.
      changing: 1.3,
      # Unpredictable settings can strain adaptability, causing slight reduction.
      unpredictable: 0.9,
      # In chaotic environments, adaptability is most strained, requiring significant effort.
      chaotic: 0.6
    },
    task_complexity: %{
      # Simple tasks don't particularly affect adaptability.
      simple: 1.0,
      # Moderate complexity slightly boosts adaptability as it engages problem-solving skills.
      moderate: 1.1,
      # High complexity enhances adaptability by necessitating creative solutions.
      complex: 1.2,
      # Overwhelming tasks can hinder adaptability due to cognitive overload.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :adaptability,
    # Reflects a strong baseline intensity for adaptability.
    base_strength: 70,
    description: """
    Adaptability represents the ability to adjust one's approach and mindset in response to changing circumstances and challenges.
    It influences behaviors such as creative problem-solving, resilience, and the ability to maintain composure and effectiveness in dynamic environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Behavioral.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Inflexibility,
      PrismaticTraits.Social.Aloofness,
      PrismaticTraits.Behavioral.Stubbornness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :emotional_regulation,
      :decision_making,
      :interpersonal_interaction,
      :stress_management
    ],
    prompt_instructions: """
    Express adaptability through flexible thinking and openness to new ideas.

    Specifically:
    - Use an optimistic and proactive tone
    - Choose inclusive and dynamic language
    - Frame perspectives from a growth-oriented mindset
    - Convey emotional resilience and positivity
    - Approach interactions with empathy and understanding
    """,
    state: [
      problem_solving: 0.85,
      emotional_regulation: 0.8,
      decision_making: 0.75,
      interpersonal_interaction: 0.9,
      stress_management: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Adaptability{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Adaptability.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Adaptability)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances adaptability by boosting confidence and openness to further adjustments.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        interpersonal_interaction: min(1.0, state.interpersonal_interaction + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes test adaptability, often requiring enhanced problem-solving and stress management.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge adaptability by straining emotional regulation and interpersonal interaction.
    %__MODULE__{
      state
      | emotional_regulation: max(0.6, state.emotional_regulation - 0.1),
        interpersonal_interaction: max(0.7, state.interpersonal_interaction - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Tackling complex tasks can enhance problem-solving skills and decision-making aspects of adaptability.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Adaptability.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Adaptability.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    problem_solving = Map.get(state, :problem_solving, 0.85)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)
    interpersonal_interaction = Map.get(state, :interpersonal_interaction, 0.9)
    _stress_management = Map.get(state, :stress_management, 0.7)

    """
    Embrace adaptability by focusing on versatile thinking and emotional resilience.

    Specifically:
    - Highlight creative solutions and innovative approaches
    - Maintain a calm and composed demeanor in communication
    - Encourage open dialogue and active listening in interactions
    - Emphasize the importance of flexibility and willingness to learn
    - Balance assertiveness with empathy to navigate complex social dynamics
    """
  end
end
