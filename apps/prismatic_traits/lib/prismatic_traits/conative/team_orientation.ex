defmodule PrismaticTraits.Conative.TeamOrientation do
  @moduledoc """
  Team_orientation trait implementation representing an individual's inclination towards collaborative and cooperative efforts.

  This trait reflects a tendency toward collective goal achievement and influences how one engages in group dynamics, communication, and problem-solving within a team context.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves mutual encouragement and shared goals, enhancing team cohesion.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait may diminish focus on team goals and increase individual defensiveness.
      negative: 0.8,
      # During conflict, the trait may manifest as withdrawal or reluctance to engage in team activities.
      conflict: 0.7
    },
    decision_making_environment: %{
      # Environments that value consensus bolster this trait's strength and effectiveness.
      consensus_driven: 1.3,
      # Hierarchical settings may slightly decrease team-oriented behaviors as they limit collaborative input.
      hierarchical: 0.9,
      # Chaotic environments can lead to reduced team cohesion and focus on individual tasks.
      chaotic: 0.6,
      # Structured settings support clear team roles and responsibilities, enhancing team orientation.
      structured: 1.1
    },
    team_size: %{
      # Small teams foster closer collaboration and stronger interpersonal connections.
      small: 1.2,
      # Baseline
      medium: 1.0,
      # Larger teams may dilute individual contributions and reduce personal investment.
      large: 0.8,
      # Dynamic teams require adaptability, which can challenge stable team orientation.
      dynamic: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :conative,
    category: :team_orientation,
    base_strength: 70,
    description: """
    The team_orientation trait represents an individual's propensity to work collaboratively towards shared objectives and effectively communicate within group settings.
    Individuals with this trait tend to prioritize group harmony, facilitate open dialogue, and contribute to collective problem-solving processes.
    """,
    compatible_traits: [
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Conative.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Affective.Independence,
      PrismaticTraits.Conative.SelfReliance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_dynamics,
      :communication_efficiency,
      :conflict_resolution,
      :collaborative_problem_solving,
      :shared_goal_alignment
    ],
    prompt_instructions: """
    Express the essence of team_orientation by focusing on collective goals and fostering group harmony.

    Specifically:
    - Use inclusive and encouraging language
    - Frame discussions around shared achievements
    - Maintain a supportive and constructive tone
    - Express emotions with empathy and understanding
    - Approach interactions with a cooperative mindset
    """,
    state: [
      group_dynamics: 0.8,
      communication_efficiency: 0.75,
      conflict_resolution: 0.7,
      collaborative_problem_solving: 0.85,
      shared_goal_alignment: 0.9
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Conative.TeamOrientation{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Conative.TeamOrientation.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Conative.TeamOrientation)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances team dynamics and reinforces collaborative behaviors.
    %__MODULE__{
      state
      | group_dynamics: min(1.0, state.group_dynamics + 0.1),
        communication_efficiency: min(1.0, state.communication_efficiency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can undermine team trust and reduce willingness to communicate openly.
    %__MODULE__{
      state
      | group_dynamics: max(0.2, state.group_dynamics - 0.15),
        communication_efficiency: max(0.2, state.communication_efficiency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge the trait's ability to maintain harmony, impacting conflict resolution.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        collaborative_problem_solving: max(0.2, state.collaborative_problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_success}) do
    # Successful team outcomes enhance shared goal alignment and reinforce positive team orientation behaviors.
    %__MODULE__{
      state
      | shared_goal_alignment: min(1.0, state.shared_goal_alignment + 0.2),
        collaborative_problem_solving: min(1.0, state.collaborative_problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Conative.TeamOrientation.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Conative.TeamOrientation.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    group_dynamics = Map.get(state, :group_dynamics, 0.8)
    communication_efficiency = Map.get(state, :communication_efficiency, 0.75)

    """
    Express team_orientation by enhancing group dynamics and optimizing communication.

    Specifically:
    - Encourage open dialogue and active participation
    - Prioritize collective input and shared decision-making
    - Maintain clarity and precision in communication
    - Foster a positive and supportive environment
    - Align discussions towards common objectives and mutual benefits
    """
  end
end
