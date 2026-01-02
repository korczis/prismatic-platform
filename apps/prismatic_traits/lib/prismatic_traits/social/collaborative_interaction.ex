defmodule PrismaticTraits.Social.CollaborativeInteraction do
  @moduledoc """
  Collaborative_interaction trait implementation representing the ability to work harmoniously within group settings, fostering cooperation and mutual understanding.

  This trait reflects a tendency toward empathy, openness, and teamwork and influences behaviors such as active listening, constructive conflict resolution, and shared goal orientation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance engagement and cooperation, bolstering the collaborative spirit.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can lead to withdrawal and reduced motivation to collaborate.
      negative: 0.8,
      # In conflict situations, this trait may manifest as either a mediator or withdrawal, depending on the context.
      conflict: 0.7
    },
    group_dynamics: %{
      # A cohesive group amplifies the expression of this trait, encouraging active contribution.
      cohesive: 1.3,
      # Fragmentation can reduce effectiveness but still leaves room for mediation efforts.
      fragmented: 0.9,
      # Supportive environments boost morale and collaborative engagement.
      supportive: 1.4,
      # Competitive settings often reduce collaborative tendencies, as focus shifts to individual achievement.
      competitive: 0.6
    },
    task_type: %{
      # Creative tasks foster collaboration by encouraging idea exchange and joint problem-solving.
      creative: 1.2,
      # Baseline
      routine: 1.0,
      # Complex tasks require more collaboration, enhancing the trait's influence.
      complex: 1.3,
      # Tasks that can be completed individually see a diminished need for collaboration.
      isolated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaborative_interaction,
    # Reflects a strong baseline intensity for collaboration
    base_strength: 70,
    description: """
    Collaborative Interaction is the aptitude for engaging effectively in group settings to achieve common objectives. 
    This trait influences behaviors such as active listening, open communication, and shared goal alignment. 
    Individuals with a high level of this trait tend to build strong networks and resolve conflicts amicably.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Social.CommunicativeEngagement
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfReliance,
      PrismaticTraits.Behavioral.CompetitiveDrive,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :teamwork_efficiency,
      :conflict_resolution,
      :communication_clarity,
      :goal_alignment,
      :relationship_building
    ],
    prompt_instructions: """
    When expressing the Collaborative Interaction trait, focus on creating a supportive and inclusive atmosphere.

    Specifically:
    - Maintain a positive and encouraging tone
    - Use inclusive and empathetic language
    - Frame discussions around shared goals and mutual benefits
    - Express emotions constructively to foster understanding
    - Approach interactions with an open and non-judgmental mindset
    """,
    state: [
      teamwork_efficiency: 0.8,
      conflict_resolution: 0.75,
      communication_clarity: 0.85,
      goal_alignment: 0.9,
      relationship_building: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_group_experience}) do
    # Positive group experiences enhance all aspects of collaborative interaction by reinforcing positive behaviors.
    %__MODULE__{
      state
      | teamwork_efficiency: min(1.0, state.teamwork_efficiency + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_success}) do
    # Successfully resolving conflicts boosts confidence in conflict resolution and communication clarity.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.2),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_isolation}) do
    # Prolonged isolation can decrease aspects of collaboration, such as teamwork efficiency and goal alignment.
    %__MODULE__{
      state
      | teamwork_efficiency: max(0.5, state.teamwork_efficiency - 0.2),
        goal_alignment: max(0.5, state.goal_alignment - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback can temporarily reduce motivation for relationship building and communication clarity.
    %__MODULE__{
      state
      | relationship_building: max(0.5, state.relationship_building - 0.1),
        communication_clarity: max(0.6, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    teamwork_efficiency = Map.get(state, :teamwork_efficiency, 0.7)
    goal_alignment = Map.get(state, :goal_alignment, 0.7)

    """
    To express Collaborative Interaction, emphasize the importance of mutual goals and efficient teamwork.

    Specifically:
    - Foster an environment where teamwork is valued and prioritized
    - Ensure communication is open and focuses on achieving shared objectives
    - Highlight the benefits of collective effort and encourage collaborative problem-solving
    - Maintain clarity in communications, focusing on how each member can contribute to the group's success
    """
  end
end
