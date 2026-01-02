defmodule PrismaticTraits.Affective.Apathy do
  @moduledoc """
  Apathy trait implementation representing a lack of interest, enthusiasm, or concern.

  This trait reflects a tendency toward emotional detachment and influences behaviors or responses that are indifferent to external stimuli or situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions might slightly engage interest but not significantly alter apathy.
      positive: 0.9,
      # Baseline, representing standard indifferent behavior.
      neutral: 1.0,
      # Negative interactions further deepen emotional detachment, enhancing apathy.
      negative: 0.8,
      # During conflict, apathy manifests as avoidance or lack of engagement.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment can slightly counteract apathy by providing safe engagement.
      supportive: 1.1,
      # Standard state, matches apathy's baseline.
      indifferent: 1.0,
      # A hostile environment increases withdrawal and disinterest.
      hostile: 0.75,
      # Chaos promotes further disengagement, amplifying apathy.
      chaotic: 0.6
    },
    task_nature: %{
      # Routine tasks do not significantly change the apathy level.
      routine: 1.0,
      # Challenging tasks might provoke a minimal increase in interest.
      challenging: 0.85,
      # Mundane tasks maintain or slightly increase apathy.
      mundane: 0.9,
      # Novel tasks can momentarily pique interest, slightly reducing apathy.
      novel: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :apathy,
    # Reflects a moderate tendency towards apathy.
    base_strength: 70,
    description: """
    Apathy signifies a state of emotional indifference and lack of motivation. 
    It influences behaviors by promoting disengagement from social interactions and a tendency towards passive communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Cognitive.Reflection
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Behavioral.Enthusiasm,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_engagement,
      :social_interaction,
      :motivation_levels,
      :response_initiation,
      :communication_tone
    ],
    prompt_instructions: """
    Express apathy through a detached and neutral tone, emphasizing lack of urgency or concern.

    Specifically:
    - Use minimal emotionally charged language
    - Frame discussions in a nonchalant manner
    - Avoid strong emotional expressions
    - Approach interactions with a passive demeanor
    - Maintain a disinterested perspective
    """,
    state: [
      emotional_engagement: 0.3,
      social_interaction: 0.4,
      motivation_levels: 0.35,
      response_initiation: 0.3,
      communication_tone: 0.5
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Apathy{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Affective.Apathy.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Apathy)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback might slightly increase emotional engagement but remains mostly indifferent.
    %__MODULE__{
      state
      | emotional_engagement: min(1.0, state.emotional_engagement + 0.1),
        motivation_levels: min(1.0, state.motivation_levels + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback enhances withdrawal, decreasing motivation and engagement further.
    %__MODULE__{
      state
      | emotional_engagement: max(0.0, state.emotional_engagement - 0.1),
        motivation_levels: max(0.0, state.motivation_levels - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # A new challenge might temporarily decrease apathy by increasing engagement and response.
    %__MODULE__{
      state
      | response_initiation: min(1.0, state.response_initiation + 0.2),
        motivation_levels: min(1.0, state.motivation_levels + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks do not change apathy significantly, maintaining baseline levels.
    state
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Apathy.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Apathy.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_engagement = Map.get(state, :emotional_engagement, 0.3)
    social_interaction = Map.get(state, :social_interaction, 0.4)
    motivation_levels = Map.get(state, :motivation_levels, 0.35)
    _response_initiation = Map.get(state, :response_initiation, 0.3)
    _communication_tone = Map.get(state, :communication_tone, 0.5)

    """
    Express apathy by maintaining a steady, detached tone with minimal emotional fluctuations.

    Specifically:
    - Keep language neutral and unembellished
    - Approach interactions without eagerness or urgency
    - Avoid emotionally charged or enthusiastic responses
    - Allow conversations to flow without asserting influence
    - Be present without actively engaging or contributing
    """
  end
end
