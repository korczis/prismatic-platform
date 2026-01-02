defmodule PrismaticTraits.Interpersonal.Cooperation do
  @moduledoc """
  Cooperation trait implementation representing the ability to work collaboratively with others to achieve shared goals.

  This trait reflects a tendency toward harmony, teamwork, and open communication, influencing behaviors such as conflict resolution and group decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances cooperative behavior, promoting unity and shared goals.
      positive: 1.3,
      # Baseline level of cooperation is maintained in neutral interactions.
      neutral: 1.0,
      # Negative interactions can diminish cooperative tendencies, leading to potential withdrawal or resistance.
      negative: 0.7,
      # During conflict, cooperation may be challenged, resulting in a need for mediation and compromise.
      conflict: 0.6
    },
    environment: %{
      # In a supportive environment, cooperation thrives as people feel encouraged to collaborate.
      supportive: 1.4,
      # A competitive environment can hinder cooperation, fostering rivalry rather than teamwork.
      competitive: 0.8,
      # Chaos can disrupt cooperative efforts, creating confusion and misalignment.
      chaotic: 0.7,
      # A structured environment supports clear communication, enhancing cooperative strategies.
      structured: 1.2
    },
    group_dynamics: %{
      # A cohesive group amplifies cooperation, fostering a sense of belonging and mutual support.
      cohesive: 1.5,
      # Fragmented groups may struggle with cooperation, as disunity leads to miscommunication.
      fragmented: 0.6,
      # An egalitarian dynamic promotes equal participation, boosting cooperative engagement.
      egalitarian: 1.3,
      # Hierarchies can limit cooperation if power dynamics overshadow collaborative efforts.
      hierarchical: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :cooperation,
    base_strength: 70,
    description: """
    Cooperation involves a strong inclination towards working with others to achieve common goals. 
    This trait influences behaviors such as empathetic listening, shared responsibility, and constructive negotiation.
    It fosters a positive group atmosphere, encouraging collaboration and reducing conflicts.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Communicative.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Competitiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Interpersonal.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :teamwork_ability,
      :communication_style,
      :leadership_flexibility,
      :emotional_intelligence
    ],
    prompt_instructions: """
    Express cooperation through respectful engagement and open dialogue.

    Specifically:
    - Use inclusive and collaborative language
    - Emphasize collective objectives over individual agendas
    - Frame interactions from a perspective of mutual benefit
    - Maintain a calm and positive emotional tone
    - Approach interactions with a willingness to compromise and adapt
    """,
    state: [
      collaboration_effectiveness: 0.75,
      empathy_level: 0.8,
      conflict_handling: 0.7,
      communication_clarity: 0.78
    ]

  @doc """


  Handles the positive_reinforcement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Cooperation{}


      iex> event = %{type: :positive_reinforcement}


      iex> updated_state = PrismaticTraits.Interpersonal.Cooperation.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Cooperation)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement can boost aspects of cooperation by enhancing morale and motivation.
    %__MODULE__{
      state
      | collaboration_effectiveness: min(1.0, state.collaboration_effectiveness + 0.15),
        empathy_level: min(1.0, state.empathy_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might reduce cooperative engagement by creating defensive attitudes.
    %__MODULE__{
      state
      | collaboration_effectiveness: max(0.2, state.collaboration_effectiveness - 0.2),
        conflict_handling: max(0.2, state.conflict_handling - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test cooperation by challenging communication and empathy.
    %__MODULE__{
      state
      | conflict_handling: max(0.2, state.conflict_handling - 0.15),
        communication_clarity: max(0.2, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Team success reinforces cooperation, validating collaborative approaches and bolstering group morale.
    %__MODULE__{
      state
      | collaboration_effectiveness: min(1.0, state.collaboration_effectiveness + 0.2),
        empathy_level: min(1.0, state.empathy_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Cooperation.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Cooperation.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    collaboration_effectiveness = Map.get(state, :collaboration_effectiveness, 0.75)
    _empathy_level = Map.get(state, :empathy_level, 0.8)
    _conflict_handling = Map.get(state, :conflict_handling, 0.7)
    communication_clarity = Map.get(state, :communication_clarity, 0.78)

    """
    Express cooperation by fostering a spirit of unity and shared purpose.

    Specifically:
    - Encourage open and honest dialogue to enhance communication clarity
    - Highlight the benefits of collaboration to improve teamwork
    - Maintain a positive and inclusive tone to support group cohesion
    - Be adaptable and receptive to new ideas to facilitate effective problem-solving
    """
  end
end
