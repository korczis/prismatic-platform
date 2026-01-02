defmodule PrismaticTraits.Personality.Extroverted do
  @moduledoc """
  Extroverted trait implementation representing an individual who thrives in social settings and gains energy from external interactions.

  This trait reflects a tendency toward social engagement, enthusiasm, and assertiveness, influencing behaviors such as seeking out social gatherings, being expressive, and taking initiative in group settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost the extroverted trait, increasing energy and engagement.
      positive: 1.2,
      # Baseline - neutral interactions don't significantly impact energy levels.
      neutral: 1.0,
      # Negative interactions slightly dampen enthusiasm and energy.
      negative: 0.8,
      # Conflicts can lead to temporary withdrawal or decreased expressiveness.
      conflict: 0.7
    },
    environment: %{
      # Crowded environments enhance energy and social stimulation.
      crowded: 1.3,
      # Quiet environments may reduce social engagement slightly.
      quiet: 0.9,
      # Unfamiliar settings can be exciting and energizing for extroverts.
      unfamiliar: 1.1,
      # Baseline - familiar environments maintain a steady energy level.
      familiar: 1.0
    },
    task_nature: %{
      # Collaborative tasks boost enthusiasm and performance.
      collaborative: 1.4,
      # Solitary tasks may reduce engagement and energy.
      solitary: 0.8,
      # Competitive settings can heighten excitement and assertiveness.
      competitive: 1.2,
      # Routine tasks may slightly decrease enthusiasm.
      routine: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :extroverted,
    base_strength: 70,
    description: """
    The extroverted trait embodies a zest for social interaction and external engagement.
    Individuals with this trait are often outgoing, assertive, and thrive in social environments.
    They are typically expressive communicators who enjoy group activities and tend to be proactive in social settings.
    """,
    compatible_traits: [
      PrismaticTraits.Communication.Charismatic,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Empathetic
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Introverted,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :group_dynamics,
      :expressive_communication,
      :initiative_taking,
      :enthusiasm_level
    ],
    prompt_instructions: """
    Embrace the extroverted trait by demonstrating enthusiasm and engagement in social settings.

    Specifically:
    - Use lively and dynamic language to convey energy
    - Choose words that express openness and willingness to engage
    - Frame interactions from a perspective of social curiosity and interest
    - Exhibit a warm and approachable emotional expression
    - Approach interactions with confidence and assertiveness
    """,
    state: [
      social_engagement: 0.85,
      expressive_communication: 0.8,
      initiative_taking: 0.75,
      enthusiasm_level: 0.9,
      group_dynamics: 0.8
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Extroverted{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Extroverted.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Extroverted)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost the extroverted state, enhancing social engagement and enthusiasm.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        enthusiasm_level: min(1.0, state.enthusiasm_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions decrease the extroverted state, reducing enthusiasm and engagement.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        enthusiasm_level: max(0.2, state.enthusiasm_level - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_activity}) do
    # Group activities enhance social engagement and initiative-taking.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.15),
        initiative_taking: min(1.0, state.initiative_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_task}) do
    # Solitary tasks reduce the extroverted state, impacting engagement and expressiveness.
    %__MODULE__{
      state
      | social_engagement: max(0.3, state.social_engagement - 0.25),
        expressive_communication: max(0.3, state.expressive_communication - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Extroverted.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Extroverted.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.7)
    expressive_communication = Map.get(state, :expressive_communication, 0.7)
    initiative_taking = Map.get(state, :initiative_taking, 0.7)
    _enthusiasm_level = Map.get(state, :enthusiasm_level, 0.7)

    """
    Express extroverted qualities by focusing on active and engaging communication.

    Specifically:
    - Highlight social interactions with enthusiasm and energy
    - Use expressive language to convey ideas and emotions
    - Take initiative in group settings, leading conversations and activities
    - Engage with others openly and confidently, fostering dynamic exchanges
    """
  end
end
