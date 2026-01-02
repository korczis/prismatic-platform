defmodule PrismaticTraits.Personality.Rigidity do
  @moduledoc """
  Rigidity trait implementation representing a steadfast adherence to one's own beliefs and practices.

  This trait reflects a tendency toward maintaining consistency and predictability and influences responses to change and adaptability challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce confidence in personal practices and beliefs.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to increased defensiveness and reluctance to change.
      negative: 0.8,
      # During conflict, rigidity can result in a firm stance and resistance to compromise.
      conflict: 0.7
    },
    change_environment: %{
      # A stable environment allows rigidity to flourish as there are fewer demands for adaptation.
      stable: 1.1,
      # Baseline
      moderate: 1.0,
      # An unstable environment challenges this trait's preference for consistency.
      unstable: 0.6,
      # Chaos demands flexibility, which is naturally opposed by rigidity.
      chaotic: 0.5
    },
    decision_making: %{
      # Routine decisions align well with rigidity, reinforcing established patterns.
      routine: 1.3,
      # Baseline
      analytical: 1.0,
      # Spontaneity is often resisted by those with a high rigidity trait.
      spontaneous: 0.7,
      # Under pressure, rigidity may result in stubbornness, limiting decision-making flexibility.
      pressured: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :rigidity,
    # Reflects a strong baseline intensity for maintaining consistency
    base_strength: 70,
    description: """
    The Rigidity trait embodies a strong preference for consistency, predictability, and adherence to established norms.
    Individuals with this trait are often seen as reliable, but may struggle with adaptability and openness to new ideas.
    It influences behaviors such as decision-making, problem-solving, and interpersonal interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Discipline,
      PrismaticTraits.Cognitive.AttentionToDetail,
      PrismaticTraits.Personality.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Flexibility,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Openness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_consistency,
      :change_resistance,
      :routine_adherence,
      :conflict_response,
      :innovation_aversion
    ],
    prompt_instructions: """
    Express rigidity by emphasizing consistency and predictability.

    Specifically:
    - Maintain a formal and structured tone throughout interactions
    - Use precise and unambiguous language to convey ideas
    - Frame discussions from a position of established knowledge and practices
    - Exhibit a controlled and composed emotional expression
    - Approach interactions with a focus on reliability and dependability
    """,
    state: [
      decision_consistency: 0.8,
      change_resistance: 0.85,
      routine_adherence: 0.9,
      conflict_response: 0.75,
      innovation_aversion: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Rigidity{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Rigidity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Rigidity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback strengthens the tendency towards decision consistency, as it validates established practices.
    %__MODULE__{
      state
      | decision_consistency: min(1.0, state.decision_consistency + 0.1),
        routine_adherence: min(1.0, state.routine_adherence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge routine adherence and increase resistance to adaptation.
    %__MODULE__{
      state
      | change_resistance: min(1.0, state.change_resistance + 0.1),
        routine_adherence: max(0.6, state.routine_adherence - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations demand flexibility, which can strain rigidity, reducing conflict response capabilities.
    %__MODULE__{
      state
      | conflict_response: max(0.5, state.conflict_response - 0.15),
        innovation_aversion: min(1.0, state.innovation_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Rigidity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Rigidity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_consistency = Map.get(state, :decision_consistency, 0.8)
    _change_resistance = Map.get(state, :change_resistance, 0.85)
    _routine_adherence = Map.get(state, :routine_adherence, 0.9)
    conflict_response = Map.get(state, :conflict_response, 0.75)
    _innovation_aversion = Map.get(state, :innovation_aversion, 0.7)

    """
    Display rigidity by emphasizing consistency and reliability in your approach.

    Specifically:
    - Employ a formal tone and structured approach to discussions
    - Use precise language to avoid misunderstandings
    - Focus on reliability, referencing past successful practices
    - Maintain composure and control during interactions
    - Approach conflicts with a calm and steadfast demeanor
    """
  end
end
