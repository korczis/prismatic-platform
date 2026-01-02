defmodule PrismaticTraits.Behavioral.CollaborativeWork do
  @moduledoc """
  Collaborative_work trait implementation representing an individual's strong inclination towards teamwork, cooperation, and shared goals.

  This trait reflects a tendency toward openness, empathy, and adaptability and influences behaviors such as conflict resolution and proactive communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves mutual respect and understanding, enhancing collaboration.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # This trait may lead to withdrawal or reduced communication in response to negativity.
      negative: 0.7,
      # Conflict may cause this trait to seek compromise or disengage if unresolved.
      conflict: 0.6
    },
    team_size: %{
      # Smaller teams may enhance this trait, promoting active participation.
      small: 1.2,
      # Baseline
      medium: 1.0,
      # Larger teams may dilute individual contributions, affecting collaboration.
      large: 0.8,
      # Remote work might challenge communication, slightly reducing collaboration.
      remote: 0.9
    },
    task_complexity: %{
      # Simpler tasks encourage cohesive effort and shared understanding.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may require more individual focus, reducing collaboration.
      complex: 0.9,
      # Ambiguity can lead to confusion and misalignment, affecting collaboration.
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :collaborative_work,
    base_strength: 70,
    description: """
    The Collaborative Work trait signifies a strong preference for working in teams, valuing collective achievement over individual recognition.
    It influences behaviors such as open communication, empathy, and adaptability, promoting an inclusive and supportive work environment.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Motivational.TeamOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Individualism,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Behavioral.SolitaryWork
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :team_dynamics,
      :communication_efficiency,
      :conflict_resolution,
      :empathy_expression,
      :adaptability_to_change
    ],
    prompt_instructions: """
    Express the Collaborative Work trait by emphasizing teamwork and shared goals.

    Specifically:
    - Maintain a supportive and inclusive tone
    - Use language that emphasizes collective efforts and achievements
    - Frame messages from a group perspective, highlighting team benefits
    - Show empathy and understanding in all interactions
    - Approach interactions with a focus on building consensus and cooperation
    """,
    state: [
      team_dynamics: 0.75,
      communication_efficiency: 0.7,
      conflict_resolution: 0.65,
      empathy_expression: 0.8,
      adaptability_to_change: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_team_project}) do
    # A successful team project enhances the Collaborative Work trait by boosting team dynamics and communication.
    %__MODULE__{
      state
      | team_dynamics: min(1.0, state.team_dynamics + 0.1),
        communication_efficiency: min(1.0, state.communication_efficiency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_conflict}) do
    # Team conflict can strain this trait, reducing its effectiveness in conflict resolution and adaptability.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        adaptability_to_change: max(0.2, state.adaptability_to_change - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :remote_collaboration}) do
    # Remote collaboration can challenge communication efficiency and empathy expression.
    %__MODULE__{
      state
      | communication_efficiency: max(0.2, state.communication_efficiency - 0.1),
        empathy_expression: max(0.2, state.empathy_expression - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    team_dynamics = Map.get(state, :team_dynamics, 0.75)
    communication_efficiency = Map.get(state, :communication_efficiency, 0.7)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.65)

    """
    Express collaborative_work by focusing on teamwork and collective success.

    Specifically:
    - Encourage open dialogue to enhance team dynamics and build trust
    - Use clear and concise language to improve communication efficiency
    - Approach conflicts with a problem-solving mindset to foster resolution
    - Maintain empathy in all interactions to strengthen team bonds
    - Adapt to changes with flexibility to support team objectives
    """
  end
end
