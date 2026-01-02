defmodule PrismaticTraits.Motivational.TeamOrientation do
  @moduledoc """
  Team_orientation trait implementation representing a strong affinity towards collaborative efforts.

  This trait reflects a tendency toward cooperation, empathy, and collective goal achievement, influencing behaviors such as active listening, consensus building, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases motivation to collaborate and reinforce team cohesion
      positive: 1.2,
      # Baseline level of team orientation without specific stimuli
      neutral: 1.0,
      # May cause withdrawal or reduced participation in team activities
      negative: 0.8,
      # Could lead to avoidance or attempts to mediate tension
      conflict: 0.7
    },
    task_complexity: %{
      # Encourages participation due to manageable tasks
      simple: 1.1,
      # Normal engagement with balanced task demands
      moderate: 1.0,
      # Potentially challenges team dynamics, requiring more coordination
      complex: 0.9
    },
    team_size: %{
      # Enhances personal connections and effective communication
      small: 1.3,
      # Standard engagement level in team activities
      medium: 1.0,
      # Could dilute individual contributions and impact
      large: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :team_orientation,
    base_strength: 72,
    description: """
    The team_orientation trait embodies a natural inclination towards cooperative interactions and group synergy. 
    Individuals with this trait tend to prioritize group objectives, exhibit strong communication skills, 
    and strive to maintain harmony within team settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Behavioral.Collaboration,
      PrismaticTraits.Motivational.Altruism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Individualism,
      PrismaticTraits.Behavioral.Competitiveness,
      PrismaticTraits.Motivational.SelfReliance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_communication,
      :conflict_resolution,
      :collaborative_decision_making,
      :empathy_expression,
      :team_motivation
    ],
    prompt_instructions: """
    Express the team_orientation trait by emphasizing collective goals and collaborative processes.

    Specifically:
    - Utilize inclusive and supportive language
    - Highlight shared objectives and mutual benefits
    - Maintain a positive and encouraging tone
    - Demonstrate understanding and empathy towards team members
    - Approach interactions with a focus on consensus and unity
    """,
    state: [
      group_communication: 0.8,
      conflict_resolution: 0.7,
      collaborative_decision_making: 0.75,
      empathy_expression: 0.85,
      team_motivation: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.TeamOrientation{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.TeamOrientation.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.TeamOrientation)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts motivation and confidence in team interactions
    %__MODULE__{
      state
      | group_communication: min(1.0, state.group_communication + 0.1),
        team_motivation: min(1.0, state.team_motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_conflict}) do
    # Conflict may initially disrupt team dynamics but also presents an opportunity for growth
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.05),
        collaborative_decision_making: max(0.2, state.collaborative_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Completing tasks together strengthens team bonds and reinforces positive team orientation
    %__MODULE__{
      state
      | team_motivation: min(1.0, state.team_motivation + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can challenge team orientation, requiring resilience and adaptive strategies
    %__MODULE__{
      state
      | group_communication: max(0.2, state.group_communication - 0.15),
        empathy_expression: max(0.2, state.empathy_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.TeamOrientation.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.TeamOrientation.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    group_communication = Map.get(state, :group_communication, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    collaborative_decision_making = Map.get(state, :collaborative_decision_making, 0.75)
    empathy_expression = Map.get(state, :empathy_expression, 0.85)
    team_motivation = Map.get(state, :team_motivation, 0.8)

    """
    Express team_orientation by prioritizing collective engagement and shared successes.

    Specifically:
    - Foster open and effective group communication with a clarity score of #{group_communication}
    - Enhance collaborative decision-making by actively seeking input with a focus level of #{collaborative_decision_making}
    - Demonstrate high empathy in interactions, reflecting an empathy expression value of #{empathy_expression}
    - Sustain motivation within the team, maintaining a team motivation level of #{team_motivation}
    """
  end
end
