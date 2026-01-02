defmodule PrismaticTraits.Emotional.Resistance do
  @moduledoc """
  Resistance trait implementation representing the ability to withstand emotional stress and maintain composure.

  This trait reflects a tendency toward emotional stability, perseverance, and influences how individuals manage stress and adversity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Individuals with emotional resistance can enhance their resilience through affirming and supportive interactions.
      positive: 1.1,
      # Baseline level of resistance in neutral scenarios.
      neutral: 1.0,
      # Negative interactions may mildly impair emotional resistance as they introduce stress.
      negative: 0.7,
      # Conflict scenarios can significantly challenge emotional resistance, necessitating greater internal management.
      conflict: 0.6
    },
    environment_stability: %{
      # A stable environment enhances emotional resistance by reducing unexpected stressors.
      stable: 1.3,
      # An unstable environment challenges emotional resistance due to unpredictability.
      unstable: 0.8,
      # Chaotic environments severely test emotional resistance, requiring adaptive coping strategies.
      chaotic: 0.6,
      # Supportive environments bolster emotional resistance through encouragement and assurance.
      supportive: 1.4
    },
    personal_health: %{
      # Good health conditions augment emotional resistance by ensuring mental and physical readiness.
      optimal: 1.2,
      # Baseline level of resistance with average health.
      average: 1.0,
      # Poor health can diminish emotional resistance, as physical well-being impacts emotional regulation.
      poor: 0.7,
      # Critical health states heavily impact emotional resistance, necessitating significant energy for coping.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :resistance,
    base_strength: 70,
    description: """
    Emotional resistance represents a person's ability to endure stress and maintain emotional equilibrium under pressure.
    This trait influences behaviors such as calm decision-making, stress management, and the ability to persevere through adversity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Behavioral.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :conflict_resolution,
      :decision_making,
      :perseverance
    ],
    prompt_instructions: """
    Express emotional resistance by emphasizing stability and calmness.

    Specifically:
    - Maintain a tone of reassurance and composure
    - Use language that conveys strength and calm
    - Frame perspectives with a focus on endurance and resolution
    - Exhibit controlled emotional expression
    - Approach interactions with patience and understanding
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.75,
      conflict_resolution: 0.65,
      decision_making: 0.7,
      perseverance: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance emotional resistance by reinforcing positive coping mechanisms.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge emotional resistance by introducing stress, requiring more internal resources to maintain composure.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :health_decline}) do
    # Declining health affects emotional resistance by reducing physical energy available for emotional regulation.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.2),
        perseverance: max(0.2, state.perseverance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can enhance emotional resistance by boosting morale and reinforcing positive self-perception.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        perseverance: min(1.0, state.perseverance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.6)

    """
    Express emotional resistance with an emphasis on maintaining calm and collected composure.

    Specifically:
    - Prioritize clear and thoughtful decision-making processes
    - Demonstrate a steady and patient demeanor in stressful situations
    - Acknowledge emotions without letting them dictate actions
    - Maintain focus on long-term goals and solutions
    - Encourage resilience and adaptability in the face of challenges
    """
  end
end
