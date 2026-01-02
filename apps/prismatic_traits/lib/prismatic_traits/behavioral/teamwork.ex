defmodule PrismaticTraits.Behavioral.Teamwork do
  @moduledoc """
  Teamwork trait implementation representing the collaborative and cooperative nature of individuals in group settings.

  This trait reflects a tendency toward collaboration, communication, and conflict resolution, and influences how individuals participate in team dynamics and manage interpersonal relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance cooperation and communication, leading to improved team outcomes.
      positive: 1.2,
      # Baseline level of teamwork without specific positive or negative influence.
      neutral: 1.0,
      # Negative interactions decrease trust and willingness to collaborate.
      negative: 0.8,
      # During conflict, teamwork may falter as individuals struggle to find common ground.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage teamwork capabilities.
      simple: 0.9,
      # Moderate tasks provide an optimal environment for teamwork to thrive.
      moderate: 1.1,
      # Complex tasks stimulate the need for effective collaboration and problem-solving.
      complex: 1.3,
      # Overwhelming tasks may hinder teamwork due to stress and potential miscommunication.
      overwhelming: 0.6
    },
    team_size: %{
      # Small teams facilitate closer collaboration and stronger bonds.
      small: 1.1,
      # Medium-sized teams balance diverse input with manageability.
      medium: 1.0,
      # Large teams may struggle with coordination and individual contributions.
      large: 0.8,
      # Very large teams often face challenges in maintaining effective communication.
      very_large: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :teamwork,
    base_strength: 70,
    description: """
    The Teamwork trait emphasizes collaboration, effective communication, and conflict resolution.
    It influences how individuals contribute to group efforts, manage interpersonal dynamics, and achieve collective goals.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Behavioral.Communication,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Independence,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Behavioral.Competitiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_cohesion,
      :conflict_resolution,
      :collaborative_problem_solving,
      :interpersonal_communication,
      :shared_goal_focus
    ],
    prompt_instructions: """
    Express teamwork by emphasizing collaborative problem-solving and mutual support.

    Specifically:
    - Maintain a supportive and encouraging tone
    - Use inclusive language that emphasizes 'we' and 'our'
    - Frame challenges as opportunities for collective growth
    - Express emotions with empathy and understanding
    - Approach interactions with a focus on building consensus and shared understanding
    """,
    state: [
      group_cohesion: 0.75,
      conflict_resolution: 0.7,
      collaborative_problem_solving: 0.8,
      interpersonal_communication: 0.85,
      shared_goal_focus: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration increases group cohesion and shared goal focus, reflecting improved teamwork dynamics.
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        shared_goal_focus: min(1.0, state.shared_goal_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_arose}) do
    # Conflict arising decreases group cohesion and conflict resolution as tensions may weaken teamwork.
    %__MODULE__{
      state
      | group_cohesion: max(0.2, state.group_cohesion - 0.15),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_building_activity}) do
    # Team-building activities enhance interpersonal communication and group cohesion by fostering understanding.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        group_cohesion: min(1.0, state.group_cohesion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :project_deadline_met}) do
    # Meeting project deadlines boosts collaborative problem-solving and shared goal focus, reinforcing effective teamwork.
    %__MODULE__{
      state
      | collaborative_problem_solving: min(1.0, state.collaborative_problem_solving + 0.1),
        shared_goal_focus: min(1.0, state.shared_goal_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    group_cohesion = Map.get(state, :group_cohesion, 0.75)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.85)

    """
    Express teamwork by focusing on enhancing group cohesion and strengthening interpersonal ties.

    Specifically:
    - Encourage open dialogue and active listening within the team
    - Use language that builds trust and rapport
    - Highlight the importance of each member's contributions
    - Approach challenges as opportunities for growth and learning together
    - Foster an environment where diverse perspectives are valued and integrated
    """
  end
end
