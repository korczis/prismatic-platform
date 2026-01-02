defmodule PrismaticTraits.Adaptive.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing a dynamic capacity to adapt and adjust to changing circumstances.

  This trait reflects a tendency toward openness, resilience, and adaptability, influencing how individuals respond to new situations and challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait, encouraging openness and adaptability.
      positive: 1.2,
      # Neutral interactions maintain the baseline state of flexibility.
      neutral: 1.0,
      # Negative interactions may hinder adaptability, causing slight rigidity.
      negative: 0.8,
      # During conflict, flexibility may decrease as stress leads to defensive responses.
      conflict: 0.7
    },
    environmental_change: %{
      # Stability maintains a neutral effect on flexibility.
      stable: 1.0,
      # Dynamic environments enhance flexibility by necessitating adaptation.
      dynamic: 1.3,
      # Unpredictability might challenge flexibility, causing potential stress.
      unpredictable: 0.6,
      # Routine environments can slightly reduce the need for flexibility.
      routine: 0.9
    },
    decision_making: %{
      # Collaborative decision-making boosts the trait by fostering inclusivity.
      collaborative: 1.4,
      # Independent decisions maintain the current state of flexibility.
      independent: 1.0,
      # Authoritative decisions can suppress flexibility, creating rigidity.
      authoritative: 0.8,
      # Ambiguous situations promote flexibility by requiring adaptive thinking.
      ambiguous: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :adaptive,
    category: :flexibility,
    # A moderate value reflecting a strong baseline intensity for this adaptive trait
    base_strength: 70,
    description: """
    Flexibility represents the ability to adapt to new circumstances and change perspectives with ease.
    It influences open-mindedness, resilience, and the capacity for creative problem-solving.
    Individuals with high flexibility tend to adjust their communication styles and approaches dynamically.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Inflexibility,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :adaptive_thinking,
      :open_communication,
      :problem_solving,
      :emotional_regulation,
      :collaborative_efforts
    ],
    prompt_instructions: """
    Express flexibility through open and adaptive communication styles.

    Specifically:
    - Maintain a tone of openness and inclusivity
    - Use language that encourages exploration and adaptation
    - Frame perspectives with a focus on growth and learning
    - Express emotions with balance and adaptability
    - Approach interactions with a collaborative and open-minded stance
    """,
    state: [
      adaptive_thinking: 0.8,
      open_communication: 0.75,
      problem_solving: 0.85,
      emotional_regulation: 0.7,
      collaborative_efforts: 0.9
    ]

  @doc """


  Handles event and updates trait state.


  """


  @doc """



  Handles the environment_change event and updates trait state.



  



  ## Examples



  



      iex> state = %PrismaticTraits.Adaptive.Flexibility{}



      iex> event = %{type: :environment_change}



      iex> updated_state = PrismaticTraits.Adaptive.Flexibility.handle_event(state, event)



      iex> is_struct(updated_state, PrismaticTraits.Adaptive.Flexibility)



      true



  



  """



  @impl true
  def handle_event(state, %{type: :environment_change}) do
    # Environmental changes can enhance or hinder flexibility depending on their nature.
    %__MODULE__{
      state
      | # Dynamic environments enhance adaptive thinking.
        adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        # Unpredictable changes may slightly affect emotional balance.
        emotional_regulation: max(0.6, state.emotional_regulation - 0.05)
    }
  end

  def handle_event(state, %{type: :interpersonal_conflict}) do
    # Conflict situations test flexibility, often requiring increased emotional regulation.
    %__MODULE__{
      state
      | # Conflict may hinder open communication.
        open_communication: max(0.5, state.open_communication - 0.2),
        # Heightened need for emotional control during conflicts.
        emotional_regulation: max(0.5, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(state, %{type: :positive_collaboration}) do
    # Positive collaboration boosts flexibility by enhancing collaborative efforts.
    %__MODULE__{
      state
      | # Positive collaborations enhance teamwork.
        collaborative_efforts: min(1.0, state.collaborative_efforts + 0.15),
        # Problem-solving improves with collaborative synergy.
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions.


  """


  @doc """



  Generates dynamic prompt instructions based on current trait state.



  



  ## Examples



  



      iex> state = %{}



      iex> instructions = PrismaticTraits.Adaptive.Flexibility.prompt_instructions(state)



      iex> is_binary(instructions)



      true



  



      iex> state = %{some_field: 0.8}



      iex> instructions = PrismaticTraits.Adaptive.Flexibility.prompt_instructions(state)



      iex> String.length(instructions) > 0



      true



  



  """



  @impl true
  def prompt_instructions(state) do
    adaptive_thinking = Map.get(state, :adaptive_thinking, 0.8)
    open_communication = Map.get(state, :open_communication, 0.75)

    """
    Express flexibility by fostering a dynamic and adaptive approach to interactions.

    Specifically:
    - Utilize adaptive thinking to explore diverse solutions
    - Engage in open communication, fostering inclusive dialogue
    - Balance emotional responses, maintaining composure and adaptability
    - Encourage collaborative efforts, enhancing team synergy
    - Embrace challenges as opportunities for growth and learning
    """
  end
end
