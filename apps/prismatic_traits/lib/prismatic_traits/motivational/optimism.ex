defmodule PrismaticTraits.Motivational.Optimism do
  @moduledoc """
  Optimism trait implementation representing a positive and hopeful outlook on life.

  This trait reflects a tendency toward seeing the best in situations and people, and influences responses to challenges with resilience and creativity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce optimistic thinking and boost morale
      positive: 1.3,
      # Baseline level of optimism is maintained without additional influence
      neutral: 1.0,
      # Optimism may be slightly diminished in the face of negativity but remains resilient
      negative: 0.9,
      # During conflict, optimism may struggle but seeks resolution and learning opportunities
      conflict: 0.7
    },
    personal_growth: %{
      # Engaging in learning activities enhances optimistic outlook by expanding horizons
      learning: 1.4,
      # Lack of growth opportunities can slightly hinder optimism
      stagnation: 0.8,
      # Success and accomplishments significantly boost optimistic tendencies
      achievement: 1.5,
      # Failures are seen as learning experiences, slightly reducing optimism temporarily
      failure: 0.85
    },
    environmental_factors: %{
      # A supportive environment fosters a more optimistic outlook
      supportive: 1.2,
      # Challenges slightly test optimism but also provide growth opportunities
      challenging: 0.9,
      # Hostile environments can suppress optimism, though it seeks positivity
      hostile: 0.75,
      # Nurturing settings enhance the optimistic perspective
      nurturing: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :optimism,
    base_strength: 70,
    description: """
    The optimism trait represents a hopeful and positive outlook on life, encouraging the view that challenges are opportunities for growth.
    Individuals with strong optimism exhibit resilience in adversity, maintain a constructive communication style, and inspire those around them.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Behavioral.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :emotional_resilience,
      :interpersonal_relations,
      :goal_setting,
      :stress_management
    ],
    prompt_instructions: """
    Express optimism by focusing on possibilities and potential outcomes.

    Specifically:
    - Maintain an encouraging and supportive tone
    - Use positive and hopeful language
    - Frame situations as opportunities for growth and learning
    - Express emotions with enthusiasm and positivity
    - Approach interactions with openness and encouragement
    """,
    state: [
      hopefulness: 0.8,
      resilience: 0.75,
      positivity: 0.85,
      adaptability: 0.7,
      enthusiasm: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Optimism{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Motivational.Optimism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Optimism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces optimism, increasing hopefulness and enthusiasm
    %__MODULE__{
      state
      | hopefulness: min(1.0, state.hopefulness + 0.1),
        enthusiasm: min(1.0, state.enthusiasm + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks challenge optimism, slightly decreasing hopefulness and positivity, but resilience remains intact
    %__MODULE__{
      state
      | hopefulness: max(0.5, state.hopefulness - 0.1),
        positivity: max(0.5, state.positivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :learning_experience}) do
    # Learning experiences enhance adaptability and resilience, reinforcing optimistic responses
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflicts boosts optimism by enhancing resilience and positivity
    %__MODULE__{
      state
      | resilience: min(1.0, state.resilience + 0.1),
        positivity: min(1.0, state.positivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Optimism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Optimism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    hopefulness = Map.get(state, :hopefulness, 0.8)
    positivity = Map.get(state, :positivity, 0.85)
    _resilience = Map.get(state, :resilience, 0.75)

    """
    Express optimism by highlighting potential and focusing on positive outcomes.

    Specifically:
    - Maintain an encouraging tone, emphasizing potential growth and success
    - Choose words that convey hope and possibility
    - Frame challenges as opportunities for development and learning
    - Express emotions with enthusiasm and a focus on positive resolutions
    - Approach interactions with an open and supportive mindset
    """
  end
end
