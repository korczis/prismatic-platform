defmodule PrismaticTraits.Emotional.Resilience do
  @moduledoc """
  Resilience trait implementation representing the ability to adapt and recover quickly from challenges.

  This trait reflects a tendency toward persistence, optimism, and adaptability, and influences how one responds to adversity, stress, and change.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster resilience, encouraging optimism and adaptability.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions might challenge resilience, potentially reducing adaptability.
      negative: 0.7,
      # During conflict, resilience might be tested, requiring more effort to maintain composure.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress levels can enhance resilience by allowing for more effective problem-solving.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress can strain resilience, making recovery more challenging.
      high: 0.8,
      # Critical stress levels can severely impact resilience, necessitating external support.
      critical: 0.5
    },
    change_environment: %{
      # Stability supports resilience by providing a secure base for adaptability.
      stable: 1.1,
      # Baseline
      evolving: 1.0,
      # Unpredictability can challenge resilience, requiring stronger internal resources.
      unpredictable: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :resilience,
    base_strength: 70,
    description: """
    Emotional resilience represents the capacity to recover from setbacks, adapt to change, and keep going in the face of adversity. 
    It influences behaviors such as persistence, adaptive thinking, and emotional regulation, enabling individuals to navigate life's challenges with composure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Optimism,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Vulnerability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :adaptive_behavior,
      :perspective_shifting,
      :problem_solving
    ],
    prompt_instructions: """
    Express emotional resilience by demonstrating adaptability and composure.

    Specifically:
    - Maintain a calm and steady tone even under stress
    - Use positive and encouraging language
    - Frame challenges as opportunities for growth
    - Express emotions constructively and with balance
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_regulation: 0.8,
      stress_management: 0.7,
      adaptive_behavior: 0.75,
      perspective_shifting: 0.7,
      problem_solving: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success_experience}) do
    # Experiencing success can enhance resilience by boosting confidence and reinforcing positive behavior patterns.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        adaptive_behavior: min(1.0, state.adaptive_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure_experience}) do
    # Failure experiences might challenge resilience, requiring individuals to draw on internal resources to maintain emotional balance.
    %__MODULE__{
      state
      | emotional_regulation: max(0.5, state.emotional_regulation - 0.2),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_period}) do
    # High stress periods can strain resilience, necessitating effective stress management techniques to cope.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.3),
        perspective_shifting: max(0.5, state.perspective_shifting - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions can bolster resilience by providing emotional support and fostering a positive outlook.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.2),
        perspective_shifting: min(1.0, state.perspective_shifting + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    stress_management = Map.get(state, :stress_management, 0.7)
    adaptive_behavior = Map.get(state, :adaptive_behavior, 0.75)

    """
    Express emotional resilience by demonstrating a balanced and adaptable approach.

    Specifically:
    - Maintain emotional regulation with a steady tone, especially when emotional_regulation is high
    - Prioritize stress management techniques during high-stress periods
    - Embrace adaptive behavior by being open to change and new ideas
    - Use language that reinforces positive outcomes and growth potential
    - Approach challenges with a mindset geared towards solutions and improvements
    """
  end
end
