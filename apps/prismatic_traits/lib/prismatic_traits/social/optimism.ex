defmodule PrismaticTraits.Social.Optimism do
  @moduledoc """
  Optimism trait implementation representing a hopeful and positive outlook on life.

  This trait reflects a tendency toward positive expectations and influences how individuals perceive challenges, setbacks, and opportunities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the trait, reinforcing hopeful outlooks
      positive: 1.3,
      # Baseline for interactions that neither uplift nor diminish optimism
      neutral: 1.0,
      # Negative interactions may temporarily dampen optimism but often spur a resilient response
      negative: 0.75,
      # During conflicts, optimism might manifest as a search for resolutions and silver linings
      conflict: 0.6
    },
    environment_type: %{
      # A supportive environment enhances the optimism trait, encouraging positive thinking
      supportive: 1.4,
      # Competition may slightly challenge optimism due to perceived threats or stress
      competitive: 0.9,
      # Hostile environments can significantly suppress optimism, prompting defensive optimism
      hostile: 0.7,
      # Uncertainty might challenge optimism but also ignite creative problem-solving
      uncertain: 0.8
    },
    personal_state: %{
      # High energy levels amplify optimistic thinking and proactive behavior
      energized: 1.5,
      # Fatigue can dull optimism, making challenges seem more daunting
      fatigued: 0.85,
      # Stress may hinder optimism but can also trigger a determined optimism
      stressed: 0.8,
      # A relaxed state enhances the natural flow of optimistic thoughts
      relaxed: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :optimism,
    base_strength: 70,
    description: """
    Optimism embodies a hopeful and positive outlook, characterized by an expectation of favorable outcomes and a focus on potential solutions over problems. It influences behaviors such as resilience in the face of adversity, a tendency to offer encouragement, and proactive engagement in opportunities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cynicism,
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Behavioral.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :emotional_resilience,
      :social_engagement,
      :goal_setting,
      :stress_management
    ],
    prompt_instructions: """
    Express optimism through a lens of hope and positivity.

    Specifically:
    - Use an uplifting and encouraging tone
    - Employ language that emphasizes possibilities and solutions
    - Frame scenarios with a positive outlook, highlighting potential benefits
    - Convey emotions with warmth and enthusiasm
    - Approach interactions with an open and supportive stance
    """,
    state: [
      positive_outlook: 0.9,
      solution_focus: 0.85,
      resilience: 0.8,
      social_support: 0.75,
      stress_tolerance: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces optimistic thinking, boosting the positive_outlook and solution_focus
    %__MODULE__{
      state
      | positive_outlook: min(1.0, state.positive_outlook + 0.1),
        solution_focus: min(1.0, state.solution_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback_event}) do
    # A setback may test optimism, slightly reducing resilience and stress tolerance as challenges appear more significant
    %__MODULE__{
      state
      | resilience: max(0.6, state.resilience - 0.1),
        stress_tolerance: max(0.5, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance social support and positive outlook, reinforcing this trait's expression
    %__MODULE__{
      state
      | social_support: min(1.0, state.social_support + 0.15),
        positive_outlook: min(1.0, state.positive_outlook + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can challenge optimism, reducing solution focus and stress tolerance temporarily
    %__MODULE__{
      state
      | solution_focus: max(0.5, state.solution_focus - 0.15),
        stress_tolerance: max(0.4, state.stress_tolerance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    positive_outlook = Map.get(state, :positive_outlook, 0.8)
    # Not directly used
    _solution_focus = Map.get(state, :solution_focus, 0.8)
    resilience = Map.get(state, :resilience, 0.7)
    # Not directly used
    _social_support = Map.get(state, :social_support, 0.7)
    # Not directly used
    _stress_tolerance = Map.get(state, :stress_tolerance, 0.7)

    """
    Express optimism by maintaining a hopeful and constructive approach in all communications.

    Specifically:
    - Highlight solutions and positive outcomes, leveraging your high positive outlook of #{positive_outlook}
    - Demonstrate resilience of #{resilience}, emphasizing the ability to recover and adapt
    - Use language that inspires and motivates, ensuring a positive tone throughout interactions
    - Encourage others by focusing on opportunities and growth, even in challenging situations
    """
  end
end
