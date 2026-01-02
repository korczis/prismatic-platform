defmodule PrismaticTraits.Adaptive.Adaptability do
  @moduledoc """
  Adaptability trait implementation representing the capacity to adjust effectively to changing environments.

  This trait reflects a tendency toward flexibility, open-mindedness, and resilience, influencing how individuals respond to new challenges and unexpected changes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence, enhancing adaptability.
      positive: 1.2,
      # Baseline, neither enhancing nor diminishing adaptability.
      neutral: 1.0,
      # Negative interactions can temporarily reduce adaptability due to stress.
      negative: 0.8,
      # During conflict, adaptability may decrease as stress levels rise.
      conflict: 0.7
    },
    environment_change: %{
      # In a stable environment, adaptability remains constant.
      stable: 1.0,
      # In an evolving environment, adaptability increases as adjustments are made.
      evolving: 1.3,
      # In a volatile environment, adaptability can be challenged by uncertainty.
      volatile: 0.9,
      # During a crisis, adaptability may decrease as stress and urgency increase.
      crisis: 0.6
    },
    task_complexity: %{
      # Simple tasks do not significantly affect adaptability.
      simple: 1.0,
      # Moderate tasks slightly enhance adaptability as they require some adjustment.
      moderate: 1.1,
      # Complex tasks greatly enhance adaptability due to increased problem-solving.
      complex: 1.4,
      # Ambiguous tasks boost adaptability as they require innovative thinking.
      ambiguous: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :adaptive,
    category: :adaptability,
    base_strength: 70,
    description: """
    Adaptability represents the ability to adjust to new conditions and environments with ease.
    It influences behaviors such as embracing change, remaining flexible under pressure, and thinking creatively in dynamic situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :emotional_regulation,
      :flexible_thinking,
      :decision_making,
      :relationship_management
    ],
    prompt_instructions: """
    Express adaptability through a focus on openness and flexibility.

    Specifically:
    - Use an optimistic and forward-thinking tone
    - Emphasize possibilities and creative solutions
    - Frame experiences from a growth and learning perspective
    - Convey resilience and a positive outlook in challenges
    - Approach interactions with empathy and understanding
    """,
    state: [
      problem_solving: 0.8,
      emotional_regulation: 0.75,
      flexible_thinking: 0.85,
      decision_making: 0.7
    ]

  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Adaptive.Adaptability{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Adaptive.Adaptability.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Adaptive.Adaptability)
      true

  """
  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and enhances problem-solving and flexible thinking abilities.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        flexible_thinking: min(1.0, state.flexible_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes test emotional regulation and decision-making, potentially reducing adaptability temporarily.
    %__MODULE__{
      state
      | emotional_regulation: max(0.3, state.emotional_regulation - 0.2),
        decision_making: max(0.3, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks enhance problem-solving and flexible thinking as they require innovative solutions.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        flexible_thinking: min(1.0, state.flexible_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge emotional regulation and decision-making, potentially reducing their effectiveness.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.25),
        decision_making: max(0.2, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Adaptive.Adaptability.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{problem_solving: 0.8}
      iex> instructions = PrismaticTraits.Adaptive.Adaptability.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @impl true
  def prompt_instructions(state) do
    problem_solving = Map.get(state, :problem_solving, 0.8)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.75)
    flexible_thinking = Map.get(state, :flexible_thinking, 0.85)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Emphasize adaptability by demonstrating resilience and openness to change.

    Specifically:
    - Highlight problem-solving by embracing challenges as opportunities for growth
    - Maintain emotional regulation by staying calm and collected in the face of adversity
    - Enhance flexible thinking by considering multiple perspectives and solutions
    - Strengthen decision-making by evaluating options with clarity and confidence
    - Communicate with empathy, fostering collaborative and supportive interactions
    """
  end
end
