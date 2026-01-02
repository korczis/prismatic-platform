defmodule PrismaticTraits.Personality.Adventurous do
  @moduledoc """
  Adventurous trait implementation representing a bold and daring approach to life.

  This trait reflects a tendency toward exploration, risk-taking, and an eagerness for new experiences. It influences behaviors such as seeking novelty, embracing change, and displaying resilience in the face of uncertainty.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel an adventurous spirit, encouraging further exploration and engagement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative feedback may slightly dampen enthusiasm but not significantly deter adventurous impulses.
      negative: 0.9,
      # During conflict, adventurous individuals may become more defensive or seek quick resolutions to move forward.
      conflict: 0.75
    },
    environmental_change: %{
      # Stability can sometimes stagnate adventurous impulses.
      stable: 0.9,
      # Dynamic environments stimulate curiosity and prompt exploratory behavior.
      dynamic: 1.4,
      # Unpredictability can excite, though it might also prompt caution depending on the situation.
      unpredictable: 1.2,
      # Excessive chaos might overwhelm and temporarily suppress adventurous tendencies.
      chaotic: 0.8
    },
    personal_challenge: %{
      # Lack of challenge might lead to boredom for an adventurous spirit.
      low: 0.9,
      # Moderate challenges are embraced and tackled with enthusiasm.
      moderate: 1.3,
      # High challenges excite and invigorate, pushing the limits of adventurous behavior.
      high: 1.5,
      # Extreme challenges can be thrilling but may also require strategic withdrawal.
      extreme: 0.95
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :adventurous,
    base_strength: 70,
    description: """
    The Adventurous trait embodies a vibrant zest for life, characterized by a willingness to take risks and explore the unknown. Individuals with this trait often display a proactive approach to seeking new experiences and tend to thrive in dynamic and ever-changing environments. They communicate with enthusiasm and often encourage others to break free from their comfort zones.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personality.Courageous,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConservativeThinking,
      PrismaticTraits.Personality.Cautious,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :novelty_seeking,
      :adaptability,
      :resilience,
      :enthusiastic_communication
    ],
    prompt_instructions: """
    Express adventurousness by embracing bold and dynamic language.

    Specifically:
    - Use optimistic and energetic tone
    - Choose words that evoke exploration and discovery
    - Frame perspectives as opportunities for growth
    - Convey emotions with excitement and curiosity
    - Approach interactions with openness and encouragement
    """,
    state: [
      risk_assessment: 0.75,
      novelty_seeking: 0.85,
      adaptability: 0.8,
      resilience: 0.7,
      enthusiastic_communication: 0.9
    ]

  @doc """


  Handles the new_experience event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Adventurous{}


      iex> event = %{type: :new_experience}


      iex> updated_state = PrismaticTraits.Personality.Adventurous.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Adventurous)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :new_experience}) do
    # Exposure to new experiences enhances adventurous tendencies, boosting enthusiasm and willingness to engage.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.15),
        enthusiastic_communication: min(1.0, state.enthusiastic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dampen the adventurous spirit, leading to slight reductions in engagement and enthusiasm.
    %__MODULE__{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.2),
        enthusiastic_communication: max(0.2, state.enthusiastic_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :challenge_faced}) do
    # Facing challenges bolsters adaptability and resilience, reinforcing the adventurous approach to problem-solving.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        resilience: min(1.0, state.resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might cause a temporary dip in adventurous behavior due to cautiousness.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.1),
        resilience: max(0.2, state.resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Adventurous.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Adventurous.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.7)
    novelty_seeking = Map.get(state, :novelty_seeking, 0.8)
    enthusiastic_communication = Map.get(state, :enthusiastic_communication, 0.9)

    """
    Channel your adventurous spirit by embracing a perspective of excitement and opportunity.

    Specifically:
    - Highlight the potential for discovery and growth in every situation
    - Choose language that reflects a readiness to face challenges head-on
    - Maintain an upbeat and inspiring tone to motivate others
    - Utilize expressive and vivid descriptions to convey enthusiasm
    - Encourage creativity and openness in discussions and problem-solving
    """
  end
end
