defmodule PrismaticTraits.Affective.AngerExpression do
  @moduledoc """
  Anger expression trait implementation representing the outward manifestation of anger.

  This trait reflects a tendency toward heightened emotional arousal and influences verbal and non-verbal responses in interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can soothe and help regulate the expression of anger.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may exacerbate anger expression, leading to more intense responses.
      negative: 0.8,
      # During conflict, this trait may result in heightened defensiveness and assertiveness.
      conflict: 0.7
    },
    situational_pressure: %{
      # High situational pressure can lead to explosive expressions of anger.
      high: 0.6,
      # Moderate pressure might see a controlled but firm anger expression.
      moderate: 0.9,
      # Low pressure allows for better regulation and expression of anger.
      low: 1.1
    },
    social_familiarity: %{
      # Familiar settings can make anger expression more open and direct.
      familiar: 1.3,
      # In unfamiliar settings, anger expression may be more restrained.
      unfamiliar: 0.9,
      # In public, there might be a conscious effort to minimize anger expression.
      public: 0.8,
      # In private, anger can be more freely expressed.
      private: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :anger_expression,
    # Reflecting a strong baseline intensity for anger expression
    base_strength: 70,
    description: """
    The Anger Expression trait represents how an individual exhibits anger through various expressive channels.
    It influences behaviors like assertiveness, verbal intensity, and physical gestures, often affecting interpersonal dynamics and communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Interpersonal.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RationalDetachment,
      PrismaticTraits.Affective.Calmness,
      PrismaticTraits.Interpersonal.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_intensity,
      :non_verbal_cues,
      :conflict_resolution,
      :emotional_regulation,
      :assertiveness
    ],
    prompt_instructions: """
    Express anger through deliberate and controlled means to maintain constructive outcomes.

    Specifically:
    - Utilize assertive language without resorting to insults
    - Choose words that emphasize feelings without escalating tension
    - Frame perspectives to encourage understanding and resolution
    - Express emotions with clarity, avoiding explosive outbursts
    - Approach interactions with an aim to harmonize differing viewpoints
    """,
    state: [
      verbal_intensity: 0.8,
      emotional_arousal: 0.7,
      non_verbal_cues: 0.5,
      conflict_engagement: 0.6,
      emotional_regulation: 0.4
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.AngerExpression{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.AngerExpression.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.AngerExpression)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # A positive interaction can help reduce the intensity of anger expression, promoting a calm demeanor.
    %__MODULE__{
      state
      | verbal_intensity: max(0.5, state.verbal_intensity - 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # A negative interaction tends to heighten verbal intensity and lower emotional regulation.
    %__MODULE__{
      state
      | verbal_intensity: min(1.0, state.verbal_intensity + 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can increase emotional arousal and engagement in the conflict.
    %__MODULE__{
      state
      | emotional_arousal: min(1.0, state.emotional_arousal + 0.3),
        conflict_engagement: min(1.0, state.conflict_engagement + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment can help in reducing emotional arousal and improving emotional regulation.
    %__MODULE__{
      state
      | emotional_arousal: max(0.4, state.emotional_arousal - 0.2),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.3)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.AngerExpression.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.AngerExpression.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    verbal_intensity = Map.get(state, :verbal_intensity, 0.8)
    emotional_arousal = Map.get(state, :emotional_arousal, 0.7)
    conflict_engagement = Map.get(state, :conflict_engagement, 0.6)

    """
    Express anger expression by managing verbal intensity and emotional arousal carefully.

    Specifically:
    - Maintain a moderate tone in speech to prevent escalation
    - Use assertive yet non-aggressive language to convey points
    - Recognize emotional arousal and take steps to soothe it
    - Engage in conflict with a focus on resolution rather than escalation
    - Strive to balance emotional expression with logical discourse
    """
  end
end
