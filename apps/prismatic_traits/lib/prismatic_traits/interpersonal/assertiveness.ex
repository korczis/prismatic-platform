defmodule PrismaticTraits.Interpersonal.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing the ability to express one's thoughts, feelings, and needs openly and honestly while respecting others.

  This trait reflects a tendency toward clear communication, confidence in expressing opinions, and influences directness and effectiveness in interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as supportive feedback, boosts assertiveness, reinforcing confidence in communication.
      positive: 1.2,
      # Baseline, with no significant impact on assertiveness.
      neutral: 1.0,
      # Negative interactions can slightly reduce assertiveness, leading to potential hesitance in expressing opinions.
      negative: 0.8,
      # During conflicts, assertiveness may decrease, requiring careful management to maintain open communication.
      conflict: 0.7
    },
    social_setting: %{
      # Being in a familiar setting enhances assertiveness due to comfort and established rapport.
      familiar: 1.3,
      # Unfamiliar settings can slightly decrease assertiveness as one navigates new social dynamics.
      unfamiliar: 0.9,
      # Hierarchical settings may challenge assertiveness due to perceived power dynamics.
      hierarchical: 0.8,
      # Egalitarian environments support assertiveness by fostering equal participation.
      egalitarian: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :assertiveness,
    # Reflects a strong baseline intensity of assertiveness
    base_strength: 70,
    description: """
    Assertiveness represents the capacity to communicate one's needs and desires clearly and directly while remaining respectful of others.
    This trait influences communication styles by encouraging open dialogue and self-assured expression of thoughts and emotions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Emotional.SelfRegulation
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Passivity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.Indecisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_clarity,
      :decision_making,
      :conflict_resolution,
      :leadership_presence,
      :self_confidence
    ],
    prompt_instructions: """
    To express assertiveness, maintain a confident and respectful tone.

    Specifically:
    - Use clear and direct language to articulate your thoughts
    - Choose words that convey confidence and respect
    - Frame perspectives from a balanced, self-assured viewpoint
    - Express emotions with openness and consideration for others
    - Engage in interactions with a focus on mutual understanding and respect
    """,
    state: [
      communication_clarity: 0.75,
      decision_making: 0.7,
      conflict_resolution: 0.65,
      leadership_presence: 0.8,
      self_confidence: 0.85
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Assertiveness{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Interpersonal.Assertiveness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Assertiveness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances assertiveness by reinforcing self-confidence and communication clarity.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        self_confidence: min(1.0, state.self_confidence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge assertiveness, potentially reducing clarity and confidence.
    %__MODULE__{
      state
      | communication_clarity: max(0.5, state.communication_clarity - 0.2),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions bolster assertiveness by enhancing decision making and leadership presence.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        leadership_presence: min(1.0, state.leadership_presence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High stakes decisions can test assertiveness, impacting decision making and self-confidence.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.15),
        self_confidence: max(0.7, state.self_confidence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Assertiveness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Assertiveness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    communication_clarity = Map.get(state, :communication_clarity, 0.75)
    self_confidence = Map.get(state, :self_confidence, 0.85)

    """
    Express assertiveness by focusing on clarity and confidence.

    Specifically:
    - Ensure your communication is clear and direct, enhancing understanding
    - Maintain a confident demeanor, reinforcing your presence and authority
    - Encourage open dialogue, respecting diverse viewpoints
    - Approach interactions with the intent to resolve conflicts amicably
    - Balance assertiveness with empathy to foster positive engagements
    """
  end
end
