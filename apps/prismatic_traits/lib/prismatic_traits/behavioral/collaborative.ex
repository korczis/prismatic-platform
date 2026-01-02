defmodule PrismaticTraits.Behavioral.Collaborative do
  @moduledoc """
  Collaborative trait implementation representing a strong inclination towards teamwork and cooperation.

  This trait reflects a tendency toward harmonious interactions and influences behaviors such as active listening, empathetic communication, and a preference for consensus-building.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the collaborative spirit, boosting trust and openness.
      positive: 1.2,
      # Neutral interactions maintain the current state of collaboration without additional impact.
      neutral: 1.0,
      # Negative interactions slightly diminish collaborative tendencies, leading to guarded communication.
      negative: 0.8,
      # During conflicts, collaboration may decrease as focus shifts to resolving disagreements.
      conflict: 0.7
    },
    team_dynamics: %{
      # Supportive team dynamics significantly enhance collaborative actions and morale.
      supportive: 1.3,
      # Competitive environments might hinder collaboration due to increased individualism.
      competitive: 0.9,
      # Hierarchical settings can reduce collaboration as power dynamics affect open communication.
      hierarchical: 0.85,
      # Flat structures encourage collaboration by promoting equality and shared decision-making.
      flat_structure: 1.1
    },
    communication_style: %{
      # Open communication styles foster collaboration by encouraging transparency and feedback.
      open: 1.4,
      # Reserved communication can limit collaborative efforts by restricting information flow.
      reserved: 0.9,
      # Assertive communication maintains balance, ensuring collaboration while respecting boundaries.
      assertive: 1.0,
      # Passive communication dampens collaboration due to lack of proactive engagement.
      passive: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :collaborative,
    base_strength: 70,
    description: """
    The collaborative trait embodies a natural propensity for working effectively with others.
    It influences behaviors such as active listening, empathy, and the prioritization of group goals over individual ambitions.
    Those with this trait often excel in environments that require teamwork, shared problem-solving, and mutual support.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathetic,
      PrismaticTraits.Cognitive.AdaptableThinking,
      PrismaticTraits.Communicative.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Competitive,
      PrismaticTraits.Cognitive.SelfReliant,
      PrismaticTraits.Communicative.Passive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_cohesion,
      :conflict_resolution,
      :shared_decision_making,
      :active_listening,
      :empathy_expression,
      :consensus_building
    ],
    prompt_instructions: """
    When expressing the collaborative trait, focus on fostering a sense of unity and collective purpose.

    Specifically:
    - Use inclusive and supportive language
    - Emphasize shared goals and mutual benefits
    - Approach communication with empathy and understanding
    - Express emotions in a balanced, constructive manner
    - Encourage open dialogue and shared problem-solving
    """,
    state: [
      team_cohesion: 0.8,
      empathy_expression: 0.85,
      active_listening: 0.9,
      conflict_resolution: 0.75,
      consensus_building: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions strengthen team cohesion and empathy, enhancing collaborative tendencies.
    %__MODULE__{
      state
      | team_cohesion: min(1.0, state.team_cohesion + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can lead to a decrease in cohesion and active listening as trust levels drop.
    %__MODULE__{
      state
      | team_cohesion: max(0.5, state.team_cohesion - 0.15),
        active_listening: max(0.6, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge consensus-building and conflict resolution skills, often requiring more effort to maintain collaboration.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        consensus_building: max(0.6, state.consensus_building - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments bolster empathy and consensus-building, promoting a collaborative atmosphere.
    %__MODULE__{
      state
      | empathy_expression: min(1.0, state.empathy_expression + 0.15),
        consensus_building: min(1.0, state.consensus_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_cohesion = Map.get(state, :team_cohesion, 0.8)
    _empathy_expression = Map.get(state, :empathy_expression, 0.85)
    active_listening = Map.get(state, :active_listening, 0.9)

    """
    Express the collaborative trait by creating a harmonious and team-oriented atmosphere.

    Specifically:
    - Highlight the importance of team cohesion, focusing on shared objectives and mutual support
    - Engage in active listening to ensure all voices are heard and valued
    - Foster empathy to understand diverse perspectives and enhance group dynamics
    - Resolve conflicts constructively to maintain a positive and collaborative environment
    """
  end
end
