defmodule PrismaticTraits.Social.Collaboration do
  @moduledoc """
  Collaboration trait implementation representing a strong inclination towards teamwork and collective effort.

  This trait reflects a tendency toward cooperative engagement and influences behaviors such as group problem-solving, open communication, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves mutual support and encouragement, enhancing collaboration.
      positive: 1.3,
      # Baseline, where collaboration is neither hindered nor enhanced.
      neutral: 1.0,
      # Negative interactions may introduce stress, reducing the effectiveness of collaboration.
      negative: 0.7,
      # During conflict, collaboration may face challenges due to differing opinions or tension.
      conflict: 0.6
    },
    group_size: %{
      # Small groups can facilitate close collaboration and effective communication.
      small: 1.1,
      # Medium-sized groups maintain a balance, offering diverse ideas without overwhelming complexity.
      medium: 1.0,
      # Large groups may dilute individual contributions, challenging effective collaboration.
      large: 0.8,
      # Very large groups may face coordination issues, hindering seamless collaboration.
      very_large: 0.6
    },
    task_complexity: %{
      # Simple tasks require minimal collaboration effort.
      simple: 1.0,
      # Moderate complexity tasks benefit from collaborative problem-solving.
      moderate: 1.2,
      # Complex tasks necessitate high collaboration for successful completion.
      complex: 1.3,
      # Highly complex tasks require intense and strategic collaborative efforts.
      highly_complex: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaboration,
    # Reflects a moderate to high baseline intensity for collaboration.
    base_strength: 70,
    description: """
    Collaboration represents the ability to work well with others towards a common goal.
    This trait influences behaviors such as open communication, empathy, and conflict resolution.
    It shapes how individuals engage in teamwork and collective problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Social.Teamwork,
      PrismaticTraits.Personality.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Personality.Stubbornness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_dynamics,
      :communication_effectiveness,
      :conflict_resolution,
      :problem_solving_ability,
      :empathy_expression
    ],
    prompt_instructions: """
    Express collaboration by fostering open dialogue and mutual understanding.

    Specifically:
    - Use inclusive and supportive language
    - Frame discussions to emphasize shared goals
    - Encourage contributions from all group members
    - Maintain a positive and optimistic tone
    - Approach interactions with a solution-focused mindset
    """,
    state: [
      group_dynamics: 0.9,
      communication_effectiveness: 0.8,
      conflict_resolution: 0.7,
      problem_solving_ability: 0.85,
      empathy_expression: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_team_project}) do
    # Successful team projects enhance group dynamics and communication effectiveness.
    %__MODULE__{
      state
      | group_dynamics: min(1.0, state.group_dynamics + 0.1),
        communication_effectiveness: min(1.0, state.communication_effectiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflicts improves problem-solving ability and empathy expression.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failed_collaborative_attempt}) do
    # Failed attempts may reduce problem-solving ability and group dynamics temporarily.
    %__MODULE__{
      state
      | problem_solving_ability: max(0.3, state.problem_solving_ability - 0.15),
        group_dynamics: max(0.4, state.group_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    group_dynamics = Map.get(state, :group_dynamics, 0.9)
    communication_effectiveness = Map.get(state, :communication_effectiveness, 0.8)

    """
    Express collaboration by emphasizing collective goals and effective communication.

    Specifically:
    - Foster a sense of unity and shared purpose
    - Highlight the importance of each member's contribution
    - Use clear and concise language to avoid misunderstandings
    - Encourage open and honest feedback to strengthen group dynamics
    - Maintain a balance between assertiveness and empathy to enhance communication effectiveness
    """
  end
end
