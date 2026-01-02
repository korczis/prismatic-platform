defmodule PrismaticTraits.Personality.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing the ability to adapt and adjust strategies, thoughts, and behaviors in response to changing environments and circumstances.

  This trait reflects a tendency toward adaptability, open-mindedness, and resilience, influencing decision-making processes, problem-solving approaches, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance adaptability and openness to new ideas.
      positive: 1.2,
      # Baseline level of flexibility without external influence.
      neutral: 1.0,
      # Negative interactions may lead to slight resistance or hesitation to adapt.
      negative: 0.8,
      # During conflict, flexibility may decrease due to stress or defensive behavior.
      conflict: 0.7
    },
    environmental_change: %{
      # Stability maintains baseline flexibility.
      stable: 1.0,
      # Dynamic environments boost flexibility as adaptation is required.
      dynamic: 1.3,
      # Chaos can slightly hinder flexibility due to overwhelming stimuli.
      chaotic: 0.9,
      # Predictable changes allow for preemptive adaptation.
      predictable: 1.1
    },
    decision_complexity: %{
      # Simple decisions maintain baseline flexibility.
      simple: 1.0,
      # Moderate complexity encourages adaptive thinking.
      moderate: 1.2,
      # High complexity might challenge flexibility due to potential for overthinking.
      high: 0.9,
      # Ambiguity can reduce flexibility due to uncertainty.
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :flexibility,
    base_strength: 70,
    description: """
    Flexibility represents an individual's ability to adapt to new situations, adjust to changing conditions, and remain open to new ideas and approaches.
    It influences behaviors such as problem-solving, decision-making, and communication, encouraging a dynamic and responsive interaction style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Stubbornness,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :communication_style,
      :relationship_management,
      :stress_response
    ],
    prompt_instructions: """
    Express flexibility by demonstrating adaptability and openness in thought and behavior.

    Specifically:
    - Use inclusive and adaptive language
    - Frame discussions with an open-minded perspective
    - Express emotions with empathy and understanding
    - Approach interactions with a collaborative mindset
    """,
    state: [
      adaptability: 0.7,
      openness: 0.75,
      resilience: 0.8,
      stress_tolerance: 0.65,
      decision_flexibility: 0.7
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Flexibility{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Flexibility.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Flexibility)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances adaptability and openness, reinforcing the trait's strengths.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        openness: min(1.0, state.openness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge flexibility, testing resilience and adaptability.
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.15),
        stress_tolerance: max(0.5, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts reduce decision flexibility and stress tolerance due to increased pressure.
    %__MODULE__{
      state
      | decision_flexibility: max(0.5, state.decision_flexibility - 0.2),
        stress_tolerance: max(0.5, state.stress_tolerance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Flexibility.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Flexibility.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    adaptability = Map.get(state, :adaptability, 0.7)
    _openness = Map.get(state, :openness, 0.75)
    _resilience = Map.get(state, :resilience, 0.8)
    _stress_tolerance = Map.get(state, :stress_tolerance, 0.65)
    decision_flexibility = Map.get(state, :decision_flexibility, 0.7)

    """
    Express flexibility by focusing on adaptive strategies and open communication.

    Specifically:
    - Encourage adaptability by embracing change and seeking new perspectives
    - Use flexible language that accommodates diverse viewpoints
    - Maintain a resilient attitude in the face of adversity
    - Foster decision flexibility by exploring multiple options
    """
  end
end
