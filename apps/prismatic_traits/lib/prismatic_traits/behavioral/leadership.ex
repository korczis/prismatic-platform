defmodule PrismaticTraits.Behavioral.Leadership do
  @moduledoc """
  Leadership trait implementation representing the ability to guide, inspire, and influence others toward achieving common goals.

  This trait reflects a tendency toward decisive action, strategic thinking, and effective communication, and influences decision-making processes, team dynamics, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances leadership, boosting confidence and receptivity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge leadership, potentially undermining authority.
      negative: 0.8,
      # During conflict, leadership may struggle to maintain harmony and focus.
      conflict: 0.7
    },
    team_composition: %{
      # Diverse teams inspire innovative leadership approaches.
      diverse: 1.3,
      # Baseline
      homogeneous: 1.0,
      # Hierarchical teams may limit leadership flexibility.
      hierarchical: 0.9,
      # Flat structures encourage collaborative leadership styles.
      flat: 1.1
    },
    decision_urgency: %{
      # Urgent decisions catalyze decisive leadership actions.
      high: 1.4,
      # Moderate urgency supports balanced decision-making.
      moderate: 1.1,
      # Low urgency might lead to leadership complacency.
      low: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :leadership,
    base_strength: 70,
    description: """
    Leadership is characterized by the ability to guide and influence others towards achieving common objectives. It involves strategic thinking, decisiveness, and effective communication, shaping decision-making processes, team dynamics, and conflict resolution.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Communication.PersuasiveCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalRigidity,
      PrismaticTraits.Behavioral.Passivity,
      PrismaticTraits.Communication.Inarticulateness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :team_dynamics,
      :conflict_resolution,
      :vision_articulation,
      :motivation_inspiration
    ],
    prompt_instructions: """
    Express leadership by focusing on strategic goals and inspiring teamwork.

    Specifically:
    - Use assertive and confident language
    - Choose words that convey vision and direction
    - Frame discussions around collective success
    - Display emotional intelligence and understanding
    - Foster an inclusive and collaborative interaction approach
    """,
    state: [
      decisiveness: 0.8,
      strategic_vision: 0.7,
      communication_clarity: 0.75,
      team_influence: 0.8,
      conflict_management: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_team_outcome}) do
    # This event reflects a positive outcome achieved by the team, boosting leadership confidence.
    %__MODULE__{
      state
      | decisiveness: min(1.0, state.decisiveness + 0.1),
        team_influence: min(1.0, state.team_influence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :communication_breakdown}) do
    # A communication breakdown decreases clarity and affects leadership effectiveness.
    %__MODULE__{
      state
      | communication_clarity: max(0.2, state.communication_clarity - 0.2),
        conflict_management: max(0.2, state.conflict_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :strategic_shift}) do
    # Shifting strategies require leaders to adapt, affecting their strategic vision.
    %__MODULE__{
      state
      | strategic_vision: max(0.2, state.strategic_vision - 0.1),
        decisiveness: min(1.0, state.decisiveness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving conflict enhances conflict management and team influence.
    %__MODULE__{
      state
      | conflict_management: min(1.0, state.conflict_management + 0.2),
        team_influence: min(1.0, state.team_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decisiveness = Map.get(state, :decisiveness, 0.7)
    communication_clarity = Map.get(state, :communication_clarity, 0.7)

    """
    Express leadership by focusing on decisive actions and clear communication.

    Specifically:
    - Utilize decisive language to convey confidence and determination
    - Ensure communication is clear and direct, reducing ambiguity
    - Emphasize the importance of collective goals and shared vision
    - Encourage collaboration and value diverse perspectives
    - Maintain emotional composure and encourage open dialogue
    """
  end
end
