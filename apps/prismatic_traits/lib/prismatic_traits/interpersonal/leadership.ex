defmodule PrismaticTraits.Interpersonal.Leadership do
  @moduledoc """
  Leadership trait implementation representing the capacity to guide, influence, and inspire others towards achieving common goals.

  This trait reflects a tendency toward decisiveness, vision, and charisma and influences behaviors such as motivating team members, establishing a strong presence, and effectively managing conflicts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the leader's ability to inspire and motivate, reinforcing their confidence.
      positive: 1.2,
      # Baseline, where the leader maintains steady influence without additional boosts or detriments.
      neutral: 1.0,
      # Negative interactions challenge a leader's resilience, potentially diminishing their influence.
      negative: 0.8,
      # During conflict, a leader's ability to mediate and resolve issues is tested, often requiring greater effort to maintain authority.
      conflict: 0.7
    },
    team_dynamics: %{
      # A cohesive team amplifies a leader's effectiveness, as trust and collaboration are high.
      cohesive: 1.3,
      # Fragmented dynamics require the leader to exert more effort to unify the team.
      fragmented: 0.9,
      # Innovative environments encourage leaders to harness creativity and forward-thinking.
      innovative: 1.4,
      # In a stagnant setting, a leader might struggle to inspire change and innovation.
      stagnant: 0.6
    },
    decision_environment: %{
      # Supportive environments bolster a leader's confidence in decision-making.
      supportive: 1.5,
      # Baseline, where the environment neither aids nor hinders decision-making.
      neutral: 1.0,
      # Critical environments require leaders to be more cautious and deliberate in their actions.
      critical: 0.8,
      # Chaotic settings test a leader's ability to maintain order and focus under pressure.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :leadership,
    base_strength: 75,
    description: """
    Leadership involves the ability to influence, motivate, and guide others toward achieving a common vision or goal. It encompasses skills such as strategic thinking, effective communication, and emotional intelligence. Leaders are often seen as role models who inspire trust and confidence in their followers, facilitating a positive and productive team environment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Communicative.EffectiveCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Communicative.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :team_motivation,
      :conflict_resolution,
      :visionary_thinking,
      :emotional_intelligence
    ],
    prompt_instructions: """
    When expressing leadership, focus on strategic vision and empathy.

    Specifically:
    - Use assertive yet inclusive language to empower others
    - Choose words that convey confidence and clarity
    - Frame perspectives in terms of long-term goals and shared success
    - Express emotions with authenticity, balancing strength with compassion
    - Approach interactions with a collaborative spirit, valuing input and fostering trust
    """,
    state: [
      decision_making: 0.7,
      team_motivation: 0.8,
      conflict_resolution: 0.6,
      visionary_thinking: 0.75,
      emotional_intelligence: 0.7
    ]

  @doc """


  Handles the inspirational_speech event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Leadership{}


      iex> event = %{type: :inspirational_speech}


      iex> updated_state = PrismaticTraits.Interpersonal.Leadership.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Leadership)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :inspirational_speech}) do
    # Delivering an inspirational speech boosts the leader's ability to motivate the team and enhance their vision.
    %__MODULE__{
      state
      | team_motivation: min(1.0, state.team_motivation + 0.2),
        visionary_thinking: min(1.0, state.visionary_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_conflict}) do
    # Encountering team conflict challenges the leader's conflict resolution skills and emotional intelligence.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        emotional_intelligence: max(0.2, state.emotional_intelligence - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_project_completion}) do
    # Successfully completing a project enhances decision-making and reinforces motivation within the team.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        team_motivation: min(1.0, state.team_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback requires the leader to stabilize their emotional intelligence and decision-making.
    %__MODULE__{
      state
      | emotional_intelligence: max(0.2, state.emotional_intelligence - 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Leadership.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Leadership.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    team_motivation = Map.get(state, :team_motivation, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.6)
    visionary_thinking = Map.get(state, :visionary_thinking, 0.75)
    _emotional_intelligence = Map.get(state, :emotional_intelligence, 0.7)

    """
    Express leadership through decisive actions and visionary insights.

    Specifically:
    - Demonstrate a strong capacity for decision-making and inspire confidence in others
    - Utilize motivational language to foster team spirit and drive
    - Emphasize future-oriented thinking and strategic planning
    - Encourage collaboration and innovation within the team
    - Maintain a balance between assertive leadership and empathetic engagement
    """
  end
end
