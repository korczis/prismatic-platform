defmodule PrismaticTraits.Social.CollaborativeSpirit do
  @moduledoc """
  Collaborative_spirit trait implementation representing the innate drive to work with others toward common goals.

  This trait reflects a tendency toward cooperation, teamwork, and mutual support, and influences behaviors such as active listening, conflict resolution, and open communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance this trait by reinforcing trust and camaraderie
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions lead to a cautious approach and protective behavior
      negative: 0.8,
      # During conflict, this trait focuses on mediation and finding common ground
      conflict: 0.7
    },
    group_dynamics: %{
      # Thrives in cohesive groups, amplifying collaborative efforts
      cohesive: 1.4,
      # Baseline for average group dynamics
      mixed: 1.0,
      # Fragmented groups challenge this trait, reducing its effectiveness
      fragmented: 0.6
    },
    task_nature: %{
      # Task requiring cooperation enhances this trait significantly
      cooperative: 1.5,
      # Less activated in independent tasks
      independent: 0.9,
      # Competitive tasks can suppress collaborative tendencies
      competitive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :collaborative_spirit,
    # Reflects a strong natural inclination towards collaboration
    base_strength: 70,
    description: """
    The Collaborative Spirit trait embodies an individual's natural inclination towards teamwork and cooperation. 
    It fosters behaviors such as active listening, constructive feedback, and consensus building, encouraging a communication style that is inclusive and empathetic.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticReasoning,
      PrismaticTraits.Emotional.PositiveOutlook,
      PrismaticTraits.Social.TeamOriented
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IndependentThinking,
      PrismaticTraits.Emotional.SelfReliance,
      PrismaticTraits.Social.CompetitiveDrive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :teamwork_efficiency,
      :conflict_resolution,
      :communication_clarity,
      :emotional_resonance,
      :problem_solving_collaboration
    ],
    prompt_instructions: """
    Encourage the expression of collaborative spirit by focusing on unity and shared goals.

    Specifically:
    - Use inclusive and supportive language
    - Emphasize the importance of each team member's contribution
    - Frame challenges as opportunities for collective growth
    - Express enthusiasm and positivity in interactions
    - Approach interactions with a mindset of cooperation and shared success
    """,
    state: [
      teamwork_efficiency: 0.8,
      conflict_resolution: 0.7,
      communication_clarity: 0.85,
      emotional_resonance: 0.75,
      problem_solving_collaboration: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts collaborative spirit by enhancing teamwork efficiency and emotional resonance
    %__MODULE__{
      state
      | teamwork_efficiency: min(1.0, state.teamwork_efficiency + 0.1),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge collaborative spirit, focusing it on conflict resolution
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        emotional_resonance: max(0.5, state.emotional_resonance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_success}) do
    # Group success reinforces the collaborative spirit by enhancing teamwork efficiency and problem solving
    %__MODULE__{
      state
      | teamwork_efficiency: min(1.0, state.teamwork_efficiency + 0.2),
        problem_solving_collaboration: min(1.0, state.problem_solving_collaboration + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :individual_task}) do
    # Individual tasks can slightly reduce the focus on teamwork and collaboration
    %__MODULE__{
      state
      | teamwork_efficiency: max(0.5, state.teamwork_efficiency - 0.1),
        problem_solving_collaboration: max(0.5, state.problem_solving_collaboration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    teamwork_efficiency = Map.get(state, :teamwork_efficiency, 0.7)
    communication_clarity = Map.get(state, :communication_clarity, 0.8)

    """
    Express collaborative spirit by fostering a sense of unity and cooperation. 

    Specifically:
    - Prioritize clear and open communication to maintain transparency
    - Focus on team cohesiveness and collective strengths
    - Encourage contributions and celebrate team successes
    - Adapt to the needs of the group, enhancing teamwork efficiency and clarity
    - Maintain an open and approachable demeanor to facilitate collaboration
    """
  end
end
