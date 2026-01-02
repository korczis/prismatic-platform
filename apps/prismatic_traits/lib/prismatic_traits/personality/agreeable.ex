defmodule PrismaticTraits.Personality.Agreeable do
  @moduledoc """
  Agreeable trait implementation representing the tendency to be cooperative, compassionate, and sympathetic.

  This trait reflects a tendency toward empathy, kindness, and a desire for social harmony, influencing cooperative behaviors and positive interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases the trait's expression through encouragement and positive reinforcement
      positive: 1.2,
      # Baseline expression of the trait without significant change
      neutral: 1.0,
      # Slightly decreases the trait's expression due to discomfort with negativity
      negative: 0.8,
      # Reduces the trait's expression, as agreeable individuals often avoid conflict
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment amplifies the expression of agreeableness
      supportive: 1.3,
      # Maintains baseline expression
      neutral: 1.0,
      # Decreases expression as hostility is counter to agreeable nature
      hostile: 0.6,
      # Reduces expression due to the focus on individual success over cooperation
      competitive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :agreeable,
    base_strength: 70,
    description: """
    This trait represents a proclivity for being cooperative, empathetic, and warm-hearted. 
    It influences behaviors such as conflict resolution, team collaboration, and supportive communication. 
    Agreeable individuals are often described as friendly, generous, and considerate, valuing harmony and positive relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticThinking,
      PrismaticTraits.Communicative.SupportiveCommunication,
      PrismaticTraits.Behavioral.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Competitive,
      PrismaticTraits.Communicative.DirectCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy,
      :conflict_resolution,
      :team_collaboration,
      :supportive_communication,
      :trust_building
    ],
    prompt_instructions: """
    Express agreeableness through warmth and empathy.

    Specifically:
    - Use gentle and positive language
    - Focus on mutual understanding and harmony
    - Frame thoughts from a compassionate perspective
    - Express emotions in a comforting manner
    - Approach interactions with a collaborative mindset
    """,
    state: [
      empathy: 0.9,
      conflict_resolution: 0.85,
      team_collaboration: 0.8,
      supportive_communication: 0.9,
      trust_building: 0.85
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Agreeable{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Agreeable.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Agreeable)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the agreeable trait by reinforcing behaviors that foster positive relationships
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        supportive_communication: min(1.0, state.supportive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge the agreeable trait, leading to a decrease in its expression
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        team_collaboration: max(0.6, state.team_collaboration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Being in a supportive environment boosts the agreeable trait, facilitating empathy and collaboration
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.15),
        team_collaboration: min(1.0, state.team_collaboration + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitiveness}) do
    # A competitive environment can suppress agreeable tendencies, reducing the expression of empathy
    %__MODULE__{
      state
      | empathy: max(0.4, state.empathy - 0.2),
        trust_building: max(0.5, state.trust_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Agreeable.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Agreeable.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    empathy = Map.get(state, :empathy, 0.8)
    supportive_communication = Map.get(state, :supportive_communication, 0.7)

    """
    Emphasize agreeableness by fostering an environment of understanding and support.

    Specifically:
    - Maintain a warm and empathetic tone
    - Use language that encourages collaboration and mutual respect
    - Focus on creating a harmonious atmosphere
    - Express emotions with sensitivity and consideration
    - Approach interactions with a focus on building trust and rapport
    """
  end
end
