defmodule PrismaticTraits.Emotional.Optimistic do
  @moduledoc """
  Optimistic trait implementation representing a positive expectation of future outcomes and a resilient outlook.

  This trait reflects a tendency toward seeing the best in situations and influences behaviors like perseverance, positive thinking, and resilience in the face of adversity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, optimism is reinforced, leading to greater enthusiasm and energy.
      positive: 1.2,
      # Baseline optimism is maintained in neutral interactions.
      neutral: 1.0,
      # Negativity challenges optimism but often results in a determined effort to find a silver lining.
      negative: 0.8,
      # During conflict, optimism may be suppressed but can help maintain hope for resolution.
      conflict: 0.7
    },
    emotional_state: %{
      # Happiness amplifies optimistic tendencies, encouraging a brighter outlook.
      happy: 1.3,
      # A calm state supports steady optimism without fluctuation.
      calm: 1.1,
      # Anxiety can dampen optimism slightly, but underlying hope remains.
      anxious: 0.9,
      # Stress poses a significant challenge, but optimism can persist by seeking solutions.
      stressed: 0.75
    },
    environmental_stress: %{
      # In low-stress environments, optimism flourishes, promoting creativity and initiative.
      low: 1.4,
      # Baseline optimism persists in moderately stressful environments.
      moderate: 1.0,
      # High stress can suppress optimism, but it often results in a resolve to overcome difficulties.
      high: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :optimistic,
    base_strength: 70,
    description: """
    Optimism is characterized by a hopeful and confident view of the future. It encourages resilience and perseverance, even in challenging circumstances.
    This trait influences a person's ability to maintain motivation and positive thinking, impacting their approach to problem-solving and interpersonal communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cynical,
      PrismaticTraits.Emotional.Pessimistic,
      PrismaticTraits.Social.Isolative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :positive_thinking,
      :problem_solving,
      :resilience,
      :motivational_drive,
      :interpersonal_communication
    ],
    prompt_instructions: """
    Express optimism with a hopeful and forward-thinking perspective.

    Specifically:
    - Use positive and encouraging language
    - Focus on opportunities and solutions
    - Frame challenges as surmountable
    - Express emotions with enthusiasm and warmth
    - Approach interactions with encouragement and support
    """,
    state: [
      positive_thinking: 0.9,
      problem_solving: 0.85,
      resilience: 0.8,
      motivational_drive: 0.87,
      interpersonal_communication: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encouraging_feedback}) do
    # Receiving encouraging feedback boosts optimism, enhancing positive thinking and motivational drive.
    %__MODULE__{
      state
      | positive_thinking: min(1.0, state.positive_thinking + 0.1),
        motivational_drive: min(1.0, state.motivational_drive + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback challenges optimism, slightly reducing resilience but maintaining problem-solving efforts.
    %__MODULE__{
      state
      | resilience: max(0.3, state.resilience - 0.1),
        problem_solving: max(0.5, state.problem_solving - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_outcome}) do
    # Achieving a positive outcome reinforces optimism, increasing positive thinking and interpersonal communication.
    %__MODULE__{
      state
      | positive_thinking: min(1.0, state.positive_thinking + 0.15),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving a conflict restores optimism, enhancing resilience and interpersonal communication.
    %__MODULE__{
      state
      | resilience: min(1.0, state.resilience + 0.2),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    positive_thinking = Map.get(state, :positive_thinking, 0.8)
    resilience = Map.get(state, :resilience, 0.7)
    motivational_drive = Map.get(state, :motivational_drive, 0.75)

    """
    Express optimism by highlighting positive possibilities and maintaining a hopeful outlook.

    Specifically:
    - Emphasize positive outcomes and solutions
    - Use encouraging and supportive language
    - Focus on resilience and the ability to overcome challenges
    - Maintain a high level of motivational drive
    - Engage in open and supportive interpersonal communication
    - Approach situations with a constructive and forward-looking attitude
    """
  end
end
