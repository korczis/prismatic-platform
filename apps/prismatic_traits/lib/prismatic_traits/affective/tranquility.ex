defmodule PrismaticTraits.Affective.Tranquility do
  @moduledoc """
  Tranquility trait implementation representing a serene and calm state of mind.

  This trait reflects a tendency toward peacefulness and emotional stability, and influences behaviors such as conflict resolution, stress management, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance tranquility, fostering calm and relaxation.
      positive: 1.3,
      # Baseline state where tranquility remains unaffected.
      neutral: 1.0,
      # Negative interactions can disturb tranquility, causing slight agitation.
      negative: 0.7,
      # Conflict situations significantly challenge tranquility, leading to stress.
      conflict: 0.6
    },
    environmental_stimuli: %{
      # Quiet environments bolster tranquility, promoting a peaceful mindset.
      quiet: 1.4,
      # Baseline where moderate noise doesn't impact tranquility.
      moderate_noise: 1.0,
      # Loud environments disrupt tranquility, causing discomfort.
      loud_noise: 0.6,
      # Being in nature significantly enhances tranquility, inducing calmness.
      natural_scenery: 1.5
    },
    stress_level: %{
      # Low stress levels enhance tranquility, allowing for emotional balance.
      low: 1.2,
      # Baseline where moderate stress is manageable.
      moderate: 1.0,
      # High stress levels greatly decrease tranquility, leading to anxiety.
      high: 0.5,
      # Extreme stress levels severely impair tranquility, causing distress.
      extreme: 0.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :tranquility,
    base_strength: 70,
    description: """
    Tranquility represents a state of inner peace and emotional stability. 
    It influences behaviors such as maintaining composure under pressure, resolving conflicts with calmness, 
    and fostering harmonious relationships. Individuals with strong tranquility are often seen as grounded and 
    emotionally resilient, capable of navigating life's challenges with a steady demeanor.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Mindfulness,
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Affective.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Affective.Aggressiveness,
      PrismaticTraits.Cognitive.Pessimism,
      PrismaticTraits.Behavioral.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :conflict_resolution,
      :emotional_stability,
      :interpersonal_harmony,
      :composure_under_pressure
    ],
    prompt_instructions: """
    Express tranquility by emphasizing calmness and emotional stability.

    Specifically:
    - Maintain a serene and composed tone
    - Use gentle and reassuring language
    - Frame interactions from a peaceful perspective
    - Convey emotions with subtlety and restraint
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_stability: 0.8,
      stress_resilience: 0.75,
      conflict_resolution: 0.7,
      interpersonal_harmony: 0.85
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Tranquility{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.Tranquility.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Tranquility)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance tranquility by reinforcing emotional stability and harmony.
    %__MODULE__{
      state
      | emotional_stability: min(1.0, state.emotional_stability + 0.1),
        interpersonal_harmony: min(1.0, state.interpersonal_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge tranquility, leading to a slight decrease in emotional resilience.
    %__MODULE__{
      state
      | emotional_stability: max(0.2, state.emotional_stability - 0.1),
        stress_resilience: max(0.2, state.stress_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_event}) do
    # Stressful events decrease tranquility by challenging stress resilience and emotional stability.
    %__MODULE__{
      state
      | stress_resilience: max(0.2, state.stress_resilience - 0.15),
        emotional_stability: max(0.2, state.emotional_stability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving conflicts can boost tranquility by affirming interpersonal harmony and emotional stability.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        interpersonal_harmony: min(1.0, state.interpersonal_harmony + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Tranquility.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Tranquility.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_stability = Map.get(state, :emotional_stability, 0.8)
    _stress_resilience = Map.get(state, :stress_resilience, 0.75)

    """
    Emphasize tranquility by focusing on maintaining emotional balance and calmness.

    Specifically:
    - Cultivate a serene and composed demeanor
    - Communicate with gentle and empathetic language
    - Consider interactions from a peaceful, understanding perspective
    - Express emotions with subtle nuances
    - Engage with others patiently and thoughtfully
    """
  end
end
