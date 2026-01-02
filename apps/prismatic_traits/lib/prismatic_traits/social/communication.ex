defmodule PrismaticTraits.Social.Communication do
  @moduledoc """
  Communication trait implementation representing the nuanced dynamics of interpersonal interactions.

  This trait reflects a tendency toward active listening, articulate expression, and adaptive feedback, influencing how individuals engage, interpret, and respond during social exchanges.

  ## Examples

      # Create a communication state for team collaboration
      iex> state = %PrismaticTraits.Social.Communication{
      ...>   verbal_expression: 0.75,
      ...>   non_verbal_cues: 0.8,
      ...>   active_listening: 0.85,
      ...>   emotional_intelligence: 0.9,
      ...>   conflict_resolution: 0.7
      ...> }
      iex> state.verbal_expression
      0.75

      # Receive positive feedback that improves communication confidence
      iex> initial_state = %PrismaticTraits.Social.Communication{verbal_expression: 0.6, non_verbal_cues: 0.7}
      iex> enhanced_state = PrismaticTraits.Social.Communication.handle_event(initial_state, %{type: :positive_feedback})
      iex> enhanced_state.verbal_expression > initial_state.verbal_expression
      true
      iex> enhanced_state.non_verbal_cues > initial_state.non_verbal_cues
      true

      # Handle negative feedback that affects expression confidence
      iex> confident_state = %PrismaticTraits.Social.Communication{verbal_expression: 0.9, non_verbal_cues: 0.8}
      iex> affected_state = PrismaticTraits.Social.Communication.handle_event(confident_state, %{type: :negative_feedback})
      iex> affected_state.verbal_expression < confident_state.verbal_expression
      true

      # Navigate conflict situation that challenges emotional skills
      iex> balanced_state = %PrismaticTraits.Social.Communication{conflict_resolution: 0.8, emotional_intelligence: 0.9}
      iex> challenged_state = PrismaticTraits.Social.Communication.handle_event(balanced_state, %{type: :conflict_situation})
      iex> challenged_state.conflict_resolution < balanced_state.conflict_resolution
      true
      iex> challenged_state.emotional_intelligence < balanced_state.emotional_intelligence
      true

      # Benefit from supportive environment that enhances listening and emotional skills
      iex> baseline_state = %PrismaticTraits.Social.Communication{active_listening: 0.7, emotional_intelligence: 0.8}
      iex> supported_state = PrismaticTraits.Social.Communication.handle_event(baseline_state, %{type: :supportive_environment})
      iex> supported_state.active_listening > baseline_state.active_listening
      true
      iex> supported_state.emotional_intelligence > baseline_state.emotional_intelligence
      true
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances openness and receptivity.
      positive: 1.3,
      # Baseline reflects a balanced engagement without any heightened or diminished response.
      neutral: 1.0,
      # In negative contexts, the trait may retract, reducing expressive clarity.
      negative: 0.7,
      # During conflict, communication may become defensive or restrained.
      conflict: 0.6
    },
    social_setting: %{
      # When in a group, this trait amplifies collaborative dialogue.
      group: 1.2,
      # Baseline reflects a direct, personal communication style.
      one_on_one: 1.0,
      # In public settings, communication may become more formal or guarded.
      public: 0.9,
      # In intimate settings, this trait fosters deep, meaningful exchanges.
      intimate: 1.4
    },
    emotional_tone: %{
      # Empathy greatly enhances the depth and sensitivity of communication.
      empathetic: 1.5,
      # Baseline engagement without emotional charge.
      neutral: 1.0,
      # Hostility significantly dampens communicative clarity and openness.
      hostile: 0.5,
      # Supportive tones promote expressive and constructive interactions.
      supportive: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :communication,
    base_strength: 70,
    description: """
    The Communication trait is characterized by the capacity to effectively convey ideas, emotions, and information. 
    It influences behaviors such as active listening, clear expression, and adaptive responsiveness in various social contexts. 
    Individuals with strong communication traits excel in both verbal and non-verbal exchanges, often exhibiting sensitivity to the nuances of conversation.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :non_verbal_cues,
      :active_listening,
      :emotional_intelligence,
      :conflict_resolution
    ],
    prompt_instructions: """
    Articulate communication by emphasizing clarity and empathy.

    Specifically:
    - Use inclusive and respectful language
    - Choose words that foster understanding and connection
    - Approach discussions from a balanced and open perspective
    - Express emotions with authenticity and tact
    - Engage in dialogues with patience and attentiveness
    """,
    state: [
      verbal_expression: 0.75,
      non_verbal_cues: 0.8,
      active_listening: 0.85,
      emotional_intelligence: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
  def validate_state(%__MODULE__{} = state) do
    case state do
      %{verbal_expression: ve, non_verbal_cues: nvc, active_listening: al, emotional_intelligence: ei, conflict_resolution: cr}
      when is_number(ve) and ve >= 0.0 and ve <= 1.0 and
           is_number(nvc) and nvc >= 0.0 and nvc <= 1.0 and
           is_number(al) and al >= 0.0 and al <= 1.0 and
           is_number(ei) and ei >= 0.0 and ei <= 1.0 and
           is_number(cr) and cr >= 0.0 and cr <= 1.0 ->
        :ok
      _ ->
        {:error, "Invalid communication state: all values must be numbers between 0.0 and 1.0"}
    end
  end

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence in verbal and non-verbal expression, enhancing communication.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        non_verbal_cues: min(1.0, state.non_verbal_cues + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a retreat in expressiveness, affecting both verbal and non-verbal communication.
    %__MODULE__{
      state
      | verbal_expression: max(0.5, state.verbal_expression - 0.15),
        non_verbal_cues: max(0.5, state.non_verbal_cues - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge emotional intelligence and conflict resolution capabilities.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        emotional_intelligence: max(0.6, state.emotional_intelligence - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of communication, promoting expressive and receptive capabilities.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(%__MODULE__{} = state) do
    verbal_expression = Map.get(state, :verbal_expression, 0.75)
    _non_verbal_cues = Map.get(state, :non_verbal_cues, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)
    _emotional_intelligence = Map.get(state, :emotional_intelligence, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Communicate with a focus on clarity and empathy.

    Specifically:
    - Ensure your verbal expression is clear and articulate, reflecting a level of #{verbal_expression * 100}% proficiency
    - Engage actively in conversations, showing a listening capability that is at #{active_listening * 100}%
    - Choose language that reflects understanding and connection
    - Balance your expressions with emotional authenticity and tact
    - Approach interactions with patience and a willingness to understand different perspectives
    """
  end
end
