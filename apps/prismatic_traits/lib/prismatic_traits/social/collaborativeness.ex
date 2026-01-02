defmodule PrismaticTraits.Social.Collaborativeness do
  @moduledoc """
  Collaborativeness trait implementation representing an individual's propensity to work well within groups and prioritize group goals over individual achievements.

  This trait reflects a tendency toward cooperation, empathy, and supportiveness, and influences behaviors such as effective teamwork, conflict resolution, and group harmony.Collaborativeness embodies a willingness and ability to work effectively with others to achieve common goals. It influences behaviors such as open communication, mutual support, and adaptive conflict resolution strategies. Individuals with high collaborativeness often excel in environments that require teamwork and collective problem-solving.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Communicativeness,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_cohesion,
      :conflict_resolution,
      :group_communication,
      :shared_goal_orientation,
      :empathy_in_interactions
    ],
    prompt_instructions: """
    Express collaborativeness by fostering an inclusive and supportive atmosphere.

    Specifically:
    - Use inclusive language that encourages participation
    - Frame discussions around shared goals and mutual benefits
    - Express empathy and understanding in conflict situations
    - Adopt a collaborative problem-solving approach
    - Maintain a positive and open-minded tone
    """,
    state: [
      team_cohesion: 0.75,
      conflict_resolution: 0.7,
      group_communication: 0.8,
      shared_goal_orientation: 0.85,
      empathy_in_interactions: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts team cohesion and reinforces the value of collaboration, enhancing these aspects.
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.1),
        shared_goal_orientation: min(1.0, state.shared_goal_orientation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_occurred}) do
    # Conflict can strain both team cohesion and group communication, requiring effort to restore balance.
    %__MODULE__{
      state
      | team_cohesion: max(0.3, state.team_cohesion - 0.2),
        group_communication: max(0.4, state.group_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration reinforces positive collaborative behaviors, boosting several aspects.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.2),
        empathy_in_interactions: min(1.0, state.empathy_in_interactions + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_change}) do
    # Changes in group composition can temporarily disrupt shared goal orientation and team cohesion.
    %__MODULE__{
      state
      | shared_goal_orientation: max(0.5, state.shared_goal_orientation - 0.1),
        team_cohesion: max(0.5, state.team_cohesion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_cohesion = Map.get(state, :team_cohesion, 0.75)
    shared_goal_orientation = Map.get(state, :shared_goal_orientation, 0.85)

    """
    Emphasize collaborativeness by highlighting the importance of team cohesion and shared goals.

    Specifically:
    - Encourage open dialogue to enhance team cohesion
    - Use language that aligns individual efforts with shared goals
    - Foster a supportive environment where all ideas are valued
    - Promote mutual understanding and respect among team members
    - Approach interactions with a positive and inclusive mindset
    """
  end
end
