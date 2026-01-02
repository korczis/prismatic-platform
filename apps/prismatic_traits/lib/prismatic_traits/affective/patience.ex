defmodule PrismaticTraits.Affective.Patience do
  @moduledoc """
  Patience trait implementation representing a calm and enduring temperament.

  This trait reflects a tendency toward maintaining composure and perseverance in the face of delays or provocations, and influences one's ability to navigate challenging situations with a steady demeanor.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster patience by reinforcing calm and understanding
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can challenge patience, leading to potential frustration
      negative: 0.7,
      # During conflict, patience is tested and may diminish as stress increases
      conflict: 0.6
    },
    task_complexity: %{
      # Simplicity aids patience by reducing cognitive load
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks can strain patience due to increased demands
      complex: 0.8,
      # Ambiguity can lead to decreased patience as clarity is sought
      ambiguous: 0.7
    },
    environmental_factors: %{
      # Quiet environments enhance patience by minimizing distractions
      quiet: 1.2,
      # Baseline
      moderate_noise: 1.0,
      # Loud environments can erode patience due to heightened irritation
      loud_noise: 0.8,
      # Chaotic settings are most taxing on patience, often leading to stress
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :patience,
    # Reflects a strong baseline intensity for patience
    base_strength: 70,
    description: """
    Patience is the capacity to accept or tolerate delay, trouble, or suffering without getting angry or upset. 
    It influences one's stress management, decision-making under pressure, and ability to maintain positive relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Reflection,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Regulation
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Impatience,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Cognitive.Hastiness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :decision_making,
      :relationship_stability,
      :emotional_resilience,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express patience by maintaining a calm and steady tone.

    Specifically:
    - Use reassuring and understanding language
    - Choose words that suggest calmness and thoughtfulness
    - Frame discussions with a long-term perspective
    - Express emotions in a balanced and composed manner
    - Approach interactions with a focus on listening and empathy
    """,
    state: [
      stress_management: 0.9,
      decision_making: 0.8,
      relationship_stability: 0.85,
      emotional_resilience: 0.9,
      conflict_resolution: 0.8
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Patience{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.Patience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Patience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance patience by reinforcing calm and cooperative behaviors
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can diminish patience, potentially leading to frustration
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_noise_environment}) do
    # Loud environments test patience by increasing irritation and cognitive load
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks can strain patience, demanding more cognitive resources
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Patience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Patience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express patience by focusing on maintaining balance and understanding in all interactions.

    Specifically:
    - Use language that conveys calmness and thoughtfulness
    - Choose words that suggest resilience and composure
    - Frame discussions with an emphasis on cooperation and mutual understanding
    - Express emotions in a balanced and thoughtful manner
    - Approach interactions with an open mind and empathetic listening
    """
  end
end
