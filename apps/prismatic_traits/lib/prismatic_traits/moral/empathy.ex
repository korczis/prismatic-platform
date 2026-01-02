defmodule PrismaticTraits.Moral.Empathy do
  @moduledoc """
  Empathy trait implementation representing the capacity to understand and share the feelings of others.

  This trait reflects a tendency toward deep emotional resonance and connection with others and influences compassionate responses, active listening, and supportive interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce empathy, enhancing emotional connection and understanding.
      positive: 1.2,
      # Baseline - no significant impact on the trait's expression.
      neutral: 1.0,
      # Negative interactions can dampen empathy, making it harder to connect emotionally.
      negative: 0.8,
      # During conflict, empathy may be challenged, requiring more effort to maintain understanding.
      conflict: 0.7
    },
    emotional_environment: %{
      # A supportive environment enhances the expression of empathy and encourages openness.
      supportive: 1.3,
      # Tense environments can strain empathic connections, making it harder to relate.
      tense: 0.9,
      # Indifference can diminish the effectiveness of empathy, leading to frustration.
      indifferent: 0.8,
      # Hostile environments greatly reduce empathy's influence, as defensive mechanisms arise.
      hostile: 0.6
    },
    familiarity_level: %{
      # Empathy is strongest with familiar individuals, where deep understanding is possible.
      close: 1.4,
      # Empathy is present but less intense with acquaintances, requiring more effort.
      acquaintance: 1.1,
      # Empathy towards strangers is present but may lack depth and is more cautious.
      stranger: 0.9,
      # With unfamiliar individuals, empathy is limited as trust and understanding are nascent.
      unfamiliar: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :empathy,
    # Reflects a strong baseline intensity of empathy
    base_strength: 70,
    description: """
    Empathy is the trait that allows individuals to deeply understand and connect with the emotions of others.
    It influences behaviors such as active listening, offering help and support, and responding with compassion.
    Those with strong empathy are adept at reading emotional cues and adjusting their responses accordingly.
    """,
    compatible_traits: [
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Emotional.EmotionalIntelligence,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.RationalDetachment,
      PrismaticTraits.Social.Isolation,
      PrismaticTraits.Communicative.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :compassionate_response,
      :relationship_building,
      :emotional_insight,
      :supportive_communication
    ],
    prompt_instructions: """
    Express empathy through genuine emotional connection and understanding.

    Specifically:
    - Use a warm and inviting tone to foster openness
    - Choose words that reflect understanding and care
    - Frame perspectives with a focus on shared experiences
    - Express emotions authentically and empathetically
    - Approach interactions with a supportive and non-judgmental mindset
    """,
    state: [
      emotional_resonance: 0.8,
      compassionate_response: 0.75,
      relationship_building: 0.85,
      emotional_insight: 0.7,
      supportive_communication: 0.9
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Moral.Empathy{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Moral.Empathy.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Moral.Empathy)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathy, boosting emotional resonance and supportive communication.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        supportive_communication: min(1.0, state.supportive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge empathy, reducing emotional resonance and relationship building.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.2),
        relationship_building: max(0.2, state.relationship_building - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments bolster empathy, enhancing compassionate response and emotional insight.
    %__MODULE__{
      state
      | compassionate_response: min(1.0, state.compassionate_response + 0.1),
        emotional_insight: min(1.0, state.emotional_insight + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # Hostile environments suppress empathy, decreasing emotional insight and compassionate response.
    %__MODULE__{
      state
      | emotional_insight: max(0.2, state.emotional_insight - 0.3),
        compassionate_response: max(0.2, state.compassionate_response - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Moral.Empathy.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Moral.Empathy.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    compassionate_response = Map.get(state, :compassionate_response, 0.75)

    """
    Demonstrate empathy by tapping into deep emotional understanding and offering genuine support.

    Specifically:
    - Engage with emotional resonance by being present and attentive
    - Foster compassionate responses by showing sincere concern for others' well-being
    - Use language that reflects empathy and encourages openness
    - Maintain a perspective that values shared human experiences
    - Approach each interaction with kindness and patience
    """
  end
end
