defmodule PrismaticTraits.Emotional.Regulation do
  @moduledoc """
  Regulation trait implementation representing an individual's ability to manage and modulate their emotional responses effectively.

  This trait reflects a tendency toward emotional stability, adaptability, and resilience and influences behaviors such as maintaining composure in stressful situations, effectively managing stress, and responding constructively to feedback.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance emotional regulation by reinforcing calmness and control.
      positive: 1.2,
      # Baseline level of regulation without external influence.
      neutral: 1.0,
      # Negative interactions challenge emotional regulation, potentially leading to stress or frustration.
      negative: 0.8,
      # During conflict, regulation is tested, requiring greater effort to maintain calm.
      conflict: 0.7
    },
    environment: %{
      # A supportive environment bolsters emotional regulation by reducing stressors.
      supportive: 1.3,
      # Chaotic environments make regulation difficult, potentially overwhelming the individual.
      chaotic: 0.6,
      # A stable environment provides a neutral ground for maintaining regulation.
      stable: 1.0,
      # Unpredictability challenges the ability to remain emotionally steady.
      unpredictable: 0.7
    },
    stress_level: %{
      # Low stress levels allow for optimal emotional regulation and decision-making.
      low: 1.4,
      # Moderate stress is manageable and does not significantly disrupt regulation.
      moderate: 1.0,
      # High stress requires more effort to regulate emotions effectively.
      high: 0.5,
      # Extreme stress may overwhelm the regulation mechanisms, leading to emotional outbursts.
      extreme: 0.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :regulation,
    base_strength: 75,
    description: """
    Emotional regulation represents the capacity to manage and modulate one's emotional responses to external stimuli. It is crucial in maintaining composure under stress, adapting to changes, and responding constructively to feedback. It influences behaviors such as stress management, resilience, and the ability to remain calm during conflict.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Behavioral.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.ConflictSeeking,
      PrismaticTraits.Behavioral.Inflexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_resilience,
      :composure_under_pressure,
      :adaptive_response,
      :constructive_feedback_handling
    ],
    prompt_instructions: """
    Express regulation by maintaining a balanced and steady demeanor, even in challenging situations.

    Specifically:
    - Use calm and measured language, avoiding emotionally charged or extreme expressions
    - Choose words that reflect stability and control
    - Frame thoughts from a perspective of balance and moderation
    - Express emotions with restraint and consideration
    - Approach interactions with patience and an openness to understanding
    """,
    state: [
      stress_management: 0.8,
      emotional_resilience: 0.7,
      composure_under_pressure: 0.75,
      adaptive_response: 0.7,
      constructive_feedback_handling: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the ability to handle stress and maintain composure, increasing regulation capacity.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations challenge regulation, reducing the ability to manage stress and maintain composure.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        composure_under_pressure: max(0.2, state.composure_under_pressure - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Conflict requires increased effort in regulation, potentially straining emotional resilience.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        adaptive_response: max(0.2, state.adaptive_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment strengthens emotional regulation, enhancing resilience and adaptive capacity.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.2),
        adaptive_response: min(1.0, state.adaptive_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.7)
    composure_under_pressure = Map.get(state, :composure_under_pressure, 0.75)

    """
    Express emotional regulation by focusing on maintaining stability and balance.

    Specifically:
    - Use language that conveys calmness and control
    - Emphasize patience and a balanced approach to challenges
    - Frame responses to emphasize resilience and adaptability
    - Demonstrate composure, especially in high-pressure situations
    - Engage with others empathetically and constructively
    """
  end
end
