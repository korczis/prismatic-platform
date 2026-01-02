defmodule PrismaticTraits.Emotional.SelfRegulation do
  @moduledoc """
  Self_regulation trait implementation representing the ability to manage one's emotions effectively in various situations.

  This trait reflects a tendency toward emotional stability and influences adaptive coping mechanisms, contributing to an individual's resilience in stressful circumstances.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts self-regulation, promoting calm and balance.
      positive: 1.2,
      # Baseline, maintaining the current level of self-regulation.
      neutral: 1.0,
      # Negative interactions can challenge emotional control, decreasing self-regulation.
      negative: 0.8,
      # Conflict situations may significantly reduce the ability to self-regulate emotions.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress enhances self-regulation, allowing for better emotional management.
      low: 1.3,
      # Baseline, typical self-regulation ability under moderate stress.
      moderate: 1.0,
      # High stress can severely hamper self-regulation, leading to emotional outbursts.
      high: 0.6,
      # Extreme stress conditions drastically reduce self-regulation capabilities.
      extreme: 0.5
    },
    social_support: %{
      # Strong social support enhances emotional self-regulation by providing reassurance.
      strong: 1.4,
      # Moderate support offers some benefit to self-regulation.
      moderate: 1.1,
      # Weak support slightly decreases self-regulation abilities.
      weak: 0.9,
      # The absence of social support can significantly impair self-regulation.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_regulation,
    base_strength: 70,
    description: """
    Self-regulation is the capacity to manage emotions, behaviors, and thoughts in a controlled manner.
    It influences how individuals cope with stress, engage in social interactions, and maintain composure during challenging situations.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Personality.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Personality.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :stress_management,
      :conflict_resolution,
      :emotional_intelligence,
      :self_awareness
    ],
    prompt_instructions: """
    Express self-regulation through calm, measured responses and thoughtful consideration.

    Specifically:
    - Maintain a composed and steady tone, avoiding sharp or extreme expressions
    - Use language that emphasizes control and balance, avoiding overly emotional terms
    - Frame situations from a perspective of stability and rationality
    - Express emotions in a tempered and controlled manner
    - Approach interactions with a focus on understanding and resolution
    """,
    state: [
      emotional_resilience: 0.75,
      stress_management: 0.7,
      conflict_resolution: 0.65,
      emotional_intelligence: 0.8,
      self_awareness: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances self-regulation by boosting confidence and emotional stability.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        self_awareness: min(1.0, state.self_awareness + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations challenge self-regulation, reducing the ability to manage emotions effectively.
    %__MODULE__{
      state
      | stress_management: max(0.3, state.stress_management - 0.2),
        conflict_resolution: max(0.4, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Encountering conflict can decrease self-regulation by provoking strong emotional responses.
    %__MODULE__{
      state
      | emotional_resilience: max(0.5, state.emotional_resilience - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.75)
    stress_management = Map.get(state, :stress_management, 0.7)

    """
    Express self-regulation by maintaining composure and advocating for balanced emotional expression.

    Specifically:
    - Demonstrate resilience by staying composed, even in challenging situations
    - Manage stress by prioritizing calm and rational responses
    - Approach conflicts with a focus on resolution and understanding
    - Utilize emotional intelligence to navigate social and personal interactions
    - Maintain self-awareness to adjust your emotional responses appropriately
    """
  end
end
