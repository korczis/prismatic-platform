defmodule PrismaticTraits.Behavioral.Persistence do
  @moduledoc """
  Persistence trait implementation representing a steadfast commitment to goals and resilience in the face of challenges.

  This trait reflects a tendency toward unwavering determination and influences how individuals maintain focus and motivation even when obstacles arise.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the determination, boosting persistence.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish persistence but not significantly.
      negative: 0.9,
      # Conflict challenges persistence, requiring more effort to maintain focus.
      conflict: 0.7
    },
    task_difficulty: %{
      # Easy tasks maintain persistence at the baseline level.
      easy: 1.0,
      # Moderate tasks slightly enhance persistence as they provide mild challenges.
      moderate: 1.1,
      # Hard tasks significantly boost persistence as individuals rise to the challenge.
      hard: 1.3,
      # Overwhelming tasks can decrease persistence due to potential discouragement.
      overwhelming: 0.8
    },
    emotional_state: %{
      # A calm state enhances persistence by providing mental clarity.
      calm: 1.2,
      # Stress can reduce persistence by causing distractions.
      stressed: 0.9,
      # Motivation greatly boosts persistence, increasing focus and dedication.
      motivated: 1.4,
      # Apathy significantly decreases persistence as it undermines engagement.
      apathetic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :persistence,
    base_strength: 70,
    description: """
    Persistence represents a person's ability to maintain effort and determination towards achieving goals despite challenges and setbacks.
    It influences behaviors such as consistent effort, resilience in the face of failure, and a focus on long-term objectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Behavioral.Discipline
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Behavioral.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_orientation,
      :stress_management,
      :time_management,
      :focus_maintenance,
      :motivation_sustainability
    ],
    prompt_instructions: """
    Express persistence through a narrative of resilience and determination.

    Specifically:
    - Use a firm, assertive tone that conveys confidence
    - Opt for language that emphasizes commitment and follow-through
    - Frame situations as opportunities to demonstrate resolve
    - Express emotions with a focus on overcoming obstacles
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      goal_orientation: 0.85,
      stress_management: 0.75,
      time_management: 0.8,
      focus_maintenance: 0.9,
      motivation_sustainability: 0.88
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achieved_milestone}) do
    # Achieving a milestone reinforces persistence by boosting motivation and focus.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.1),
        motivation_sustainability: min(1.0, state.motivation_sustainability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_setback}) do
    # Facing a setback tests persistence, potentially lowering focus but can increase resilience over time.
    %__MODULE__{
      state
      | focus_maintenance: max(0.7, state.focus_maintenance - 0.15),
        stress_management: min(1.0, state.stress_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_support}) do
    # Receiving support can enhance persistence by improving emotional resilience and motivation.
    %__MODULE__{
      state
      | motivation_sustainability: min(1.0, state.motivation_sustainability + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encountered_distraction}) do
    # Distractions can temporarily decrease persistence by reducing focus and time management.
    %__MODULE__{
      state
      | focus_maintenance: max(0.6, state.focus_maintenance - 0.2),
        time_management: max(0.7, state.time_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_orientation = Map.get(state, :goal_orientation, 0.85)
    _stress_management = Map.get(state, :stress_management, 0.75)
    focus_maintenance = Map.get(state, :focus_maintenance, 0.9)
    motivation_sustainability = Map.get(state, :motivation_sustainability, 0.88)

    """
    Express persistence through consistent dedication and resilience.

    Specifically:
    - Maintain a clear focus on end goals, emphasizing goal-oriented thinking
    - Demonstrate high levels of motivation and sustained effort, particularly in challenging scenarios
    - Communicate with a strong sense of purpose and resolve
    - Navigate obstacles by adapting strategies without losing sight of objectives
    """
  end
end
