defmodule PrismaticTraits.Cognitive.Pragmatism do
  @moduledoc """
  Pragmatism trait implementation representing a practical, results-oriented approach to problem-solving.

  This trait reflects a tendency toward practical decision-making and influences behaviors such as adaptability, efficiency, and goal-oriented thinking.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `efficiency` - Efficiency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          goal_setting: float(),
          adaptability: float(),
          efficiency: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as receiving constructive feedback, enhances practicality by boosting confidence in decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions, such as criticism without solutions, can dampen pragmatic decision-making.
      negative: 0.8,
      # During conflicts, pragmatism may manifest as focusing on resolving issues quickly, but with reduced efficiency.
      conflict: 0.7
    },
    decision_making: %{
      # A structured decision-making context enhances pragmatic approaches by providing clear frameworks.
      structured: 1.3,
      # Flexibility allows for innovation within pragmatic boundaries.
      flexible: 1.1,
      # Chaos reduces the effectiveness of pragmatic thinking as it relies on order and predictability.
      chaotic: 0.6,
      # Ambiguity challenges pragmatism but can stimulate creative problem-solving.
      ambiguous: 0.75
    },
    goal_orientation: %{
      # Pragmatism thrives in short-term goal contexts, enhancing focus and efficiency.
      short_term: 1.4,
      # Balanced approach to long-term goals, maintaining baseline pragmatism.
      long_term: 1.0,
      # Unclear goals hinder pragmatic effectiveness due to lack of direction.
      unclear: 0.7,
      # Conflicting goals may significantly reduce pragmatic efficiency.
      conflicting: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :pragmatism,
    # Reflects a strong, but not overwhelming, baseline intensity for pragmatic thinking
    base_strength: 70,
    description: """
    Pragmatism represents a practical and results-oriented approach, focusing on efficiency and adaptability.
    It influences behaviors such as making quick yet informed decisions, adapting plans to changing circumstances, and prioritizing feasible solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Efficiency,
      PrismaticTraits.Cognitive.GoalOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Idealism,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :goal_setting,
      :adaptability,
      :efficiency
    ],
    prompt_instructions: """
    Express pragmatism by emphasizing practical and efficient solutions.

    Specifically:
    - Use straightforward and clear language
    - Focus on tangible outcomes and real-world applications
    - Frame problems in terms of achievable solutions
    - Demonstrate calm and rational emotional expression
    - Prioritize direct and goal-oriented interactions
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      goal_setting: 0.7,
      adaptability: 0.85,
      efficiency: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Pragmatism{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Pragmatism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Pragmatism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances decision-making and efficiency, boosting confidence in pragmatic solutions.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        efficiency: min(1.0, state.efficiency + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce confidence in decision-making and adaptability temporarily.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        adaptability: max(0.6, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving goals enhances problem solving and reinforces pragmatic approaches.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict can decrease efficiency and decision-making ability as focus shifts to resolution.
    %__MODULE__{
      state
      | efficiency: max(0.5, state.efficiency - 0.15),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Pragmatism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Pragmatism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    problem_solving = Map.get(state, :problem_solving, 0.75)

    """
    Express pragmatism by focusing on clear and achievable outcomes.

    Specifically:
    - Use concise and direct language to communicate ideas
    - Prioritize solutions that are immediately applicable
    - Maintain a calm and rational demeanor, especially in challenging situations
    - Approach interactions with a goal-oriented mindset
    - Encourage constructive dialogue that leads to tangible results
    """
  end
end
