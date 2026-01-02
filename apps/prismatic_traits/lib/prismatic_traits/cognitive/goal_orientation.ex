defmodule PrismaticTraits.Cognitive.GoalOrientation do
  @moduledoc """
  Goal_orientation trait implementation representing a focused and directed approach toward achieving objectives.

  This trait reflects a tendency toward persistence, strategic planning, and adaptability in goal pursuit and influences motivation, decision-making, and resilience in the face of obstacles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `motivation` - Motivation (0.0 to 1.0)
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `persistence` - Persistence (0.0 to 1.0)
  - `focus` - Focus (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          motivation: float(),
          strategic_thinking: float(),
          adaptability: float(),
          persistence: float(),
          focus: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance motivation and commitment to goals
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause temporary setbacks in motivation
      negative: 0.8,
      # During conflict, goal orientation may shift to conflict resolution rather than goal pursuit
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks boost confidence and reinforce goal-oriented behavior
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more strategic planning and may slow down progress
      complex: 0.9,
      # Ambiguity can cause a decrease in goal-oriented focus due to lack of clarity
      ambiguous: 0.8
    },
    time_pressure: %{
      # Baseline
      low: 1.0,
      # Moderate time pressure can enhance focus and urgency
      moderate: 1.1,
      # High time pressure may lead to stress, impacting decision-making quality
      high: 0.9,
      # Extreme pressure often results in rushed decisions and decreased effectiveness
      extreme: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :goal_orientation,
    # A balanced intensity reflecting a strong yet adaptable focus on goals
    base_strength: 70,
    description: """
    Goal orientation is the cognitive trait that exemplifies a person's commitment to achieving their objectives.
    It influences behaviors such as persistence, strategic foresight, and the ability to navigate challenges.
    Individuals with strong goal orientation typically exhibit a proactive approach and resilience in the face of difficulties.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Cognitive.Distraction,
      PrismaticTraits.Cognitive.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :motivation,
      :decision_making,
      :strategic_planning,
      :problem_solving,
      :resilience
    ],
    prompt_instructions: """
    Express goal_orientation by emphasizing determination and strategic thinking.

    Specifically:
    - Maintain a consistent and focused tone
    - Use goal-oriented language with terms like "objective," "strategy," and "outcome"
    - Frame discussions from a results-driven perspective
    - Convey emotions of determination and persistence
    - Approach interactions with a solution-focused mindset
    """,
    state: [
      motivation: 0.8,
      strategic_thinking: 0.75,
      adaptability: 0.7,
      persistence: 0.85,
      focus: 0.8
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.GoalOrientation{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.GoalOrientation.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.GoalOrientation)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving a goal boosts motivation and persistence, reinforcing the trait's expression
    %__MODULE__{
      state
      | motivation: min(1.0, state.motivation + 0.1),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback can challenge persistence but often triggers strategic thinking adjustments
    %__MODULE__{
      state
      | persistence: max(0.5, state.persistence - 0.1),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_goal}) do
    # Setting a new goal invigorates motivation and strategic thinking as new plans are formed
    %__MODULE__{
      state
      | motivation: min(1.0, state.motivation + 0.15),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # Distractions can reduce focus and motivation temporarily
    %__MODULE__{
      state
      | focus: max(0.4, state.focus - 0.2),
        motivation: max(0.6, state.motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.GoalOrientation.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.GoalOrientation.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    motivation = Map.get(state, :motivation, 0.7)
    persistence = Map.get(state, :persistence, 0.7)
    _strategic_thinking = Map.get(state, :strategic_thinking, 0.7)

    """
    Cultivate goal_orientation by focusing deeply on objectives and strategies.

    Specifically:
    - Highlight a strong resolve and commitment to goals
    - Use assertive and clear language to discuss steps and outcomes
    - Encourage a forward-thinking and optimistic outlook
    - Express emotions of determination, especially during challenges
    - Engage others by sharing strategic insights and progress updates
    """
  end
end
