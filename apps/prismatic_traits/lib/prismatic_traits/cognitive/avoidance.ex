defmodule PrismaticTraits.Cognitive.Avoidance do
  @moduledoc """
  Avoidance trait implementation representing a tendency to steer clear of challenging, risky, or uncomfortable situations.

  This trait reflects a tendency toward caution and risk aversion, influencing behaviors such as procrastination, hesitance in decision-making, and avoidance of conflict or confrontation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly reducing avoidance.
      positive: 1.1,
      # Baseline where avoidance is neither encouraged nor discouraged.
      neutral: 1.0,
      # Negative interactions can heighten avoidance due to increased discomfort.
      negative: 0.9,
      # During conflict, avoidance tendencies are amplified as escape is sought.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks are less likely to trigger avoidance behaviors.
      simple: 0.9,
      # Baseline for tasks of moderate complexity.
      moderate: 1.0,
      # Complex tasks increase avoidance due to perceived difficulty.
      complex: 1.2,
      # Overwhelming tasks significantly heighten avoidance to cope with stress.
      overwhelming: 1.3
    },
    social_environment: %{
      # Supportive environments reduce the tendency to avoid.
      supportive: 0.8,
      # Neutral environments maintain baseline avoidance levels.
      indifferent: 1.0,
      # Critical environments increase avoidance due to fear of judgment.
      critical: 1.2,
      # Hostile environments greatly increase avoidance as a protective measure.
      hostile: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :avoidance,
    # Reflects a strong baseline intensity for avoidance behaviors.
    base_strength: 70,
    description: """
    The cognitive avoidance trait signifies a predisposition to sidestep challenges and discomfort.
    Individuals with this trait often exhibit procrastination, a preference for the familiar, and an aversion to risk.
    This trait influences decision-making processes, often leading to delayed actions and missed opportunities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.Analysis,
      PrismaticTraits.Cognitive.Introspection
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Confidence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :emotional_regulation,
      :conflict_resolution,
      :time_management
    ],
    prompt_instructions: """
    Express cognitive avoidance with a focus on caution and meticulous planning.

    Specifically:
    - Use a reserved and contemplative tone
    - Opt for careful and deliberate word choice
    - Frame scenarios from a perspective of minimizing risk
    - Convey emotions subtly, with a focus on caution
    - Approach interactions with a preference for indirect communication
    """,
    state: [
      avoidance_level: 0.7,
      decision_hesitance: 0.8,
      risk_aversion: 0.75,
      comfort_seeking: 0.85
    ]

  @impl true
  def handle_event(state, %{type: :challenge_encountered}) do
    # Encountering a challenge tends to increase avoidance as the individual seeks to evade difficult situations.
    %__MODULE__{
      state
      | avoidance_level: min(1.0, state.avoidance_level + 0.1),
        decision_hesitance: min(1.0, state.decision_hesitance + 0.1)
    }
  end

  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback can reduce avoidance tendencies by boosting confidence and perceived support.
    %__MODULE__{
      state
      | avoidance_level: max(0.5, state.avoidance_level - 0.1),
        decision_hesitance: max(0.5, state.decision_hesitance - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations typically amplify avoidance behaviors as a protective response.
    %__MODULE__{
      state
      | avoidance_level: min(1.0, state.avoidance_level + 0.15),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # A supportive environment can lower avoidance by providing safety and reassurance.
    %__MODULE__{
      state
      | comfort_seeking: max(0.5, state.comfort_seeking - 0.1),
        risk_aversion: max(0.5, state.risk_aversion - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    avoidance_level = Map.get(state, :avoidance_level, 0.7)
    decision_hesitance = Map.get(state, :decision_hesitance, 0.8)

    """
    Express cognitive avoidance by emphasizing strategic slowness and risk mitigation.

    Specifically:
    - Employ a hesitant and thoughtful tone
    - Use language that reflects careful consideration and planning
    - Highlight the importance of avoiding unnecessary risks
    - Demonstrate a preference for safe, tested paths
    - Engage in interactions with a focus on listening and observing rather than leading
    """
  end
end
