defmodule PrismaticTraits.Personality.Extroversion do
  @moduledoc """
  Extroversion trait implementation representing a pronounced inclination towards social interaction and external stimulation.

  This trait reflects a tendency towards sociability, assertiveness, and enthusiasm, influencing behaviors such as engaging in group activities, taking initiative in conversations, and seeking social recognition.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions energize and increase engagement
      positive: 1.3,
      # Baseline, maintains current state
      neutral: 1.0,
      # Negative interactions might decrease enthusiasm
      negative: 0.7,
      # Conflict situations can significantly decrease motivation and engagement
      conflict: 0.6
    },
    environment: %{
      # Stimulating environments enhance social activity
      stimulating: 1.4,
      # Neutral effect in ordinary settings
      mundane: 1.0,
      # Isolation can reduce extroverted behaviors
      isolating: 0.6,
      # Competitive environments can increase assertiveness
      competitive: 1.2
    },
    task_type: %{
      # Collaboration boosts extroverted tendencies
      collaborative: 1.5,
      # Solitary tasks may diminish extroversion
      solitary: 0.6,
      # Dynamic tasks increase engagement and enthusiasm
      dynamic: 1.3,
      # Repetitive tasks might lower energy and enthusiasm
      repetitive: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :extroversion,
    # Reflects a strong baseline intensity for extroversion
    base_strength: 75,
    description: """
    Extroversion represents a robust affinity for social engagement and external activities.
    It influences behaviors such as initiating conversations, thriving in group settings, and actively participating in dynamic environments.
    This trait often leads to expressive communication styles and a preference for vibrant, active surroundings.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Openness,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Introversion,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :initiative,
      :enthusiasm,
      :communication_style,
      :group_dynamics,
      :assertiveness
    ],
    prompt_instructions: """
    Express extroversion by emphasizing active social engagement and enthusiastic interaction.

    Specifically:
    - Use a lively and engaging tone
    - Choose words that convey energy and enthusiasm
    - Frame interactions from a collaborative and inclusive perspective
    - Express emotions openly and vividly
    - Approach interactions with a focus on building connections and sharing experiences
    """,
    state: [
      social_engagement: 0.8,
      initiative: 0.7,
      enthusiasm: 0.9,
      communication_style: 0.75,
      assertiveness: 0.85
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Extroversion{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Extroversion.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Extroversion)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance extroverted traits, boosting engagement and enthusiasm
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.15),
        enthusiasm: min(1.0, state.enthusiasm + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease enthusiasm and social engagement
    %__MODULE__{
      state
      | enthusiasm: max(0.2, state.enthusiasm - 0.2),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_activity}) do
    # Group activities typically increase social engagement and initiative
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.2),
        initiative: min(1.0, state.initiative + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_task}) do
    # Solitary tasks can reduce extroversion-related aspects like social engagement
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.15),
        initiative: max(0.2, state.initiative - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Extroversion.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Extroversion.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.8)
    enthusiasm = Map.get(state, :enthusiasm, 0.9)
    initiative = Map.get(state, :initiative, 0.7)

    """
    Express extroversion by focusing on lively and engaging communication.

    Specifically:
    - Use an energetic tone to convey the excitement of social interaction
    - Highlight collaborative efforts and shared experiences
    - Frame discussions in a way that encourages participation and openness
    - Express emotions with vivid and descriptive language
    - Encourage connections by emphasizing common goals and interests
    """
  end
end
