defmodule PrismaticTraits.Personality.CloseMindedness do
  @moduledoc """
  Close_mindedness trait implementation representing a strong preference for familiar ideas and resistance to new perspectives.

  This trait reflects a tendency toward rigidity in thought and influences how an individual responds to change, novelty, and differing opinions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces existing beliefs, slightly increasing close-mindedness.
      positive: 1.1,
      # Baseline, neither increasing nor decreasing close-mindedness.
      neutral: 1.0,
      # Negative interactions may cause entrenchment in one's own beliefs.
      negative: 0.9,
      # In conflict, close-mindedness can become more pronounced, leading to further resistance to other views.
      conflict: 0.7
    },
    change_adaptability: %{
      # High adaptability to change reduces close-mindedness as new ideas are more readily accepted.
      high_change: 0.8,
      # Low adaptability to change increases close-mindedness due to discomfort with new ideas.
      low_change: 1.3,
      # No change maintains the current level of close-mindedness.
      no_change: 1.0
    },
    familiarity_preference: %{
      # Preference for familiar concepts increases close-mindedness as new ideas are resisted.
      high_familiarity: 1.4,
      moderate_familiarity: 1.1,
      # Openness to unfamiliar concepts can reduce close-mindedness.
      low_familiarity: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :close_mindedness,
    base_strength: 70,
    description: """
    Close-mindedness is characterized by a strong preference for the familiar and a resistance to embracing new perspectives. 
    Those with this trait often exhibit rigid thinking patterns and may struggle to adapt to change or accept differing viewpoints.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Stability,
      PrismaticTraits.Cognitive.ConservativeThinking,
      PrismaticTraits.Behavioral.RoutineAdherence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Openness,
      PrismaticTraits.Cognitive.AdaptiveLearning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :emotional_resilience,
      :social_interaction,
      :risk_assessment
    ],
    prompt_instructions: """
    Express close-mindedness with a focus on certainty and familiarity.

    Specifically:
    - Use definitive language and avoid speculative words
    - Maintain a consistent perspective without wavering
    - Show emotional restraint and preference for familiar emotions
    - Approach interactions with a preference for like-minded individuals
    """,
    state: [
      rigidity: 0.8,
      adaptability: 0.6,
      openness_to_experience: 0.4,
      emotional_resilience: 0.7
    ]

  @doc """


  Handles the positive_reinforcement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.CloseMindedness{}


      iex> event = %{type: :positive_reinforcement}


      iex> updated_state = PrismaticTraits.Personality.CloseMindedness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.CloseMindedness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement of existing beliefs increases the rigidity of thought, strengthening close-mindedness.
    %__MODULE__{
      state
      | rigidity: min(1.0, state.rigidity + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_diversity}) do
    # Exposure to diverse ideas may decrease close-mindedness by challenging existing beliefs.
    %__MODULE__{
      state
      | rigidity: max(0.5, state.rigidity - 0.2),
        openness_to_experience: min(1.0, state.openness_to_experience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # During conflict, close-mindedness may become more pronounced as the individual resists opposing views.
    %__MODULE__{
      state
      | rigidity: min(1.0, state.rigidity + 0.2),
        adaptability: max(0.4, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_change}) do
    # A change in routine can decrease close-mindedness by fostering adaptability.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        openness_to_experience: max(0.3, state.openness_to_experience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.CloseMindedness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.CloseMindedness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    rigidity = Map.get(state, :rigidity, 0.8)
    adaptability = Map.get(state, :adaptability, 0.6)
    openness_to_experience = Map.get(state, :openness_to_experience, 0.4)

    """
    Express close-mindedness by emphasizing certainty and familiarity.

    Specifically:
    - Use definite language and avoid ambiguity
    - Focus on familiar concepts and ideas
    - Display emotional restraint, avoiding outward expression
    - Engage with like-minded individuals, preferring consensus over conflict
    - Highlight the importance of routine and stability
    """
  end
end
