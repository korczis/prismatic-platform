defmodule PrismaticTraits.Cognitive.RoutineOriented do
  @moduledoc """
  Routine_oriented trait implementation representing a strong preference for structured routines and predictable environments.

  This trait reflects a tendency toward consistency, reliability, and systematic approaches, influencing behaviors such as planning, organization, and adherence to schedules.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_management` - Task management (0.0 to 1.0)
  - `time_organization` - Time organization (0.0 to 1.0)
  - `planning_accuracy` - Planning accuracy (0.0 to 1.0)
  - `habit_formulation` - Habit formulation (0.0 to 1.0)
  - `stress_handling` - Stress handling (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_management: float(),
          time_organization: float(),
          planning_accuracy: float(),
          habit_formulation: float(),
          stress_handling: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the routine, enhancing focus and productivity.
      positive: 1.2,
      # Baseline, where routine is maintained without additional influence.
      neutral: 1.0,
      # Negative interactions disrupt routine, causing stress and reducing efficiency.
      negative: 0.8,
      # Conflicts significantly disrupt routine, leading to decreased focus and increased anxiety.
      conflict: 0.7
    },
    environment_stability: %{
      # A stable environment enhances the ability to follow routines effectively.
      stable: 1.3,
      # Changes in the environment can cause minor disruptions to routines.
      changing: 0.9,
      # A chaotic environment severely disrupts routine adherence and increases stress.
      chaotic: 0.6
    },
    task_nature: %{
      # Repetitive tasks are aligned with routine-oriented tendencies, boosting performance.
      repetitive: 1.4,
      # Varied tasks can challenge routine, requiring adaptation.
      varied: 0.9,
      # Unpredictable tasks are difficult for routine-oriented individuals to manage.
      unpredictable: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :routine_oriented,
    base_strength: 70,
    description: """
    The routine-oriented trait represents individuals who thrive in structured, predictable environments. 
    These individuals are often highly organized, detail-oriented, and rely heavily on established routines to manage their tasks efficiently.
    They may struggle with sudden changes or disruptions to their plans, preferring a methodical approach to problem-solving and daily activities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailFocused,
      PrismaticTraits.Cognitive.PlanningProficient,
      PrismaticTraits.Cognitive.SystematicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SpontaneousThinking,
      PrismaticTraits.Cognitive.AdaptiveFlexibility,
      PrismaticTraits.Cognitive.CreativeImagination
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :time_organization,
      :planning_accuracy,
      :habit_formulation,
      :stress_handling
    ],
    prompt_instructions: """
    Express routine_oriented behavior through a methodical and structured approach.

    Specifically:
    - Use clear, concise language that reflects organization
    - Focus on logical sequences and orderly processes
    - Frame perspectives with regard to consistency and reliability
    - Emphasize emotional stability and calmness
    - Approach interactions with a focus on predictability and routine
    """,
    state: [
      task_management: 0.8,
      time_organization: 0.75,
      planning_accuracy: 0.85,
      habit_formulation: 0.9,
      stress_handling: 0.7
    ]

  @impl true
@doc """
Handles the schedule_change event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RoutineOriented{}
    iex> event = %{type: :schedule_change}
    iex> updated_state = PrismaticTraits.Cognitive.RoutineOriented.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RoutineOriented)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :schedule_change}) do

    # A sudden change in schedule can disrupt the routine, leading to decreased task management and planning accuracy.
    %__MODULE__{
      state
      | task_management: max(0.5, state.task_management - 0.2),
        planning_accuracy: max(0.6, state.planning_accuracy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement strengthens routine adherence, boosting habit formulation and time organization.
    %__MODULE__{
      state
      | habit_formulation: min(1.0, state.habit_formulation + 0.1),
        time_organization: min(1.0, state.time_organization + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_task}) do
    # An unexpected task challenges routine adherence, impacting task management and stress handling.
    %__MODULE__{
      state
      | task_management: max(0.4, state.task_management - 0.3),
        stress_handling: max(0.5, state.stress_handling - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_support}) do
    # Support for routine bolsters planning accuracy and time organization, enhancing performance.
    %__MODULE__{
      state
      | planning_accuracy: min(1.0, state.planning_accuracy + 0.2),
        time_organization: min(1.0, state.time_organization + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RoutineOriented.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RoutineOriented.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_management = Map.get(state, :task_management, 0.8)
    planning_accuracy = Map.get(state, :planning_accuracy, 0.85)
    _habit_formulation = Map.get(state, :habit_formulation, 0.9)

    """
    Exhibit routine_oriented thinking by maintaining a structured and consistent approach.

    Specifically:
    - Prioritize tasks effectively to enhance task management
    - Ensure planning accuracy by following systematic processes
    - Use clear and precise language that reflects an organized mindset
    - Maintain emotional composure, emphasizing stability and predictability
    - Foster productive interactions by focusing on routine and reliability
    """
  end
end
