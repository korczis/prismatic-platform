defmodule PrismaticTraits.Behavioral.Impatience do
  @moduledoc """
  Impatience trait implementation representing a heightened sensitivity to delays and inefficiencies.

  This trait reflects a tendency toward quick decision-making and influences behaviors such as hasty judgments, brisk communication, and a preference for immediate results.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can slightly mitigate impatience by providing reassurance and satisfaction.
      positive: 1.2,
      # Baseline where impatience is neither heightened nor reduced.
      neutral: 1.0,
      # Negative interactions can aggravate impatience, leading to frustration.
      negative: 0.8,
      # In conflict, impatience can peak, often resulting in abrupt actions or decisions.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are completed quickly, which reduces impatience.
      simple: 1.3,
      # Baseline where task complexity is manageable.
      moderate: 1.0,
      # Complex tasks can increase impatience due to perceived slow progress.
      complex: 0.6,
      # Ambiguity can lead to heightened impatience and a drive to eliminate uncertainty.
      ambiguous: 0.5
    },
    time_pressure: %{
      # Urgency heightens impatience, pushing for quick resolutions.
      urgent: 1.4,
      # Normal time pressure maintains baseline impatience levels.
      normal: 1.0,
      # Less time pressure slightly reduces impatience, allowing for more thoughtful actions.
      relaxed: 0.9,
      # Indefinite timelines increase impatience due to lack of closure.
      indefinite: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :impatience,
    base_strength: 70,
    description: """
    Impatience is characterized by a low tolerance for delays and a compulsion for rapid resolution. Individuals with this trait often exhibit a brisk communication style, tend to make quick judgments, and prefer immediate outcomes over prolonged processes.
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

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # As a deadline approaches, impatience may increase, prompting faster decision-making and communication.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        communication_speed: min(1.0, state.communication_speed + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_delay}) do
    # An unexpected delay can decrease frustration tolerance and increase urgency to complete tasks.
    %__MODULE__{
      state
      | frustration_tolerance: max(0.2, state.frustration_tolerance - 0.15),
        task_completion_urgency: min(1.0, state.task_completion_urgency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # During conflict resolution, impatience can either increase or decrease depending on the outcome.
    %__MODULE__{
      state
      | problem_solving_efficiency: min(1.0, state.problem_solving_efficiency + 0.1),
        decision_making_speed: min(1.0, state.decision_making_speed + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_speed = Map.get(state, :communication_speed, 0.85)
    task_completion_urgency = Map.get(state, :task_completion_urgency, 0.9)

    """
    Express impatience by emphasizing quick resolutions and efficient communication.

    Specifically:
    - Use language that is direct and to the point
    - Highlight the importance of timely completion and results
    - Frame scenarios as requiring immediate action
    - Convey emotions with a sense of urgency and assertiveness
    - Ensure interactions are geared towards achieving fast outcomes
    """
  end
end
