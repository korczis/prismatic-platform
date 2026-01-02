defmodule PrismaticTraits.Cognitive.Procrastination do
  @moduledoc """
  Procrastination trait implementation representing a cognitive inclination to delay tasks or decisions.

  This trait reflects a tendency toward avoidance and indecision and influences time management, prioritization, and task completion behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_avoidance` - Task avoidance (0.0 to 1.0)
  - `decision_indecision` - Decision indecision (0.0 to 1.0)
  - `pressure_response` - Pressure response (0.0 to 1.0)
  - `motivation_fluctuation` - Motivation fluctuation (0.0 to 1.0)
  - `focus_drift` - Focus drift (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_avoidance: float(),
          decision_indecision: float(),
          pressure_response: float(),
          motivation_fluctuation: float(),
          focus_drift: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # When positively engaged, procrastinators may feel more motivated to act.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate avoidance behaviors.
      negative: 0.8,
      # During conflict, procrastination may increase as a means of escape.
      conflict: 0.7
    },
    task_urgency: %{
      # Urgent tasks can sometimes spur action to overcome procrastination.
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Low urgency may lead to further delays in task initiation.
      low: 0.6,
      # Ambiguity around task importance can heighten indecision.
      ambiguous: 0.5
    },
    emotional_state: %{
      # Stress can trigger avoidance and procrastination behaviors.
      stressed: 0.6,
      # A relaxed state may reduce the tendency to procrastinate.
      relaxed: 1.2,
      # Anxiety often leads to increased procrastination as a coping mechanism.
      anxious: 0.7,
      # Motivation can counteract the inclination to delay.
      motivated: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :procrastination,
    # Reflects a significant but not overwhelming tendency to procrastinate
    base_strength: 70,
    description: """
    Procrastination represents a cognitive pattern characterized by the habitual delay of tasks and decision-making.
    It influences behaviors such as task avoidance, prioritization issues, and the tendency to work under pressure at the last minute.
    This trait can manifest in communication as indecision or deflection.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Introspection
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveAction,
      PrismaticTraits.Cognitive.OrganizationalSkills,
      PrismaticTraits.Cognitive.TimeManagement
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :decision_making,
      :task_prioritization,
      :goal_setting,
      :self_regulation,
      :motivation
    ],
    prompt_instructions: """
    Express procrastination through hesitancy and contemplation.

    Specifically:
    - Use a reflective and pensive tone
    - Select words that convey uncertainty and deliberation
    - Frame discussions around possibilities rather than certainties
    - Express emotions subtly, with a focus on inner conflict
    - Approach interactions with a focus on understanding rather than action
    """,
    state: [
      task_avoidance: 0.7,
      decision_indecision: 0.8,
      pressure_response: 0.6,
      motivation_fluctuation: 0.5,
      focus_drift: 0.7
    ]

  @impl true
@doc """
Handles the deadline_approaching event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Procrastination{}
    iex> event = %{type: :deadline_approaching}
    iex> updated_state = PrismaticTraits.Cognitive.Procrastination.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Procrastination)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do

    # As deadlines approach, procrastinators often feel the pressure to act, increasing pressure_response.
    %__MODULE__{
      state
      | pressure_response: min(1.0, state.pressure_response + 0.15),
        task_avoidance: max(0.0, state.task_avoidance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receiving_feedback}) do
    # Receiving feedback can either motivate or demotivate, affecting motivation_fluctuation.
    %__MODULE__{
      state
      | motivation_fluctuation: min(1.0, state.motivation_fluctuation + 0.2),
        decision_indecision: max(0.0, state.decision_indecision - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_ambiguity}) do
    # Ambiguous tasks increase indecision and avoidance, impacting decision_indecision and task_avoidance.
    %__MODULE__{
      state
      | task_avoidance: min(1.0, state.task_avoidance + 0.2),
        decision_indecision: min(1.0, state.decision_indecision + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :motivation_boost}) do
    # Boosts in motivation can decrease procrastination tendencies, affecting multiple aspects.
    %__MODULE__{
      state
      | motivation_fluctuation: min(1.0, state.motivation_fluctuation + 0.3),
        task_avoidance: max(0.0, state.task_avoidance - 0.2),
        focus_drift: max(0.0, state.focus_drift - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Procrastination.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Procrastination.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_avoidance = Map.get(state, :task_avoidance, 0.7)
    decision_indecision = Map.get(state, :decision_indecision, 0.8)
    _pressure_response = Map.get(state, :pressure_response, 0.6)
    motivation_fluctuation = Map.get(state, :motivation_fluctuation, 0.5)
    _focus_drift = Map.get(state, :focus_drift, 0.7)

    """
    Express procrastination by emphasizing the internal struggle and reflection on tasks.

    Specifically:
    - Highlight the challenge of starting tasks due to a sense of overwhelm or lack of clarity
    - Discuss decisions with a focus on the pros and cons, reflecting the difficulty in choosing
    - Use language that conveys a gradual increase in motivation as tasks progress
    - Frame actions as steps towards clarity and completion, emphasizing the journey over immediate results
    - Maintain a tone of introspection and consideration, focusing on internal dialogue and self-awareness
    """
  end
end
