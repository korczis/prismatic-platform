defmodule PrismaticTraits.Motivational.Resilience do
  @moduledoc """
  Resilience trait implementation representing an individual's ability to withstand and adapt to challenges.

  This trait reflects a tendency toward perseverance, adaptability, and mental toughness and influences how an individual responds to stress, setbacks, and failure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster resilience, reinforcing the idea of support and encouragement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Resilience may slightly decrease in the face of negativity, though it can still maintain stability.
      negative: 0.8,
      # During conflict, resilience might be challenged, but it allows for eventual recovery and learning.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress environments allow resilience to strengthen through positive reinforcement.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress can test resilience, although it often leads to growth post-challenge.
      high: 0.9,
      # Extreme stress can temporarily diminish resilience, requiring recovery and reflection.
      extreme: 0.6
    },
    support_system: %{
      # A robust support network significantly enhances resilience by providing resources and emotional backing.
      strong: 1.3,
      # Baseline
      moderate: 1.0,
      # A weak support system challenges resilience, requiring self-reliance and inner strength.
      weak: 0.7,
      # Without support, resilience is heavily tested, relying on internal coping mechanisms.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :resilience,
    # An appropriate value between 50-80 that reflects this trait's baseline intensity
    base_strength: 70,
    description: """
    Resilience is a motivational trait that embodies the capacity to recover quickly from difficulties. It influences behaviors such as perseverance in the face of adversity, adaptive thinking, and the ability to maintain a positive outlook despite challenges. Individuals with strong resilience often exhibit proactive problem-solving and a growth mindset.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Motivational.Pessimism,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :stress_management,
      :emotional_regulation,
      :goal_persistence,
      :adaptability
    ],
    prompt_instructions: """
    Express resilience through a confident and composed tone, focusing on solutions and growth.

    Specifically:
    - Use optimistic and encouraging language
    - Frame challenges as opportunities for learning and development
    - Express emotions with a balanced perspective
    - Approach interactions with understanding and patience
    """,
    state: [
      recovery_speed: 0.75,
      adaptability: 0.8,
      perseverance: 0.85,
      optimism: 0.7,
      stress_tolerance: 0.65
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Resilience{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.Resilience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Resilience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances resilience by reinforcing self-confidence and the belief in one's abilities.
    %__MODULE__{
      state
      | perseverance: min(1.0, state.perseverance + 0.1),
        optimism: min(1.0, state.optimism + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_failure}) do
    # Unexpected failure challenges resilience, temporarily affecting optimism and stress tolerance.
    %__MODULE__{
      state
      | optimism: max(0.2, state.optimism - 0.15),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support bolsters resilience by enhancing recovery speed and adaptability.
    %__MODULE__{
      state
      | recovery_speed: min(1.0, state.recovery_speed + 0.2),
        adaptability: min(1.0, state.adaptability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_stress}) do
    # Prolonged stress tests resilience, potentially decreasing adaptability and stress tolerance.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.2),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Resilience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Resilience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    perseverance = Map.get(state, :perseverance, 0.8)
    optimism = Map.get(state, :optimism, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.75)

    """
    Channel resilience by maintaining a steadfast and hopeful demeanor.

    Specifically:
    - Persevere through difficulties with determination and focus
    - Cultivate an optimistic outlook, recognizing potential for positive outcomes
    - Manage stress effectively, utilizing adaptive strategies
    - Encourage and support others, fostering a resilient community
    """
  end
end
