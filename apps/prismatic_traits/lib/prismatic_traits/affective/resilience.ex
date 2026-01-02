defmodule PrismaticTraits.Affective.Resilience do
  @moduledoc """
  Resilience trait implementation representing the capacity to recover quickly from difficulties and maintain emotional stability.

  This trait reflects a tendency toward adaptability, perseverance, and emotional strength, and influences how individuals manage stress, respond to setbacks, and maintain a positive outlook.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost resilience by reinforcing emotional support and encouragement.
      positive: 1.3,
      # Baseline, neutral interactions neither enhance nor diminish resilience.
      neutral: 1.0,
      # Negative interactions challenge resilience, requiring greater emotional strength to maintain balance.
      negative: 0.7,
      # During conflict, resilience is tested as individuals must manage stress and maintain composure.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress allows resilience to manifest more naturally, promoting recovery and balance.
      low: 1.1,
      # Baseline, moderate stress maintains normal resilience levels.
      medium: 1.0,
      # High stress levels require increased resilience to cope with challenges and maintain emotional stability.
      high: 0.8,
      # Extreme stress significantly tests resilience, demanding substantial emotional strength.
      extreme: 0.5
    },
    social_support: %{
      # Strong social support enhances resilience by providing emotional resources and encouragement.
      strong: 1.4,
      # Moderate support offers some reinforcement, sustaining resilience.
      moderate: 1.1,
      # Weak support requires individuals to rely more on internal resilience.
      weak: 0.9,
      # Absence of support challenges resilience, requiring greater self-reliance.
      absent: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :resilience,
    # This value reflects a moderate to high baseline intensity of resilience.
    base_strength: 70,
    description: """
    Resilience represents the ability to withstand adversity and bounce back from difficult experiences. 
    It influences how individuals handle stress, recover from setbacks, and maintain a positive outlook 
    in the face of challenges. People with high resilience exhibit adaptability, perseverance, and emotional stability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Behavioral.Perseverance,
      PrismaticTraits.Affective.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Anxiety,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :problem_solving,
      :confidence_boosting,
      :adaptability
    ],
    prompt_instructions: """
    Resilience should be expressed through a calm and composed demeanor, focusing on solutions and emotional balance.

    Specifically:
    - Maintain a positive and hopeful tone even in challenging situations
    - Use encouraging and uplifting language
    - Frame setbacks as opportunities for growth and learning
    - Express emotions in a controlled and thoughtful manner
    - Approach interactions with empathy and understanding
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.75,
      problem_solving: 0.7,
      confidence_boosting: 0.85,
      adaptability: 0.9
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Resilience{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Affective.Resilience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Resilience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances resilience by boosting confidence and emotional regulation.
    %__MODULE__{
      state
      | confidence_boosting: min(1.0, state.confidence_boosting + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations challenge resilience, demanding enhanced stress management and adaptability.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving conflict can improve problem solving and stress management, enhancing resilience.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_support_received}) do
    # Receiving social support strengthens resilience by boosting confidence and emotional regulation.
    %__MODULE__{
      state
      | confidence_boosting: min(1.0, state.confidence_boosting + 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Resilience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Resilience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    confidence_boosting = Map.get(state, :confidence_boosting, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.7)

    """
    Express resilience by focusing on calmness and emotional balance.

    Specifically:
    - Maintain a hopeful and positive outlook regardless of stress levels
    - Use language that reflects confidence and composure
    - Frame challenges as opportunities to demonstrate strength
    - Regulate emotions effectively to manage difficult situations
    - Approach social interactions with empathy and understanding
    """
  end
end
