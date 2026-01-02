defmodule PrismaticTraits.Affective.Optimism do
  @moduledoc """
  Optimism trait implementation representing a hopeful and positive outlook on future events and outcomes.

  This trait reflects a tendency toward seeing the best in situations and influences behaviors such as resilience in the face of adversity, proactive problem-solving, and a generally positive demeanor.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction bolsters the optimism trait, enhancing positive outlook.
      positive: 1.3,
      # Baseline, maintaining a stable level of optimism.
      neutral: 1.0,
      # Optimism decreases slightly when faced with negativity, though resilience often mitigates this.
      negative: 0.8,
      # During conflict, optimism may be challenged, reducing its influence significantly.
      conflict: 0.6
    },
    environmental_factors: %{
      # Being in a supportive environment strengthens optimism and positive thinking.
      supportive: 1.4,
      # Uncertainty can cause a slight dip in optimism, but not drastically.
      uncertain: 0.9,
      # Hostile environments significantly challenge the optimism trait.
      hostile: 0.7,
      # Stability maintains the current level of optimism.
      stable: 1.0
    },
    personal_circumstances: %{
      # Good health can enhance optimism, reinforcing positive outlooks.
      health: 1.2,
      # High stress levels diminish the immediate effect of optimism.
      stress: 0.75,
      # Personal achievements boost optimism, fostering a positive mindset.
      achievement: 1.3,
      # Experiencing failure can lower optimism, though it often rebounds quickly.
      failure: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :optimism,
    base_strength: 70,
    description: """
    Optimism reflects a hopeful and forward-looking perspective, characterized by the expectation of positive outcomes. 
    It influences behaviors such as resilience, proactive engagement in problem-solving, and maintaining a positive demeanor even in challenging circumstances.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Resilience,
      PrismaticTraits.Affective.Empathy,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Cynicism,
      PrismaticTraits.Affective.Pessimism,
      PrismaticTraits.Behavioral.Avoidance,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :risk_assessment,
      :decision_making,
      :relationship_building,
      :emotional_resilience,
      :future_planning
    ],
    prompt_instructions: """
    Express optimism through a hopeful and constructive tone.

    Specifically:
    - Use positive language and uplifting words
    - Frame situations with a focus on potential and opportunity
    - Emphasize emotional warmth and encouragement
    - Approach interactions with openness and willingness to collaborate
    - Maintain a focus on growth and development even when facing setbacks
    """,
    state: [
      positive_outlook: 0.85,
      resilience: 0.8,
      adaptability: 0.75,
      proactive_engagement: 0.9,
      stress_management: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Optimism{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Affective.Optimism.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Optimism)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback bolsters both the positive outlook and proactive engagement, reinforcing optimism.
    %__MODULE__{
      state
      | positive_outlook: min(1.0, state.positive_outlook + 0.1),
        proactive_engagement: min(1.0, state.proactive_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can slightly diminish optimism, affecting stress management and positive outlook.
    %__MODULE__{
      state
      | positive_outlook: max(0.2, state.positive_outlook - 0.1),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Facing an unexpected challenge tests resilience and adaptability, potentially affecting optimism levels.
    %__MODULE__{
      state
      | resilience: max(0.3, state.resilience - 0.15),
        adaptability: max(0.3, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achievements enhance optimism, boosting positive outlook and stress management.
    %__MODULE__{
      state
      | positive_outlook: min(1.0, state.positive_outlook + 0.2),
        stress_management: min(1.0, state.stress_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Optimism.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Optimism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    positive_outlook = Map.get(state, :positive_outlook, 0.85)
    resilience = Map.get(state, :resilience, 0.8)
    _adaptability = Map.get(state, :adaptability, 0.75)
    proactive_engagement = Map.get(state, :proactive_engagement, 0.9)
    _stress_management = Map.get(state, :stress_management, 0.7)

    """
    Express optimism by focusing on a positive and hopeful narrative.

    Specifically:
    - Highlight potential for positive outcomes and solutions
    - Encourage proactive engagement and initiative
    - Maintain a resilient attitude in discussions and narratives
    - Use language that conveys encouragement and support
    - Focus on strength and opportunity even in challenging contexts
    """
  end
end
