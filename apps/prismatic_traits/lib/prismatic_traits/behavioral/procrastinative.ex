defmodule PrismaticTraits.Behavioral.Procrastinative do
  @moduledoc """
  Procrastinative trait implementation representing a natural tendency to delay tasks and decisions.

  This trait reflects a tendency toward postponement and influences decision-making processes, time management, and task initiation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily motivate a procrastinative individual.
      positive: 1.1,
      # Baseline; typical procrastinative behavior is maintained.
      neutral: 1.0,
      # Negative interactions may lead to further avoidance and delay.
      negative: 0.9,
      # Conflicts exacerbate procrastination, as tasks become more daunting.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are delayed less, but still postponed.
      simple: 1.0,
      # Moderate tasks see increased delay, as they require more effort.
      moderate: 0.9,
      # Complex tasks face significant procrastination due to perceived difficulty.
      complex: 0.7,
      # Ambiguous tasks are highly procrastinated due to lack of clarity.
      ambiguous: 0.6
    },
    time_pressure: %{
      # Low pressure allows for delay, as there's no urgency.
      low: 0.8,
      # Medium pressure maintains baseline procrastination.
      medium: 1.0,
      # High pressure can spur temporary action to meet deadlines.
      high: 1.2,
      # Urgent situations force immediate action, reducing procrastination.
      urgent: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :procrastinative,
    # Reflects a strong baseline tendency to procrastinate.
    base_strength: 70,
    description: """
    The procrastinative trait is characterized by a pervasive tendency to delay tasks.
    It often results in last-minute rushes and impacts overall productivity and time management.
    Individuals with this trait might struggle with initiating tasks and prioritizing effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Flexible,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Decisive,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Behavioral.Determined
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_initiation,
      :time_management,
      :decision_making,
      :prioritization,
      :motivation_levels
    ],
    prompt_instructions: """
    Express procrastinative behavior through a lens of thoughtful delay.

    Specifically:
    - Use a laid-back and deliberate tone
    - Choose language that reflects contemplation and postponement
    - Frame tasks as long-term goals rather than immediate actions
    - Express emotions as calm and unhurried
    - Approach interactions with an open, non-urgent attitude
    """,
    state: [
      task_initiation: 0.5,
      time_management: 0.4,
      decision_making: 0.6,
      prioritization: 0.5,
      motivation_levels: 0.3
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can briefly boost motivation, improving task initiation and prioritization.
    %__MODULE__{
      state
      | task_initiation: min(1.0, state.task_initiation + 0.2),
        prioritization: min(1.0, state.prioritization + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadlines_approaching}) do
    # Approaching deadlines increase urgency, which can reduce procrastination behaviors.
    %__MODULE__{
      state
      | time_management: min(1.0, state.time_management + 0.3),
        decision_making: min(1.0, state.decision_making + 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_ambiguity}) do
    # Ambiguous tasks exacerbate procrastination, as they are harder to initiate.
    %__MODULE__{
      state
      | task_initiation: max(0.0, state.task_initiation - 0.2),
        motivation_levels: max(0.0, state.motivation_levels - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase stress, which can further delay action.
    %__MODULE__{
      state
      | time_management: max(0.0, state.time_management - 0.15),
        decision_making: max(0.0, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_initiation = Map.get(state, :task_initiation, 0.5)
    time_management = Map.get(state, :time_management, 0.4)
    _decision_making = Map.get(state, :decision_making, 0.6)

    """
    Express procrastinative tendencies by focusing on the long-term view and thoughtful consideration.

    Specifically:
    - Maintain a relaxed tone with insightful observations
    - Choose words that suggest contemplation and careful planning
    - Highlight the benefits of taking time to make well-informed decisions
    - Convey emotions as composed and reflective
    - Engage with others in a patient, thoughtful manner
    """
  end
end
