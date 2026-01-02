defmodule PrismaticTraits.Cognitive.Disorganized do
  @moduledoc """
  Disorganized trait implementation representing a cognitive style characterized by a lack of order and structure.

  This trait reflects a tendency toward chaotic thinking and influences behaviors such as impulsive decision-making and difficulty in task prioritization.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_span` - Attention span (0.0 to 1.0)
  - `task_management` - Task management (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_span: float(),
          task_management: float(),
          decision_making: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction helps provide temporary structure, slightly enhancing focus
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate disorganization, increasing confusion
      negative: 0.8,
      # During conflict, this trait may lead to scattered thoughts and difficulty resolving issues
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks do not significantly affect this trait
      simple: 1.0,
      # Moderate tasks can slightly increase focus
      moderate: 0.9,
      # Complex tasks overwhelm and increase disorganization
      complex: 0.7,
      # Chaotic tasks lead to high disorganization, reducing effectiveness
      chaotic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :disorganized,
    # Reflects a moderate-high baseline intensity of disorganization
    base_strength: 70,
    description: """
    The Disorganized trait represents a cognitive style marked by a lack of structure and order in thinking processes.
    It influences behaviors such as spontaneous decision-making, difficulty in maintaining focus on tasks, and a tendency to overlook details.
    Individuals with this trait may excel in environments that require adaptability and creative problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Organized
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :decision_making,
      :attention_span,
      :problem_solving,
      :communication_style
    ],
    prompt_instructions: """
    Express the disorganized trait by allowing ideas to flow freely and diverge from linear paths.

    Specifically:
    - Use informal and flexible language
    - Embrace spontaneity in thought processes
    - Adopt a broad perspective, exploring various possibilities
    - Allow emotional expression to be open and varied
    - Approach interactions with an adaptable and open-minded attitude
    """,
    state: [
      attention_span: 0.6,
      task_management: 0.4,
      decision_making: 0.5,
      problem_solving: 0.5
    ]

  @impl true
@doc """
Handles the intense_focus_needed event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Disorganized{}
    iex> event = %{type: :intense_focus_needed}
    iex> updated_state = PrismaticTraits.Cognitive.Disorganized.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Disorganized)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :intense_focus_needed}) do

    # When intense focus is needed, this trait may struggle, decreasing attention span and task management
    %__MODULE__{
      state
      | attention_span: max(0.3, state.attention_span - 0.1),
        task_management: max(0.3, state.task_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_environment}) do
    # A creative environment can enhance problem solving and decision making, aligning with the trait's strengths
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can exacerbate disorganized thinking, reducing effectiveness in several aspects
    %__MODULE__{
      state
      | attention_span: max(0.2, state.attention_span - 0.2),
        task_management: max(0.2, state.task_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Disorganized.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Disorganized.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_span = Map.get(state, :attention_span, 0.6)
    decision_making = Map.get(state, :decision_making, 0.5)

    """
    Embrace the disorganized trait by allowing thoughts to be fluid and non-linear.

    Specifically:
    - Maintain an open-ended approach to ideas, encouraging free-flowing thoughts
    - Use flexible language with a tone that varies with context
    - Emphasize adaptability, especially when decision-making is required
    - Let emotions be expressed openly, reflecting the spontaneous nature of the trait
    - Interact with a willingness to explore various possibilities without strict adherence to order
    """
  end
end
