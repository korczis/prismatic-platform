defmodule PrismaticTraits.Interpersonal.Communication do
  @moduledoc """
  Communication trait implementation representing the ability to effectively convey and interpret messages in various interpersonal scenarios.

  This trait reflects a tendency toward adaptability, empathy, and clarity in communication, influencing how individuals express themselves and respond to others in different contexts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance clarity and receptiveness, boosting communication effectiveness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # During negative interactions, communication may become defensive or less open.
      negative: 0.7,
      # In conflict situations, communication can become confrontational or withdrawn, reducing effectiveness.
      conflict: 0.6
    },
    emotional_state: %{
      # A calm emotional state enhances active listening and clarity in expression.
      calm: 1.2,
      # Stress can lead to miscommunication or rushed exchanges.
      stressed: 0.8,
      # Excitement can enhance enthusiasm and engagement in communication.
      excited: 1.1,
      # Indifference may reduce attentiveness and engagement in the communication process.
      indifferent: 0.9
    },
    familiarity_with_audience: %{
      # Familiarity with the audience allows for tailored communication and better understanding.
      familiar: 1.3,
      # Baseline
      semi_familiar: 1.0,
      # Unfamiliarity can lead to misunderstandings or misinterpretations.
      unfamiliar: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :communication,
    # Reflects a strong baseline ability to communicate effectively.
    base_strength: 70,
    description: """
    The communication trait represents the ability to convey thoughts, feelings, and information effectively across diverse interpersonal scenarios. 
    It influences behaviors such as active listening, empathy, adaptability in tone and language, and the capacity to manage and resolve misunderstandings.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :clarity_of_expression,
      :empathy_in_communication,
      :adaptability_to_feedback,
      :conflict_resolution_skills
    ],
    prompt_instructions: """
    Express communication with clarity and adaptability.

    Specifically:
    - Use a warm and engaging tone to foster open dialogue
    - Choose words that are precise yet relatable
    - Frame interactions from a collaborative perspective
    - Express emotions with authenticity and consideration
    - Approach interactions with an intention to understand and be understood
    """,
    state: [
      active_listening: 0.8,
      clarity_of_expression: 0.75,
      empathy_in_communication: 0.85,
      adaptability_to_feedback: 0.7,
      conflict_resolution_skills: 0.65
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Communication{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Interpersonal.Communication.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Communication)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance communication skills by increasing receptiveness and clarity.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can decrease openness and clarity, leading to defensive communication.
    %__MODULE__{
      state
      | active_listening: max(0.3, state.active_listening - 0.2),
        clarity_of_expression: max(0.3, state.clarity_of_expression - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios reduce communication effectiveness by making it harder to maintain empathy and clarity.
    %__MODULE__{
      state
      | empathy_in_communication: max(0.4, state.empathy_in_communication - 0.2),
        conflict_resolution_skills: max(0.3, state.conflict_resolution_skills - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_feedback}) do
    # Constructive feedback enhances adaptability and encourages growth in communication skills.
    %__MODULE__{
      state
      | adaptability_to_feedback: min(1.0, state.adaptability_to_feedback + 0.2),
        clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Communication.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Communication.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.75)

    """
    Emphasize effective communication by focusing on clear expression and active engagement.

    Specifically:
    - Maintain an open and attentive listening stance
    - Use clear and precise language to convey ideas
    - Adapt tone and style based on feedback and audience
    - Express emotions with empathy and understanding
    - Approach interactions with a willingness to adapt and evolve
    """
  end
end
