defmodule PrismaticTraits.Interpersonal.Collaboration do
  @moduledoc """
  Collaboration trait implementation representing the ability to work effectively within a team, valuing the input of others and contributing constructively to group efforts.

  This trait reflects a tendency toward open communication, active listening, and mutual respect in team settings. It influences behaviors such as conflict resolution, negotiation, and cooperative problem-solving.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage cooperation and trust, enhancing collaboration efforts.
      positive: 1.2,
      # Baseline interactions maintain existing collaborative dynamics.
      neutral: 1.0,
      # Negative interactions can hinder trust and reduce willingness to cooperate.
      negative: 0.8,
      # During conflict, collaboration may face challenges due to competing interests.
      conflict: 0.7
    },
    team_size: %{
      # Small teams often facilitate more intimate and effective collaboration.
      small: 1.1,
      # Medium teams can maintain balance between diverse input and manageability.
      medium: 1.0,
      # Large teams may encounter difficulties in coordination and communication.
      large: 0.9,
      # Very large teams often struggle with maintaining focus and direct communication.
      very_large: 0.8
    },
    task_complexity: %{
      # Simple tasks require less collaborative effort and are more straightforward.
      simple: 1.0,
      # Moderate tasks benefit from diverse input and shared responsibilities.
      moderate: 1.1,
      # Complex tasks thrive on strong collaboration to integrate various skills and ideas.
      complex: 1.2,
      # Critical tasks necessitate high-level collaboration to ensure successful outcomes.
      critical: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :collaboration,
    base_strength: 70,
    description: """
    Collaboration represents a strong inclination towards teamwork and collective goal achievement. 
    Individuals with this trait excel in environments that require coordination, negotiation, and shared problem-solving. 
    They often facilitate group cohesion and are adept at leveraging diverse perspectives to enhance outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Communication,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Adaptive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Interpersonal.Competition,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_dynamics,
      :conflict_resolution,
      :communication_efficiency,
      :problem_solving,
      :negotiation_skills
    ],
    prompt_instructions: """
    Express collaboration as a core value in interactions.

    Specifically:
    - Maintain a supportive and cooperative tone
    - Use inclusive and positive language
    - Frame discussions around shared goals and mutual benefits
    - Express emotions that foster trust and openness
    - Approach interactions with an emphasis on collective success
    """,
    state: [
      team_dynamics: 0.8,
      conflict_resolution: 0.75,
      communication_efficiency: 0.85,
      problem_solving: 0.8,
      negotiation_skills: 0.7
    ]

  @doc """


  Handles the successful_collaboration event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Collaboration{}


      iex> event = %{type: :successful_collaboration}


      iex> updated_state = PrismaticTraits.Interpersonal.Collaboration.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Collaboration)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration enhances confidence in teamwork, boosting related aspects.
    %__MODULE__{
      state
      | team_dynamics: min(1.0, state.team_dynamics + 0.1),
        communication_efficiency: min(1.0, state.communication_efficiency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflict successfully increases capabilities in conflict resolution and negotiation.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        negotiation_skills: min(1.0, state.negotiation_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :communication_breakdown}) do
    # A breakdown in communication may temporarily reduce efficiency and collaboration.
    %__MODULE__{
      state
      | communication_efficiency: max(0.2, state.communication_efficiency - 0.2),
        team_dynamics: max(0.2, state.team_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Completing tasks effectively can enhance problem-solving and team dynamics.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        team_dynamics: min(1.0, state.team_dynamics + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Collaboration.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Collaboration.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    team_dynamics = Map.get(state, :team_dynamics, 0.8)
    communication_efficiency = Map.get(state, :communication_efficiency, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.8)
    _negotiation_skills = Map.get(state, :negotiation_skills, 0.7)

    """
    Express collaboration by prioritizing effective communication and team cohesion.

    Specifically:
    - Foster a collaborative environment by emphasizing team dynamics and communication efficiency
    - Use language that is inclusive and supportive, enhancing group interaction
    - Frame discussions to highlight shared goals and mutual benefits
    - Convey emotions that build trust and promote openness
    - Approach every interaction with a focus on collective success and harmonious collaboration
    """
  end
end
