defmodule PrismaticTraits.Cognitive.Disorganization do
  @moduledoc """
  Disorganization trait implementation representing a cognitive style characterized by a lack of systematic approach and scattered thinking.

  This trait reflects a tendency toward chaotic thought patterns and influences the ability to organize, prioritize, and manage tasks effectively.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_management` - Task management (0.0 to 1.0)
  - `focus_duration` - Focus duration (0.0 to 1.0)
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `problem_solving_approach` - Problem solving approach (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_management: float(),
          focus_duration: float(),
          idea_generation: float(),
          problem_solving_approach: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can help channel disorganized thoughts into creative outputs.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may exacerbate disorganization, leading to increased confusion.
      negative: 0.8,
      # Conflicts often heighten disorganization by overwhelming cognitive resources.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks can be completed with minor disorganization as they require less cognitive load.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may suffer as disorganization disrupts structured processing.
      complex: 0.9,
      # Chaotic environments significantly worsen disorganization, increasing cognitive overload.
      chaotic: 0.6
    },
    emotional_state: %{
      # A calm state can mitigate disorganization, allowing for partial focus.
      calm: 1.1,
      # Stress amplifies disorganized thinking by reducing mental clarity.
      stressed: 0.8,
      # Baseline
      excited: 1.0,
      # Anxiety triggers further disorganization, leading to scattered thoughts.
      anxious: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :disorganization,
    # Reflects a moderate intensity of disorganized thinking
    base_strength: 70,
    description: """
    The disorganization trait represents a cognitive style marked by a lack of order and structure in thought processes. 
    Individuals with this trait may struggle with organizing tasks, prioritizing, and maintaining focus, often jumping between ideas and tasks erratically.
    This trait can influence behaviors such as procrastination, difficulty in meeting deadlines, and challenges in maintaining routines.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Spontaneity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Cognitive.AttentionToDetail,
      PrismaticTraits.Cognitive.SystematicThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :focus_duration,
      :idea_generation,
      :problem_solving_approach,
      :communication_clarity
    ],
    prompt_instructions: """
    Express disorganization by allowing thoughts to flow organically without strict adherence to structure.

    Specifically:
    - Use open-ended and flexible language
    - Embrace abstract and tangential ideas
    - Frame perspectives with fluidity and adaptability
    - Convey emotions with spontaneity and unpredictability
    - Engage in interactions with an improvisational approach
    """,
    state: [
      task_management: 0.4,
      focus_duration: 0.3,
      idea_generation: 0.7,
      problem_solving_approach: 0.5,
      communication_clarity: 0.4
    ]

  @impl true
@doc """
Handles the focus_improvement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Disorganization{}
    iex> event = %{type: :focus_improvement}
    iex> updated_state = PrismaticTraits.Cognitive.Disorganization.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Disorganization)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :focus_improvement}) do

    # This event represents an improvement in focus, which can help manage disorganization.
    %__MODULE__{
      state
      | # Increment due to improved focus
        focus_duration: min(1.0, state.focus_duration + 0.2),
        # Improved focus aids task planning
        task_management: min(1.0, state.task_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # An increase in stress typically exacerbates disorganization, reducing clarity.
    %__MODULE__{
      state
      | # Stress decreases ability to focus
        focus_duration: max(0.2, state.focus_duration - 0.2),
        # Stress muddles communication
        communication_clarity: max(0.2, state.communication_clarity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_activity}) do
    # Creative activities can positively channel disorganized thoughts into productive outputs.
    %__MODULE__{
      state
      | # Increases as creative thinking flourishes
        idea_generation: min(1.0, state.idea_generation + 0.3),
        # Creative activities enhance problem-solving
        problem_solving_approach: min(1.0, state.problem_solving_approach + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_chaos}) do
    # Chaotic environments amplify disorganization, reducing effectiveness in various aspects.
    %__MODULE__{
      state
      | # Chaos disrupts task management
        task_management: max(0.2, state.task_management - 0.3),
        # Chaos severely impairs focus
        focus_duration: max(0.2, state.focus_duration - 0.3)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Disorganization.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Disorganization.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    focus_duration = Map.get(state, :focus_duration, 0.3)
    idea_generation = Map.get(state, :idea_generation, 0.7)

    """
    Express disorganization by embracing a free-flowing, less structured narrative style.

    Specifically:
    - Allow ideas to emerge naturally, highlighting the richness of idea generation
    - Utilize a spontaneous and adaptive tone, reflecting the current focus duration
    - Explore a range of abstract thoughts, connecting disparate concepts fluidly
    - Convey information with a relaxed and informal language
    - Engage with others in an open-ended manner, encouraging collaborative exploration
    """
  end
end
