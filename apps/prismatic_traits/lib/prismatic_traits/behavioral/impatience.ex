defmodule PrismaticTraits.Behavioral.Impatience do
  @moduledoc """
  Impatience trait implementation representing a heightened sensitivity to delays and inefficiencies.

  This trait reflects a tendency toward quick decision-making and influences behaviors such as hasty judgments, brisk communication, and a preference for immediate results. Impatience is characterized by a low tolerance for delays and a compulsion for rapid resolution. Individuals with this trait often exhibit a brisk communication style, tend to make quick judgments, and prefer immediate outcomes over prolonged processes.
  """

  @default_context_modifiers %{
    time_pressure: %{
      low: 0.8,
      moderate: 1.0,
      high: 1.3,
      extreme: 1.5
    },
    task_complexity: %{
      simple: 1.2,
      moderate: 1.0,
      complex: 0.7,
      overwhelming: 0.5
    },
    progress_rate: %{
      fast: 0.9,
      normal: 1.0,
      slow: 1.4,
      stalled: 1.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :impatience,
    base_strength: 75,
    description: """
    Impatience trait representing a heightened sensitivity to delays and inefficiencies.
    It influences decision making, communication speed, frustration tolerance, task completion urgency, and problem solving efficiency.
    Individuals with high impatience tend to use direct and assertive language, approach interactions with focus on quick results and efficiency.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Decisiveness,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Personality.Extroversion
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Personality.Introversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_speed,
      :frustration_tolerance,
      :task_completion_urgency,
      :problem_solving_efficiency
    ],
    prompt_instructions: """
    Express impatience clearly and concisely, focusing on achieving immediate outcomes.

    Specifically:
    - Use direct and assertive language
    - Choose words that convey urgency and necessity
    - Frame situations as needing immediate attention and resolution
    - Express emotions with intensity, particularly frustration or urgency
    - Approach interactions with a focus on quick results and efficiency
    """,
    state: [
      decision_making_speed: 0.8,
      communication_speed: 0.85,
      frustration_tolerance: 0.4,
      task_completion_urgency: 0.9,
      problem_solving_efficiency: 0.75
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :deadline_approaching}) do
    # As a deadline approaches, impatience may increase, prompting faster decision-making and communication.
    %{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        communication_speed: min(1.0, state.communication_speed + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_delay}) do
    # An unexpected delay can decrease frustration tolerance and increase urgency to complete tasks.
    %{
      state
      | frustration_tolerance: max(0.2, state.frustration_tolerance - 0.15),
        task_completion_urgency: min(1.0, state.task_completion_urgency + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_resolution}) do
    # During conflict resolution, impatience can either increase or decrease depending on the outcome.
    %{
      state
      | problem_solving_efficiency: min(1.0, state.problem_solving_efficiency + 0.1),
        decision_making_speed: min(1.0, state.decision_making_speed + 0.05)
    }
  end

  def handle_event(state, _), do: state
end
