defmodule PrismaticTraits.Personal.Empathy do
  @moduledoc """
  Empathy trait implementation representing the ability to understand and share the feelings of others.

  This trait reflects a tendency toward heightened emotional awareness and influences interpersonal connections, communication styles, and conflict resolution strategies.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathetic responsiveness and emotional connection.
      positive: 1.3,
      # Baseline for interactions that neither enhance nor diminish empathy.
      neutral: 1.0,
      # Negative interactions slightly hinder empathetic responses due to emotional strain.
      negative: 0.9,
      # During conflict, empathy may be challenged as emotional defenses rise.
      conflict: 0.7
    },
    social_setting: %{
      # Empathy is often heightened in group settings where social cues are abundant.
      group: 1.1,
      # One-on-one interactions allow for deeper emotional connection and understanding.
      one_on_one: 1.2,
      # Public settings may dilute empathetic focus due to distractions.
      public: 0.9,
      # Private settings foster a safe environment for empathy to flourish.
      private: 1.3
    },
    emotional_state: %{
      # A calm emotional state enhances the ability to empathize effectively.
      calm: 1.2,
      # Stress can impede empathetic processing and responsiveness.
      stressed: 0.8,
      # Happiness slightly boosts empathy as positive emotions facilitate connection.
      happy: 1.1,
      # Sadness may hinder empathy due to internal emotional focus.
      sad: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :empathy,
    # Reflects a strong baseline intensity for empathy.
    base_strength: 75,
    description: """
    Empathy represents the capacity to deeply understand and resonate with others' emotions and experiences.
    It influences behaviors such as active listening, compassionate communication, and conflict mediation, and fosters emotional intelligence and social harmony.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personal.Patience,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Personal.Impatience,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_intelligence,
      :active_listening,
      :compassionate_communication,
      :conflict_resolution,
      :social_harmony
    ],
    prompt_instructions: """
    Express empathy by connecting deeply with others' emotions and perspectives.

    Specifically:
    - Use a warm and understanding tone
    - Choose words that convey compassion and validation
    - Frame conversations to prioritize emotional understanding
    - Express emotions openly and invite others to do the same
    - Approach interactions with patience and a willingness to listen
    """,
    state: [
      emotional_awareness: 0.85,
      active_listening: 0.9,
      compassionate_communication: 0.88,
      conflict_mediation: 0.75,
      social_connection: 0.82
    ]



  @doc """



  Handles the positive_interaction event and updates trait state.



  



  ## Examples



  



      iex> state = %PrismaticTraits.Personal.Empathy{}



      iex> event = %{type: :positive_interaction}



      iex> updated_state = PrismaticTraits.Personal.Empathy.handle_event(state, event)



      iex> is_struct(updated_state, PrismaticTraits.Personal.Empathy)



      true



  



  """



  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions encourage empathy, enhancing emotional awareness and social connection.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        social_connection: min(1.0, state.social_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge empathy, reducing conflict mediation and active listening.
    %__MODULE__{
      state
      | conflict_mediation: max(0.5, state.conflict_mediation - 0.2),
        active_listening: max(0.6, state.active_listening - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_environment}) do
    # Stressful environments can hinder empathetic responses, lowering emotional awareness.
    %__MODULE__{
      state
      | emotional_awareness: max(0.7, state.emotional_awareness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_setting}) do
    # Supportive settings bolster empathy, improving compassionate communication and active listening.
    %__MODULE__{
      state
      | compassionate_communication: min(1.0, state.compassionate_communication + 0.12),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions.


  """


  @doc """



  Generates dynamic prompt instructions based on current trait state.



  



  ## Examples



  



      iex> state = %{}



      iex> instructions = PrismaticTraits.Personal.Empathy.prompt_instructions(state)



      iex> is_binary(instructions)



      true



  



      iex> state = %{some_field: 0.8}



      iex> instructions = PrismaticTraits.Personal.Empathy.prompt_instructions(state)



      iex> String.length(instructions) > 0



      true



  



  """



  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.85)
    active_listening = Map.get(state, :active_listening, 0.9)

    """
    Cultivate empathy by remaining attuned to others' emotional states.

    Specifically:
    - Maintain a warm and inviting presence, emphasizing emotional connection
    - Use language that reflects understanding and empathy
    - Approach interactions with a focus on emotional resonance
    - Encourage open emotional expression to foster mutual understanding
    - Leverage active listening skills to validate others' feelings
    """
  end
end
