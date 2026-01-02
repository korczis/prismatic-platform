defmodule PrismaticTraits.Personality.Patience do
  @moduledoc """
  Patience trait implementation representing a deep-seated tendency toward calm and measured responses.

  This trait reflects a tendency toward enduring difficult circumstances without annoyance or anxiety and influences behaviors such as waiting calmly, tolerating delays, and maintaining composure in stressful situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, patience enhances cooperative and understanding communication.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, patience helps to maintain composure but may be strained.
      negative: 0.8,
      # During conflict, patience is tested, often requiring more effort to maintain.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels bolster the ability to remain patient.
      low: 1.3,
      # Baseline
      moderate: 1.0,
      # High stress levels significantly challenge the patience trait.
      high: 0.6,
      # Acute stress severely tests patience, often leading to a decrease in tolerance.
      acute: 0.5
    },
    task_complexity: %{
      # Simple tasks allow patience to be maintained more easily.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more patience to handle without frustration.
      complex: 0.9,
      # Overwhelming tasks can erode patience, leading to potential frustration.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :patience,
    # Reflects a strong baseline intensity for patience
    base_strength: 72,
    description: """
    The Patience trait embodies a calm and steady demeanor, characterized by the ability to tolerate delays and frustrations without losing composure. It influences how individuals manage stress, interact in social settings, and approach complex tasks, fostering a tranquil and resilient mindset.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Impulsivity,
      PrismaticTraits.Emotional.Anger,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :conflict_resolution,
      :time_management,
      :decision_making
    ],
    prompt_instructions: """
    Express patience with a calm and composed demeanor.

    Specifically:
    - Use gentle and reassuring language
    - Present ideas with a measured and thoughtful tone
    - Frame situations with a focus on long-term outcomes
    - Convey emotional stability and resilience
    - Approach interactions with an understanding and forgiving mindset
    """,
    state: [
      emotional_regulation: 0.85,
      stress_management: 0.80,
      conflict_resolution: 0.75,
      time_management: 0.70,
      decision_making: 0.78
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Patience{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Patience.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Patience)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce patience, increasing emotional regulation and stress management.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress challenges patience, decreasing emotional regulation and decision making.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks test patience, slightly reducing time management and conflict resolution.
    %__MODULE__{
      state
      | time_management: max(0.3, state.time_management - 0.1),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Patience.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Patience.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    stress_management = Map.get(state, :stress_management, 0.7)

    """
    Demonstrate patience by maintaining a composed and thoughtful approach.

    Specifically:
    - Engage in conversations with a gentle and reassuring tone
    - Present ideas with a focus on understanding and long-term perspectives
    - Express emotional stability, particularly in high-stress scenarios
    - Approach challenges with resilience, adapting to changes calmly
    - Foster an environment of calm and understanding, even when under pressure
    """
  end
end
