defmodule PrismaticTraits.Behavioral.TeamPlayer do
  @moduledoc """
  Team_player trait implementation representing the ability to work harmoniously within a group setting.

  This trait reflects a tendency toward collaboration, communication, and adaptability and influences cooperative behaviors, conflict resolution, and group dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves constructive feedback and mutual support, enhancing collaboration.
      positive: 1.2,
      # Baseline where interactions are neither harmful nor beneficial to team dynamics.
      neutral: 1.0,
      # Negative interactions such as criticism or dismissal can hinder team cohesion.
      negative: 0.8,
      # During conflict, this trait may struggle but also seeks to mediate and resolve issues.
      conflict: 0.7
    },
    leadership_dynamics: %{
      # Supportive leadership boosts morale and encourages team player behavior.
      supportive: 1.3,
      # Authoritative leadership may suppress open communication and collaboration.
      authoritative: 0.9,
      # Lack of leadership can lead to disorganization, challenging team-oriented efforts.
      absent: 0.6,
      # Democratic environments foster participation and shared responsibility.
      democratic: 1.4
    },
    task_complexity: %{
      # Simple tasks enable easy collaboration and clear role division.
      simple: 1.1,
      # Moderate complexity maintains regular team interaction.
      moderate: 1.0,
      # Complex tasks may cause stress but also promote innovative teamwork.
      complex: 0.9,
      # Chaotic tasks can cause breakdowns in communication and collaboration.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :team_player,
    # Reflects a robust inclination towards teamwork and cooperation
    base_strength: 70,
    description: """
    The team_player trait embodies the essence of effective collaboration within groups. 
    It influences behaviors such as active listening, empathy, and shared responsibility. 
    Individuals with this trait often excel in environments that require collective problem-solving and mutual support.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CommunicationSkills
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Individualism,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :collaborative_thinking,
      :communication_style,
      :group_dynamics,
      :emotional_intelligence
    ],
    prompt_instructions: """
    Express the team_player trait by fostering an atmosphere of inclusivity and collaboration.

    Specifically:
    - Use a supportive and encouraging tone
    - Choose inclusive and cooperative language
    - Frame interactions from a collective perspective
    - Show empathy and understanding in emotional expression
    - Approach interactions with a focus on consensus-building
    """,
    state: [
      collaboration_effectiveness: 0.8,
      communication_clarity: 0.75,
      adaptability: 0.7,
      conflict_resolution_skill: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration boosts the effectiveness and clarity of communication within the team.
    %__MODULE__{
      state
      | collaboration_effectiveness: min(1.0, state.collaboration_effectiveness + 0.10),
        communication_clarity: min(1.0, state.communication_clarity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :communication_breakdown}) do
    # A communication breakdown decreases clarity and may also impact overall team adaptability.
    %__MODULE__{
      state
      | communication_clarity: max(0.2, state.communication_clarity - 0.15),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_arisen}) do
    # Conflict situations can challenge conflict resolution skills but also offer growth opportunities.
    %__MODULE__{
      state
      | conflict_resolution_skill: min(1.0, state.conflict_resolution_skill + 0.05),
        adaptability: max(0.2, state.adaptability - 0.07)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_change}) do
    # Changes in leadership dynamics can affect team player characteristics, particularly adaptability.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    collaboration_effectiveness = Map.get(state, :collaboration_effectiveness, 0.8)
    communication_clarity = Map.get(state, :communication_clarity, 0.75)
    _adaptability = Map.get(state, :adaptability, 0.7)
    _conflict_resolution_skill = Map.get(state, :conflict_resolution_skill, 0.65)

    """
    Focus on enhancing team_player traits by emphasizing effective collaboration and clear communication.

    Specifically:
    - Prioritize open and honest communication to boost clarity
    - Encourage collaborative efforts to maximize effectiveness
    - Use language that fosters a sense of unity and shared goals
    - Demonstrate active listening and empathy to facilitate understanding
    - Aim for constructive feedback and mutual support in interactions
    """
  end
end
