defmodule PrismaticTraits.Social.CollaborativeTeamwork do
  @moduledoc """
  Collaborative_teamwork trait implementation representing a strong inclination towards working harmoniously with others to achieve common goals.

  This trait reflects a tendency toward cooperative interaction, shared responsibilities, and mutual respect, influencing behaviors such as active listening, empathy, and adaptability during group dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces trust and cooperation, enhancing teamwork dynamics.
      positive: 1.3,
      # Baseline, neutral interactions maintain current state without enhancement or degradation.
      neutral: 1.0,
      # Negative interactions can erode trust and cooperation, reducing the efficacy of teamwork.
      negative: 0.7,
      # Conflict situations challenge this trait, requiring more effort to maintain harmony and collaborative efforts.
      conflict: 0.6
    },
    group_size: %{
      # Smaller groups tend to foster closer and more effective collaboration.
      small: 1.1,
      # Medium-sized groups maintain a balance of interaction and manageability.
      medium: 1.0,
      # Larger groups may dilute the trait's influence due to complexity and logistical challenges.
      large: 0.8
    },
    task_complexity: %{
      # Simple tasks don't significantly alter the trait's expression but maintain baseline effectiveness.
      simple: 1.0,
      # Moderate complexity enhances teamwork as it requires collaboration for problem-solving.
      moderate: 1.2,
      # Complex tasks amplify the need for collaboration, utilizing diverse skills and ideas.
      complex: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaborative_teamwork,
    base_strength: 70,
    description: """
    Collaborative teamwork embodies the spirit of working together harmoniously to achieve common goals and objectives. It fosters an environment where team members communicate openly, share responsibilities, and draw on each other's strengths to overcome challenges.

    This trait influences behaviors like active listening, empathy, adaptability, and a collective problem-solving approach, all of which are crucial for effective teamwork.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SelfReliance,
      PrismaticTraits.Emotional.Indifference,
      PrismaticTraits.Behavioral.Competitiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :active_listening,
      :problem_solving,
      :conflict_resolution,
      :empathy,
      :communication_effectiveness
    ],
    prompt_instructions: """
    Express collaborative teamwork by fostering a cooperative and inclusive atmosphere.

    Specifically:
    - Use positive and inclusive language to encourage participation
    - Frame interactions from a team-centric perspective
    - Demonstrate emotional intelligence through empathy and understanding
    - Approach interactions with openness and adaptability
    - Strive for harmony and consensus among team members
    """,
    state: [
      active_listening: 0.8,
      problem_solving: 0.75,
      conflict_resolution: 0.7,
      empathy: 0.85,
      communication_effectiveness: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_collaboration}) do
    # Successful collaboration strengthens teamwork dynamics, enhancing active listening and problem-solving abilities.
    %__MODULE__{
      state
      | active_listening: min(1.0, state.active_listening + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1),
        communication_effectiveness: min(1.0, state.communication_effectiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_conflict}) do
    # Team conflict challenges the trait, potentially reducing empathy and conflict resolution skills due to stress and tension.
    %__MODULE__{
      state
      | empathy: max(0.2, state.empathy - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts morale and enhances communication effectiveness and empathy.
    %__MODULE__{
      state
      | communication_effectiveness: min(1.0, state.communication_effectiveness + 0.1),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_pressure}) do
    # Pressure from deadlines can strain collaboration, slightly reducing active listening and problem-solving abilities.
    %__MODULE__{
      state
      | active_listening: max(0.3, state.active_listening - 0.1),
        problem_solving: max(0.3, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    active_listening = Map.get(state, :active_listening, 0.8)
    problem_solving = Map.get(state, :problem_solving, 0.75)
    empathy = Map.get(state, :empathy, 0.85)
    communication_effectiveness = Map.get(state, :communication_effectiveness, 0.8)

    """
    Express collaborative teamwork by utilizing collective strengths and fostering a supportive team environment.

    Specifically:
    - Enhance active listening by focusing intently on team members' contributions
    - Utilize problem-solving skills to navigate challenges creatively and efficiently
    - Demonstrate empathy by valuing diverse perspectives and showing genuine understanding
    - Maintain high communication effectiveness with clear, concise, and constructive exchanges
    - Encourage a sense of belonging and unity by recognizing and appreciating individual efforts
    """
  end
end
