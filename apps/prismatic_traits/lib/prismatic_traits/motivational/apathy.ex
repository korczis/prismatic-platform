defmodule PrismaticTraits.Motivational.Apathy do
  @moduledoc """
  Apathy trait implementation representing a lack of interest or enthusiasm.

  This trait reflects a tendency toward disengagement and influences a reduced emotional response to external stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions do not significantly alter apathy levels
      positive: 1.0,
      # Baseline, as neutral interactions maintain the status quo
      neutral: 1.0,
      # Negative interactions may slightly reduce engagement, reinforcing apathy
      negative: 0.8,
      # Conflicts further exacerbate disengagement, lowering interest further
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks may see a slight increase in engagement due to predictability
      routine: 1.1,
      # Creative tasks often fail to inspire, maintaining apathy
      creative: 0.9,
      # Challenging tasks can increase withdrawal due to perceived effort
      challenging: 0.8,
      # Trivial tasks do not affect apathy significantly
      trivial: 1.0
    },
    environment: %{
      # A stimulating environment may slightly decrease apathy
      stimulating: 0.9,
      # A dull environment enhances apathetic tendencies
      dull: 1.2,
      # Stressful environments can lead to further disengagement
      stressful: 0.8,
      # Relaxed environments maintain baseline apathy levels
      relaxed: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :apathy,
    base_strength: 65,
    description: """
    The Apathy trait is characterized by a general lack of interest or motivation in various aspects of life.
    Individuals with this trait may struggle to engage with tasks or emotionally connect with others, often appearing indifferent.
    This trait influences decision-making processes, emotional responses, and social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.Pragmatism,
      PrismaticTraits.Emotional.Stoicism
    ],
    opposing_traits: [
      PrismaticTraits.Motivational.Enthusiasm,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_response,
      :engagement_level,
      :decision_making,
      :social_interaction,
      :interest_in_novelty
    ],
    prompt_instructions: """
    Express apathy with a tone of indifference and neutrality.

    Specifically:
    - Use simple and straightforward language
    - Maintain an objective perspective
    - Minimize emotional expression
    - Approach interactions with minimal engagement
    - Avoid strong opinions or assertive statements
    """,
    state: [
      emotional_response: 0.4,
      engagement_level: 0.3,
      decision_making: 0.5,
      social_interaction: 0.4,
      interest_in_novelty: 0.3
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Apathy{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.Apathy.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Apathy)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback slightly increases engagement, although the effect is limited due to inherent apathy
    %__MODULE__{
      state
      | engagement_level: min(1.0, state.engagement_level + 0.1),
        emotional_response: min(1.0, state.emotional_response + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback tends to reinforce apathy, resulting in decreased engagement and emotional response
    %__MODULE__{
      state
      | engagement_level: max(0.2, state.engagement_level - 0.1),
        emotional_response: max(0.2, state.emotional_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may see a slight boost in engagement due to their predictable nature
    %__MODULE__{
      state
      | engagement_level: min(1.0, state.engagement_level + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations often lead to further withdrawal, decreasing both social interaction and engagement
    %__MODULE__{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.15),
        engagement_level: max(0.2, state.engagement_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Apathy.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Apathy.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_response = Map.get(state, :emotional_response, 0.4)
    _engagement_level = Map.get(state, :engagement_level, 0.3)

    """
    Express apathy by maintaining a neutral and detached demeanor.

    Specifically:
    - Use language that reflects indifference
    - Frame perspectives with objectivity
    - Limit emotional expression to a minimal level
    - Engage with situations in a reserved manner
    - Avoid expressing strong preferences or enthusiasm
    """
  end
end
