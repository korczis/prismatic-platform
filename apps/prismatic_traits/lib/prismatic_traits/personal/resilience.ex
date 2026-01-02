defmodule PrismaticTraits.Personal.Resilience do
  @moduledoc """
  Resilience trait implementation representing an individual's ability to adapt and recover from adversity.

  This trait reflects a tendency toward perseverance and adaptability and influences how a person copes with stress, setbacks, and changes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance resilience by reinforcing supportive networks and boosting morale.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge resilience by introducing stress and potential emotional setbacks.
      negative: 0.8,
      # During conflict, resilience may be tested, requiring individuals to draw upon coping mechanisms.
      conflict: 0.7
    },
    environmental_stability: %{
      # A stable environment supports resilience by providing predictability and security.
      stable: 1.3,
      # Baseline
      changing: 1.0,
      # An unstable environment can strain resilience, demanding constant adaptation.
      unstable: 0.6,
      # In crisis situations, resilience is crucial but heavily taxed, requiring significant energy.
      crisis: 0.5
    },
    support_system: %{
      # A strong support system bolsters resilience through emotional and practical assistance.
      strong: 1.4,
      # Baseline
      moderate: 1.0,
      # With a weak support system, resilience must rely more on internal resources.
      weak: 0.7,
      # The absence of a support system can severely test resilience, necessitating self-reliance.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personal,
    category: :resilience,
    # A moderate baseline reflecting a generally strong capacity for resilience
    base_strength: 70,
    description: """
    Resilience is the capacity to recover quickly from difficulties and adapt to challenging circumstances. 
    It influences how individuals handle stress, recover from setbacks, and maintain a positive outlook despite adversity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Persistence
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Vulnerability,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Avoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :adaptability,
      :problem_solving,
      :emotional_regulation,
      :persistence
    ],
    prompt_instructions: """
    Express resilience by emphasizing growth and adaptability.

    Specifically:
    - Use a hopeful and determined tone
    - Choose words that convey strength and perseverance
    - Frame challenges as opportunities for learning
    - Express emotions in a balanced and controlled manner
    - Approach interactions with an open mind and a willingness to adjust
    """,
    state: [
      stress_management: 0.75,
      adaptability: 0.8,
      problem_solving: 0.7,
      emotional_regulation: 0.65,
      persistence: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personal.Resilience{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personal.Resilience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personal.Resilience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts resilience, reinforcing stress management and adaptability.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # A setback tests resilience, potentially decreasing problem solving and emotional regulation temporarily.
    %__MODULE__{
      state
      | problem_solving: max(0.3, state.problem_solving - 0.2),
        emotional_regulation: max(0.3, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support enhances resilience by improving stress management and persistence.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes require adaptability, potentially challenging stress management if severe.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        stress_management: max(0.4, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personal.Resilience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personal.Resilience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    adaptability = Map.get(state, :adaptability, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.6)
    persistence = Map.get(state, :persistence, 0.7)

    """
    Express resilience by focusing on growth and adaptability.

    Specifically:
    - Maintain a determined and hopeful tone, reflecting a stress management level of #{stress_management}.
    - Highlight adaptability by showing a readiness to adjust, currently strengthened at #{adaptability}.
    - Use language that emphasizes perseverance, with persistence playing a key role at #{persistence}.
    """
  end
end
