defmodule PrismaticTraits.Behavioral.Resilient do
  @moduledoc """
  Resilient trait implementation representing the capacity to recover quickly from difficulties and adapt to change.

  This trait reflects a tendency toward persistence, adaptability, and emotional strength, and influences how individuals respond to stress, recover from setbacks, and maintain composure under pressure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the resilient trait, providing reinforcement and support.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions test resilience, requiring emotional strength to maintain equilibrium.
      negative: 0.8,
      # During conflict, resilience is challenged, necessitating adaptability and composure.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress environments allow resilience to be maintained with ease.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress tests the limits of resilience, requiring significant effort to manage.
      high: 0.6,
      # Extreme stress situations push resilience to its boundaries, requiring deep emotional resources.
      extreme: 0.5
    },
    support_system: %{
      # A strong support system enhances resilience, providing a foundation of security and encouragement.
      strong: 1.3,
      # Baseline
      moderate: 1.0,
      # A weak support system challenges resilience, necessitating self-reliance.
      weak: 0.7,
      # The absence of support severely tests resilience, demanding self-sufficiency and internal resolve.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :resilient,
    # Reflects a strong baseline intensity for resilience
    base_strength: 75,
    description: """
    The Resilient trait is characterized by the ability to endure and thrive amidst adversity.
    It influences behaviors such as perseverance, adaptability, and emotional regulation, enabling individuals to navigate challenges effectively.
    Resilient individuals often exhibit a calm demeanor, positive outlook, and proactive problem-solving approach.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :problem_solving,
      :stress_management,
      :adaptability,
      :perseverance
    ],
    prompt_instructions: """
    Express resilience by demonstrating calm and steady composure.

    Specifically:
    - Maintain a supportive and optimistic tone
    - Use language that conveys strength and stability
    - Frame situations as opportunities for growth and learning
    - Express emotions with control and maturity
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_regulation: 0.8,
      adaptability: 0.75,
      perseverance: 0.85,
      stress_response: 0.7,
      problem_solving_ability: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement boosts resilience, enhancing emotional regulation and problem-solving ability.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving_ability: min(1.0, state.problem_solving_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :adverse_challenge}) do
    # Adverse challenges test resilience, requiring increased perseverance and adaptability.
    %__MODULE__{
      state
      | perseverance: min(1.0, state.perseverance + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :sustained_stress}) do
    # Sustained stress can decrease resilience, affecting stress response and emotional regulation.
    %__MODULE__{
      state
      | stress_response: max(0.2, state.stress_response - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_absence}) do
    # The absence of support challenges resilience, impacting adaptability and perseverance.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.1),
        perseverance: max(0.2, state.perseverance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    adaptability = Map.get(state, :adaptability, 0.75)
    perseverance = Map.get(state, :perseverance, 0.85)

    """
    Demonstrate resilience by maintaining a calm and composed demeanor.

    Specifically:
    - Emotional regulation is key; ensure your tone reflects stability and strength.
    - Adaptability should be emphasized by showing flexibility and openness to change.
    - Highlight perseverance by framing challenges as opportunities for growth.
    - Express emotions with measured control and maturity.
    - Engage in interactions with patience, understanding, and a supportive attitude.
    """
  end
end
