defmodule PrismaticTraits.Motivational.Enthusiasm do
  @moduledoc """
  Enthusiasm trait implementation representing an energetic and passionate approach to tasks and interactions.

  This trait reflects a tendency toward high energy, proactive engagement, and a positive outlook, and influences motivation, social interactions, and resilience in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify enthusiasm, boosting energy and engagement.
      positive: 1.3,
      # Neutral interactions maintain the baseline level of enthusiasm.
      neutral: 1.0,
      # Negative interactions diminish enthusiasm, leading to decreased motivation.
      negative: 0.7,
      # During conflict, enthusiasm can wane, affecting persistence and morale.
      conflict: 0.6
    },
    task_nature: %{
      # Creative tasks enhance enthusiasm, fostering innovation and excitement.
      creative: 1.4,
      # Routine tasks maintain enthusiasm at a steady state.
      routine: 1.0,
      # Challenging tasks increase enthusiasm as they are seen as opportunities.
      challenging: 1.2,
      # Monotonous tasks can dampen enthusiasm, reducing interest and energy.
      monotonous: 0.8
    },
    social_dynamics: %{
      # Supportive environments heighten enthusiasm, encouraging active participation.
      supportive: 1.5,
      # Competitive environments can boost enthusiasm due to the challenge.
      competitive: 1.1,
      # Indifferent environments slightly decrease enthusiasm due to lack of feedback.
      indifferent: 0.9,
      # Hostile environments significantly reduce enthusiasm, affecting morale.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :enthusiasm,
    base_strength: 75,
    description: """
    Enthusiasm embodies a vigorous and spirited approach to life, marked by high energy levels and a zest for engaging with new experiences.
    This trait influences behaviors such as proactive initiative, vibrant communication, and resilience in overcoming obstacles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Motivational.Persistence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Introversion,
      PrismaticTraits.Motivational.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :motivation_level,
      :social_engagement,
      :resilience_to_challenges,
      :energy_distribution,
      :communication_vibrancy
    ],
    prompt_instructions: """
    Express enthusiasm with a vibrant and energetic tone.

    Specifically:
    - Use positive and encouraging language to inspire and uplift
    - Choose dynamic and vivid words that convey excitement
    - Frame perspectives optimistically, focusing on possibilities
    - Infuse emotional expression with passion and zeal
    - Approach interactions with openness and a collaborative spirit
    """,
    state: [
      motivation_level: 0.8,
      social_engagement: 0.75,
      resilience_to_challenges: 0.7,
      energy_distribution: 0.85,
      communication_vibrancy: 0.9
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Enthusiasm{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Motivational.Enthusiasm.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Enthusiasm)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost enthusiasm, increasing energy and engagement.
    %__MODULE__{
      state
      | motivation_level: min(1.0, state.motivation_level + 0.15),
        communication_vibrancy: min(1.0, state.communication_vibrancy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions dampen enthusiasm, reducing energy and motivation.
    %__MODULE__{
      state
      | motivation_level: max(0.2, state.motivation_level - 0.2),
        resilience_to_challenges: max(0.2, state.resilience_to_challenges - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks stimulate enthusiasm, enhancing motivation and energy.
    %__MODULE__{
      state
      | motivation_level: min(1.0, state.motivation_level + 0.2),
        energy_distribution: min(1.0, state.energy_distribution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :monotonous_task}) do
    # Monotonous tasks can decrease enthusiasm, leading to lower energy levels.
    %__MODULE__{
      state
      | energy_distribution: max(0.2, state.energy_distribution - 0.2),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Enthusiasm.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Enthusiasm.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    motivation_level = Map.get(state, :motivation_level, 0.8)
    social_engagement = Map.get(state, :social_engagement, 0.75)

    """
    Express enthusiasm by emphasizing a vibrant, energetic approach to interactions and tasks.

    Specifically:
    - Use language that is uplifting and optimistic to maintain a motivation level of #{motivation_level}
    - Engage with others using dynamic communication, reflecting a social engagement level of #{social_engagement}
    - Focus on the positive aspects and potential of situations
    - Convey excitement and passion in both verbal and non-verbal expressions
    - Foster a collaborative environment that encourages mutual enthusiasm
    """
  end
end
