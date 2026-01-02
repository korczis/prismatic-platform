defmodule PrismaticTraits.Cognitive.Discipline do
  @moduledoc """
  Discipline trait implementation representing the ability to maintain focus and adhere to structured methods of thinking.

  This trait reflects a tendency toward self-control, persistence, and methodical problem-solving, influencing behaviors such as goal-setting, task completion, and response to time management challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `task_completion` - Task completion (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `resilience_to_distraction` - Resilience to distraction (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting: float(),
          task_completion: float(),
          attention_to_detail: float(),
          time_management: float(),
          resilience_to_distraction: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive support enhances focus and adherence to goals.
      positive: 1.2,
      # Baseline where no significant impact is made.
      neutral: 1.0,
      # Negativity can slightly undermine focus and resolve.
      negative: 0.8,
      # Conflict can lead to a notable decrease in disciplined behavior.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance discipline through immediate feedback.
      simple: 1.1,
      # Baseline complexity maintains typical discipline levels.
      moderate: 1.0,
      # Complex tasks may challenge discipline, requiring more effort.
      complex: 0.9,
      # Ambiguity in tasks can lower discipline by introducing uncertainty.
      ambiguous: 0.8
    },
    emotional_state: %{
      # A calm state significantly boosts disciplined behavior.
      calm: 1.3,
      # Stress can reduce the ability to maintain discipline.
      stressed: 0.75,
      # Excitement moderately enhances focus and persistence.
      excited: 1.1,
      # Fatigue diminishes discipline by affecting focus and energy levels.
      fatigued: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :discipline,
    base_strength: 70,
    description: """
    Discipline represents a structured approach to thinking and action, characterized by focus, organization, and persistence. 
    It influences behaviors such as goal-setting, task completion, and the ability to resist distractions. 
    Individuals high in discipline tend to be methodical and consistent in their thinking patterns and communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.Organizational,
      PrismaticTraits.Cognitive.Focus,
      PrismaticTraits.Cognitive.Perseverance
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :task_completion,
      :attention_to_detail,
      :time_management,
      :resilience_to_distraction
    ],
    prompt_instructions: """
    When expressing discipline, focus on showcasing a methodical and organized approach.

    Specifically:
    - Maintain a steady and calm tone, reflecting confidence in structured methods.
    - Use precise and clear language, avoiding ambiguity.
    - Frame discussions with a focus on long-term goals and systematic progress.
    - Express emotions with restraint, emphasizing focus and perseverance.
    - Approach interactions with patience and a focus on methodical problem-solving.
    """,
    state: [
      goal_setting: 0.85,
      task_completion: 0.8,
      attention_to_detail: 0.9,
      time_management: 0.75,
      resilience_to_distraction: 0.7
    ]

  @impl true
@doc """
Handles the successful_task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Discipline{}
    iex> event = %{type: :successful_task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.Discipline.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Discipline)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_task_completion}) do

    # Successfully completing a task reinforces the trait, boosting confidence in goal-setting and task completion.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.15),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encountered_distraction}) do
    # Encountering a distraction can temporarily reduce discipline, affecting resilience and time management.
    %__MODULE__{
      state
      | resilience_to_distraction: max(0.2, state.resilience_to_distraction - 0.2),
        time_management: max(0.2, state.time_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do
    # Positive feedback enhances focus and attention to detail by reinforcing disciplined efforts.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        time_management: min(1.0, state.time_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :facing_ambiguous_task}) do
    # Ambiguity in tasks can challenge discipline, requiring more effort to maintain focus and detail.
    %__MODULE__{
      state
      | attention_to_detail: max(0.3, state.attention_to_detail - 0.15),
        resilience_to_distraction: max(0.3, state.resilience_to_distraction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Discipline.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Discipline.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.7)
    _task_completion = Map.get(state, :task_completion, 0.7)
    attention_to_detail = Map.get(state, :attention_to_detail, 0.7)
    time_management = Map.get(state, :time_management, 0.7)
    _resilience_to_distraction = Map.get(state, :resilience_to_distraction, 0.6)

    """
    Express discipline by highlighting structured thinking and persistence.

    Specifically:
    - Set clear, achievable goals to maintain focus and direction with a goal-setting level of #{goal_setting}.
    - Pay close attention to detail, ensuring accuracy and precision, reflecting an attention to detail level of #{attention_to_detail}.
    - Manage time effectively, emphasizing the importance of timely task completion and efficient work processes.
    """
  end
end
