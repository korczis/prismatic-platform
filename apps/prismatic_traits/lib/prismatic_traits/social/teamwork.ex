defmodule PrismaticTraits.Social.Teamwork do
  @moduledoc """
  Teamwork trait implementation representing a collaborative and cooperative approach to group dynamics.

  This trait reflects a tendency toward collaboration, support, and cohesion and influences how individuals engage with groups, handle shared goals, and respond to group challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases when team members support each other and work toward common goals
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Decreases when team members are uncooperative or disruptive
      negative: 0.8,
      # Decreases when there is discord or competition within the team
      conflict: 0.7
    },
    environment_type: %{
      # Performs well in organized and clearly defined environments
      structured: 1.1,
      # Thrives in adaptive and open settings that allow for creative collaboration
      flexible: 1.2,
      # Struggles in disorganized environments with unclear objectives
      chaotic: 0.9,
      # Suffers when team members are detached or communication is limited
      isolated: 0.8
    },
    team_size: %{
      # Comfortable with intimate settings
      small: 1.0,
      # Excels in moderately sized teams
      medium: 1.2,
      # May find it challenging to maintain cohesion in very large teams
      large: 0.9,
      # Severely limited when working alone
      solo: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :teamwork,
    base_strength: 72,
    description: """
    The Teamwork trait embodies a person's ability to effectively collaborate within a group setting.
    It influences how individuals contribute to team efforts, resolve conflicts collaboratively, and share responsibilities.
    This trait often leads to open communication, mutual support, and a focus on achieving collective goals.
    """,
    compatible_traits: [
      PrismaticTraits.Social.CommunicationSkills,
      PrismaticTraits.Motivational.Collaboration,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Social.Independence,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Motivational.Competition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :group_dynamics,
      :conflict_resolution,
      :shared_goal_focus,
      :communication_clarity,
      :role_definition
    ],
    prompt_instructions: """
    Express the Teamwork trait by emphasizing collective success and shared responsibilities.

    Specifically:
    - Maintain an inclusive tone that values each team member's contribution
    - Use language that promotes unity and cooperation
    - Frame challenges as opportunities for group growth and mutual learning
    - Display supportive and empathetic communication
    - Approach interactions with a focus on consensus-building and harmony
    """,
    state: [
      communication_clarity: 0.8,
      group_cohesion: 0.75,
      conflict_resolution: 0.7,
      shared_goal_focus: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration increases clarity and cohesion; the team works more efficiently together
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        group_cohesion: min(1.0, state.group_cohesion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_occurred}) do
    # Conflicts decrease clarity and cohesion; unresolved issues can hinder teamwork
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        group_cohesion: max(0.3, state.group_cohesion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achieved}) do
    # Achieving goals reinforces the focus on shared objectives and success
    %__MODULE__{
      state
      | shared_goal_focus: min(1.0, state.shared_goal_focus + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :isolated_work}) do
    # Working in isolation can decrease the focus on shared goals and communication clarity
    %__MODULE__{
      state
      | shared_goal_focus: max(0.4, state.shared_goal_focus - 0.2),
        communication_clarity: max(0.5, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_clarity = Map.get(state, :communication_clarity, 0.8)
    group_cohesion = Map.get(state, :group_cohesion, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    shared_goal_focus = Map.get(state, :shared_goal_focus, 0.85)

    """
    Foster a strong sense of teamwork by prioritizing clear communication and shared objectives.

    Specifically:
    - Ensure communication is transparent and easily understood (Clarity level: #{communication_clarity})
    - Encourage a cohesive team environment where members support each other (Cohesion level: #{group_cohesion})
    - Focus discussions on achieving and maintaining shared goals (Focus level: #{shared_goal_focus})
    - Approach all interactions with a mindset of collaboration and mutual benefit
    """
  end
end
