defmodule PrismaticTraits.Personality.Flexible do
  @moduledoc """
  Flexible trait implementation representing adaptability and openness to change.

  This trait reflects a tendency toward adjusting to new circumstances and influences behaviors such as problem-solving and communication in dynamic environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance adaptability by providing supportive feedback and encouragement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, flexibility may be tested but remains resilient.
      negative: 0.9,
      # During conflict, flexibility may struggle to maintain balance but seeks resolution.
      conflict: 0.75
    },
    decision_making: %{
      # Prefers open-ended decisions over rigid structures.
      structured: 0.8,
      # Thrives in spontaneous decision-making situations.
      spontaneous: 1.4,
      # In collaborative settings, flexibility enhances group dynamics.
      collaborative: 1.2,
      # Maintains flexibility even when working independently.
      independent: 1.0
    },
    environmental_change: %{
      # Excels in rapidly changing environments by quickly adapting strategies.
      rapid: 1.5,
      # Adapts well to gradual changes, integrating new information smoothly.
      gradual: 1.1,
      # May feel underutilized in stable, unchanging environments.
      stable: 0.9,
      # Enjoys the challenge of unpredictable changes by staying open-minded.
      unpredictable: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :flexible,
    # An appropriate value reflecting the trait's baseline intensity
    base_strength: 70,
    description: """
    The flexible trait represents an individual's ability to adapt to new situations and embrace change.
    It influences behaviors such as problem-solving, where open-mindedness is key, and communication styles that prioritize adaptability and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.EmpathicCommunication,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Personality.Rigidity,
      PrismaticTraits.Social.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :adaptability,
      :open_mindedness,
      :communication_style,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express flexibility by embracing change and viewing challenges as opportunities for growth.

    Specifically:
    - Use language that is inclusive and open-ended
    - Frame situations from multiple perspectives to find common ground
    - Employ a calm and patient tone, especially in dynamic environments
    - Show empathy and understanding in all interactions
    - Approach challenges with a solution-oriented mindset
    """,
    state: [
      adaptability: 0.85,
      open_mindedness: 0.9,
      problem_solving: 0.8,
      communication_style: 0.75,
      emotional_resilience: 0.8
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Flexible{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Flexible.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Flexible)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces flexible behaviors, enhancing adaptability and problem-solving.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict may challenge flexibility, slightly reducing open-mindedness but strengthening emotional resilience.
    %__MODULE__{
      state
      | open_mindedness: max(0.2, state.open_mindedness - 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :rapid_change}) do
    # Rapid changes engage flexibility, boosting adaptability and open-mindedness.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        open_mindedness: min(1.0, state.open_mindedness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # A structured environment may slightly decrease flexibility, affecting problem-solving and communication style.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Flexible.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Flexible.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    adaptability = Map.get(state, :adaptability, 0.7)
    open_mindedness = Map.get(state, :open_mindedness, 0.7)

    """
    Embrace flexibility by prioritizing adaptability and open-mindedness in your approach.

    Specifically:
    - Leverage your adaptability of #{adaptability} by remaining open to new ideas and approaches
    - Utilize your open-mindedness of #{open_mindedness} to explore various perspectives and solutions
    - Maintain a balanced and empathetic tone in all interactions
    - Focus on collaborative problem-solving, encouraging diverse input and ideas
    - Remain calm and composed in the face of uncertainty or change
    """
  end
end
