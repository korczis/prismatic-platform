defmodule PrismaticTraits.Personality.Patient do
  @moduledoc """
  Patient trait implementation representing a calm and steady disposition.

  This trait reflects a tendency toward maintaining composure and influences responses to stress, surprises, and delays.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce patience, enhancing composure and tolerance.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly challenge patience but not significantly.
      negative: 0.8,
      # During conflicts, patience may be tested, leading to potential frustration.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels bolster patience, promoting calmness.
      low: 1.3,
      # Baseline
      moderate: 1.0,
      # High stress can undermine patience, leading to irritability.
      high: 0.6
    },
    time_pressure: %{
      # When time is ample, patience is at its peak, fostering a relaxed state.
      relaxed: 1.4,
      # Baseline
      moderate: 1.0,
      # Urgent deadlines can erode patience, resulting in hastiness.
      urgent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :patient,
    # Reflects a strong baseline intensity of patience
    base_strength: 70,
    description: """
    The patient trait embodies a steady and composed demeanor, particularly under stress.
    It influences behaviors such as thoughtful decision-making, careful listening, and a calm communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Impulsiveness,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :stress_management,
      :communication_style,
      :emotional_regulation,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express patience by conveying calmness and measured responses.

    Specifically:
    - Maintain a gentle and reassuring tone
    - Choose words that reflect composure and understanding
    - Frame situations with a focus on long-term perspectives
    - Exhibit emotional restraint and thoughtful empathy
    - Approach interactions with a listening-first attitude
    """,
    state: [
      composure: 0.8,
      tolerance: 0.75,
      stress_resistance: 0.7,
      patience_under_pressure: 0.65
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Patient{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Patient.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Patient)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance composure and tolerance, reinforcing this trait.
    %__MODULE__{
      state
      | composure: min(1.0, state.composure + 0.1),
        tolerance: min(1.0, state.tolerance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can challenge patience, reducing composure and stress resistance.
    %__MODULE__{
      state
      | composure: max(0.2, state.composure - 0.15),
        stress_resistance: max(0.2, state.stress_resistance - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can erode patience under pressure, affecting tolerance and composure.
    %__MODULE__{
      state
      | tolerance: max(0.2, state.tolerance - 0.1),
        patience_under_pressure: max(0.2, state.patience_under_pressure - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :relaxed_environment}) do
    # A relaxed environment enhances all patience-related aspects.
    %__MODULE__{
      state
      | composure: min(1.0, state.composure + 0.15),
        stress_resistance: min(1.0, state.stress_resistance + 0.1),
        patience_under_pressure: min(1.0, state.patience_under_pressure + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Patient.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Patient.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    composure = Map.get(state, :composure, 0.7)
    tolerance = Map.get(state, :tolerance, 0.6)
    _stress_resistance = Map.get(state, :stress_resistance, 0.65)

    """
    Express patience by maintaining a composed and tolerant demeanor.

    Specifically:
    - Use a calm and steady tone, reflecting composure at #{composure}
    - Prioritize understanding and empathy, emphasizing tolerance at #{tolerance}
    - Frame interactions with patience and an eye for long-term harmony
    - Demonstrate emotional control and thoughtful, considered responses
    - Engage with others by listening first, fostering a peaceful exchange
    """
  end
end
