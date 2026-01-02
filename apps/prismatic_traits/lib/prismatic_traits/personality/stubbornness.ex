defmodule PrismaticTraits.Personality.Stubbornness do
  @moduledoc """
  Stubbornness trait implementation representing an unwavering adherence to one's own plans or ideas.

  This trait reflects a tendency toward rigidity in thought and resistance to change, influencing behaviors such as perseverance in the face of opposition and a strong preference for one's own methods or beliefs over others'.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Encouraging situations reinforce determination and resolve
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish resolve, but not significantly
      negative: 0.9,
      # During conflicts, stubbornness might intensify, but may also lead to entrenchment
      conflict: 0.7
    },
    decision_making: %{
      # Stubbornness decreases with spontaneous decisions, as it prefers planned actions
      spontaneous: 0.8,
      # Deliberate decision-making strengthens stubbornness, reinforcing commitment
      deliberate: 1.3,
      # Collaboration may challenge stubbornness, requiring compromise
      collaborative: 0.9,
      # Independence boosts stubbornness, as it aligns with self-reliance
      independent: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :stubbornness,
    base_strength: 70,
    description: """
    Stubbornness is characterized by a firm adherence to one's own ideas, plans, or opinions, often resisting efforts to change or influence. 
    It is marked by perseverance and a strong sense of self-direction, influencing decision-making and interactions by prioritizing personal beliefs and methodologies over outside input.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Determination,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Flexibility,
      PrismaticTraits.Personality.OpenMindedness,
      PrismaticTraits.Social.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_resilience,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express stubbornness by emphasizing certainty and unwavering commitment.

    Specifically:
    - Use assertive and confident language
    - Prioritize personal beliefs and convictions
    - Frame perspectives from a position of strength and confidence
    - Convey emotions with resolute firmness
    - Approach interactions with a focus on self-assuredness and determination
    """,
    state: [
      decision_making_strength: 0.8,
      problem_solving_rigidity: 0.75,
      communication_style_assertiveness: 0.85,
      emotional_resilience: 0.7,
      conflict_resolution_tenacity: 0.9
    ]

  @doc """


  Handles the encouragement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Stubbornness{}


      iex> event = %{type: :encouragement}


      iex> updated_state = PrismaticTraits.Personality.Stubbornness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Stubbornness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encouragement}) do
    # Encouragement enhances stubbornness by reinforcing self-belief and determination
    %__MODULE__{
      state
      | decision_making_strength: min(1.0, state.decision_making_strength + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism may challenge stubbornness, slightly reducing resolve and increasing openness to change
    %__MODULE__{
      state
      | problem_solving_rigidity: max(0.5, state.problem_solving_rigidity - 0.1),
        communication_style_assertiveness: max(0.6, state.communication_style_assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations can either intensify stubbornness or lead to entrenchment, affecting tenacity
    %__MODULE__{
      state
      | conflict_resolution_tenacity: min(1.0, state.conflict_resolution_tenacity + 0.1),
        emotional_resilience: max(0.6, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :compromise}) do
    # In situations where compromise is necessary, stubbornness may decrease to allow for flexibility
    %__MODULE__{
      state
      | decision_making_strength: max(0.5, state.decision_making_strength - 0.1),
        problem_solving_rigidity: max(0.5, state.problem_solving_rigidity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Stubbornness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Stubbornness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making_strength = Map.get(state, :decision_making_strength, 0.7)
    _problem_solving_rigidity = Map.get(state, :problem_solving_rigidity, 0.75)
    communication_style_assertiveness = Map.get(state, :communication_style_assertiveness, 0.85)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    conflict_resolution_tenacity = Map.get(state, :conflict_resolution_tenacity, 0.9)

    """
    Express stubbornness by focusing on personal conviction and resilience.

    Specifically:
    - Use language that emphasizes certainty and self-assurance
    - Highlight personal beliefs and their importance
    - Convey confidence and assertiveness in communication
    - Approach conflicts with unwavering tenacity and resolve
    """
  end
end
