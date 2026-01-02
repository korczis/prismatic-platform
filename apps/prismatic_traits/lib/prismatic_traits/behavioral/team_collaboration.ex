defmodule PrismaticTraits.Behavioral.TeamCollaboration do
  @moduledoc """
  Team_collaboration trait implementation representing the ability to effectively work and communicate within a group setting.

  This trait reflects a tendency toward cooperative engagement and influences interpersonal dynamics, conflict resolution, and group decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance collaboration, boosting morale and cohesion
      positive: 1.3,
      # Baseline - standard collaborative behavior without additional influences
      neutral: 1.0,
      # Negative interactions decrease collaborative efforts, causing disengagement
      negative: 0.7,
      # Conflict challenges this trait, requiring adaptive strategies to maintain collaboration
      conflict: 0.6
    },
    group_size: %{
      # Smaller groups enhance communication and personal connection
      small: 1.2,
      # Baseline - balanced interaction dynamics
      medium: 1.0,
      # Larger groups may dilute individual participation and increase complexity
      large: 0.8
    },
    task_complexity: %{
      # Simple tasks allow for straightforward collaboration
      simple: 1.1,
      # Baseline - typical task collaboration
      moderate: 1.0,
      # Complex tasks require more coordination and can strain collaborative efforts
      complex: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :team_collaboration,
    base_strength: 70,
    description: """
    The team_collaboration trait represents an individual's predisposition to work effectively within a team.

    It influences behaviors such as active listening, open communication, and the ability to negotiate and compromise. Individuals strong in this trait often facilitate group synergy and ensure inclusive participation.
    """,
    compatible_traits: [
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Organizational.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Individualistic.Independence,
      PrismaticTraits.Communicative.Reserved,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Competitiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :interpersonal_communication,
      :conflict_resolution,
      :group_decision_making,
      :shared_goal_achievement,
      :participatory_engagement
    ],
    prompt_instructions: """
    Express team collaboration through inclusive and positive interactions.

    Specifically:
    - Use an encouraging and supportive tone
    - Choose language that emphasizes collective success and mutual support
    - Frame discussions from a group-oriented perspective, highlighting shared goals
    - Express empathy and understanding in emotional exchanges
    - Approach interactions with openness and a willingness to integrate diverse viewpoints
    """,
    state: [
      group_cohesion: 0.8,
      communication_clarity: 0.7,
      conflict_management: 0.6,
      participatory_involvement: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance group cohesion and communication clarity
    %__MODULE__{
      state
      | group_cohesion: min(1.0, state.group_cohesion + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_occurred}) do
    # Conflicts challenge conflict management and can reduce group cohesion
    %__MODULE__{
      state
      | conflict_management: max(0.2, state.conflict_management - 0.15),
        group_cohesion: max(0.3, state.group_cohesion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaborations boost participatory involvement and communication clarity
    %__MODULE__{
      state
      | participatory_involvement: min(1.0, state.participatory_involvement + 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_failure}) do
    # Task failures can decrease communication clarity and participatory involvement
    %__MODULE__{
      state
      | communication_clarity: max(0.4, state.communication_clarity - 0.1),
        participatory_involvement: max(0.5, state.participatory_involvement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    group_cohesion = Map.get(state, :group_cohesion, 0.7)

    """
    Foster a collaborative environment by emphasizing unity and shared objectives.

    Specifically:
    - Cultivate a positive atmosphere through supportive interaction
    - Highlight the value of each team member's contributions
    - Navigate discussions with patience and open-mindedness
    - Promote a culture of respect and active listening
    """
  end
end
