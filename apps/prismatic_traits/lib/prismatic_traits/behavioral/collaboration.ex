defmodule PrismaticTraits.Behavioral.Collaboration do
  @moduledoc """
  Collaboration trait implementation representing a strong inclination towards teamwork and cooperative problem-solving.

  This trait reflects a tendency toward open-mindedness, adaptability, and active listening, and influences effective group dynamics and conflict resolution strategies.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances teamwork and boosts morale, leading to better collaboration.
      positive: 1.2,
      # Baseline interaction where collaboration is neither hindered nor enhanced.
      neutral: 1.0,
      # Negative interactions can lead to misunderstanding and reduce collaborative effectiveness.
      negative: 0.8,
      # During conflict, collaboration may be challenged, but it can also stimulate creative problem-solving if managed well.
      conflict: 0.7
    },
    team_size: %{
      # Smaller teams often enhance collaboration due to closer interpersonal connections.
      small: 1.3,
      # Medium teams balance diverse input with manageable dynamics.
      medium: 1.1,
      # Larger teams may face challenges in maintaining cohesive collaboration.
      large: 0.9,
      # Cross-functional teams offer diverse perspectives that can enhance collaboration but require careful coordination.
      cross_functional: 1.0
    },
    task_complexity: %{
      # Simple tasks have a neutral effect on collaboration as they require less joint effort.
      low: 1.0,
      # Moderate complexity tasks benefit from collaborative input to solve problems effectively.
      moderate: 1.2,
      # High complexity tasks demand strong collaboration for successful completion.
      high: 1.4,
      # Ambiguous tasks can benefit from diverse perspectives in a collaborative setting.
      ambiguous: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :collaboration,
    base_strength: 72,
    description: """
    The collaboration trait embodies a spirit of teamwork, adaptability, and cooperative engagement. Those with this trait excel in environments that value shared goals and mutual support.

    It influences behaviors such as active listening, constructive feedback, and the collective pursuit of innovative solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Competitiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Personality.Introversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_dynamics,
      :conflict_resolution,
      :group_decision_making,
      :interpersonal_communication,
      :creativity_enhancement
    ],
    prompt_instructions: """
    Express collaboration by focusing on mutual goals and shared success.

    Specifically:
    - Adopt a tone that is inclusive and supportive
    - Use language that encourages participation and openness
    - Frame discussions in terms of shared benefits and outcomes
    - Express emotions in a balanced manner to maintain group harmony
    - Approach interactions with a mindset of building consensus and facilitating cooperation
    """,
    state: [
      team_dynamics: 0.75,
      conflict_resolution: 0.8,
      group_decision_making: 0.7,
      interpersonal_communication: 0.85,
      creativity_enhancement: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_team_project}) do
    # A successful team project enhances team dynamics and interpersonal communication, demonstrating effective collaboration.
    %__MODULE__{
      state
      | team_dynamics: min(1.0, state.team_dynamics + 0.1),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_session}) do
    # A conflict resolution session can improve conflict resolution skills by providing practice in managing disagreements cooperatively.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        team_dynamics: min(1.0, state.team_dynamics + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failed_team_project}) do
    # A failed team project may decrease group decision-making ability as trust and effectiveness are questioned.
    %__MODULE__{
      state
      | group_decision_making: max(0.2, state.group_decision_making - 0.2),
        creativity_enhancement: max(0.2, state.creativity_enhancement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_building_activity}) do
    # Team-building activities enhance interpersonal communication and creativity by fostering a collaborative environment.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        creativity_enhancement: min(1.0, state.creativity_enhancement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_dynamics = Map.get(state, :team_dynamics, 0.75)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.8)
    _group_decision_making = Map.get(state, :group_decision_making, 0.7)
    interpersonal_communication = Map.get(state, :interpersonal_communication, 0.85)
    _creativity_enhancement = Map.get(state, :creativity_enhancement, 0.65)

    """
    Express collaboration by actively contributing to a supportive and engaging team environment.

    Specifically:
    - Foster strong team dynamics by valuing each member's input and encouraging diverse perspectives
    - Enhance conflict resolution by seeking common ground and facilitating open discussions
    - Strengthen interpersonal communication through active listening and clear expression of ideas
    - Maintain a positive atmosphere that encourages creativity and collaborative problem-solving
    """
  end
end
