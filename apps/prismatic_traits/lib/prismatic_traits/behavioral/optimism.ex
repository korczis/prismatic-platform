defmodule PrismaticTraits.Behavioral.Optimism do
  @moduledoc """
  Optimism trait implementation representing a positive and hopeful outlook on life.

  This trait reflects a tendency toward positivity, resilience, and forward-thinking and influences problem-solving, interpersonal relationships, and stress management.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster optimism, reinforcing hope and positive expectations.
      positive: 1.2,
      # Baseline where optimism is neither enhanced nor diminished.
      neutral: 1.0,
      # Negative interactions challenge optimism, requiring effort to maintain a positive outlook.
      negative: 0.8,
      # Conflict situations tend to test optimism, often resulting in a temporary decline in positive outlook.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels enhance optimism as the individual feels more in control and hopeful.
      low: 1.3,
      # Baseline where stress is manageable, allowing for a stable optimistic perspective.
      medium: 1.0,
      # High stress levels can significantly reduce one's ability to maintain optimism.
      high: 0.6
    },
    goal_progress: %{
      # Being on track with goals boosts optimism, reinforcing the belief in positive outcomes.
      on_track: 1.4,
      # Delays can slightly affect optimism, but resilience often helps maintain a positive outlook.
      delayed: 0.9,
      # Blocked progress can considerably dampen optimism, requiring conscious effort to stay positive.
      blocked: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :optimism,
    base_strength: 70,
    description: """
    This trait embodies a positive and hopeful outlook on life, influencing how individuals approach challenges and opportunities.
    It encourages resilience, proactive problem-solving, and a focus on potential positive outcomes, affecting communication styles by promoting encouraging and supportive interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Pessimism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :stress_management,
      :goal_setting,
      :interpersonal_relationships,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express optimism by focusing on positive potential and encouraging outcomes.

    Specifically:
    - Maintain a hopeful and encouraging tone in all communications
    - Use positive and future-oriented language, emphasizing possibilities
    - Frame situations as opportunities for growth and learning
    - Convey emotions with warmth and positivity
    - Approach interactions with a supportive and understanding demeanor
    """,
    state: [
      hopefulness: 0.8,
      resilience: 0.7,
      positivity: 0.75,
      proactive_attitude: 0.85,
      adaptability: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances optimism, increasing hopefulness and positivity.
    %__MODULE__{
      state
      | hopefulness: min(1.0, state.hopefulness + 0.1),
        positivity: min(1.0, state.positivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback can challenge optimism, reducing hopefulness and resilience.
    %__MODULE__{
      state
      | hopefulness: max(0.3, state.hopefulness - 0.2),
        resilience: max(0.3, state.resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving a goal boosts optimism, increasing positivity and proactive attitude.
    %__MODULE__{
      state
      | positivity: min(1.0, state.positivity + 0.15),
        proactive_attitude: min(1.0, state.proactive_attitude + 0.1)
    }
  end

  @impl true
  def prompt_instructions(state) do
    hopefulness = Map.get(state, :hopefulness, 0.8)
    positivity = Map.get(state, :positivity, 0.75)

    """
    Express optimism by focusing on positive potential and encouraging outcomes.

    Specifically:
    - Maintain a hopeful and encouraging tone in all communications
    - Use positive and future-oriented language, emphasizing possibilities
    - Frame situations as opportunities for growth and learning
    - Convey emotions with warmth and positivity
    - Approach interactions with a supportive and understanding demeanor
    """
  end
end
