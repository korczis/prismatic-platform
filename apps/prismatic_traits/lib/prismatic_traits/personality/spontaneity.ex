defmodule PrismaticTraits.Personality.Spontaneity do
  @moduledoc """
  Spontaneity trait implementation representing the inclination towards impulsive and unpredictable behaviors.

  This trait reflects a tendency toward acting on impulse and influences decision-making processes, adaptability, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages spontaneous actions by providing a supportive and receptive environment.
      positive: 1.3,
      # In a neutral interaction, spontaneity is maintained at baseline without external influence.
      neutral: 1.0,
      # Negative interactions can suppress spontaneity due to possible fear of judgment or rejection.
      negative: 0.7,
      # During conflict, spontaneity might decrease due to the need for caution and reflection.
      conflict: 0.6
    },
    environment: %{
      # A stimulating environment can enhance spontaneous behaviors by providing new and exciting stimuli.
      stimulating: 1.4,
      # Routine environments may slightly reduce spontaneity, as predictability does not encourage impulsive actions.
      routine: 0.9,
      # In chaotic settings, spontaneity might increase as individuals react to the high energy and unpredictability.
      chaotic: 1.1,
      # Restrictive environments significantly suppress spontaneity due to limitations on freedom and expression.
      restrictive: 0.5
    },
    mood: %{
      # Happiness boosts spontaneity as positive emotions encourage risk-taking and explorative behavior.
      happy: 1.5,
      # Stress tends to decrease spontaneous actions due to heightened anxiety and caution.
      stressed: 0.8,
      # A relaxed mood supports spontaneity as individuals feel safe to express themselves freely.
      relaxed: 1.2,
      # Anxiety diminishes spontaneity as it often leads to overthinking and hesitation.
      anxious: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :spontaneity,
    # Reflects a strong baseline intensity for spontaneous tendencies
    base_strength: 70,
    description: """
    Spontaneity represents an inclination towards impulsiveness and unpredictability in behavior and decision-making.
    Individuals high in spontaneity often exhibit flexibility, quick adaptability, and a preference for novel experiences.
    This trait influences how one communicates, makes decisions, and interacts socially, often leading to vibrant and dynamic exchanges.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Adventurousness,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Cautiousness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Restraint,
      PrismaticTraits.Social.Inhibition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :social_engagement,
      :adaptability,
      :risk_taking,
      :creative_expression
    ],
    prompt_instructions: """
    Express spontaneity through vibrant and dynamic interactions.

    Specifically:
    - Use energetic and lively language to convey ideas
    - Embrace unconventional perspectives and open-mindedness
    - Display enthusiasm and readiness for new experiences
    - Respond with flexibility and adaptability to changing situations
    - Foster a sense of excitement and unpredictability in communication
    """,
    state: [
      impulsivity: 0.7,
      adaptability: 0.8,
      risk_taking: 0.6,
      creative_expression: 0.75,
      social_engagement: 0.7
    ]

  @doc """


  Handles the positive_stimulus event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Spontaneity{}


      iex> event = %{type: :positive_stimulus}


      iex> updated_state = PrismaticTraits.Personality.Spontaneity.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Spontaneity)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_stimulus}) do
    # A positive stimulus enhances spontaneous actions by creating an encouraging environment.
    %__MODULE__{
      state
      | impulsivity: min(1.0, state.impulsivity + 0.2),
        social_engagement: min(1.0, state.social_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to a decrease in spontaneity as individuals become more cautious.
    %__MODULE__{
      state
      | impulsivity: max(0.2, state.impulsivity - 0.15),
        risk_taking: max(0.2, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_environment}) do
    # A routine environment slightly suppresses spontaneity due to its predictable nature.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.1),
        creative_expression: max(0.2, state.creative_expression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can reduce spontaneity as it often requires careful thinking and resolution strategies.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        impulsivity: max(0.2, state.impulsivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Spontaneity.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Spontaneity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    impulsivity = Map.get(state, :impulsivity, 0.7)
    social_engagement = Map.get(state, :social_engagement, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.6)
    _creative_expression = Map.get(state, :creative_expression, 0.75)

    """
    Express spontaneity by leaning into impulsive and engaging behavior.

    Specifically:
    - Allow impulsivity to guide your actions for genuine and unfiltered responses
    - Enhance engagement by interacting dynamically with your environment
    - Maintain a lively and enthusiastic tone to foster excitement
    - Be open to unexpected turns and embrace them with positivity
    - Keep interactions fresh and unpredictable, energizing those around you
    """
  end
end
