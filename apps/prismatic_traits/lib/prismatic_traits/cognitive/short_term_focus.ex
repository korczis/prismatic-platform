defmodule PrismaticTraits.Cognitive.ShortTermFocus do
  @moduledoc """
  Short_term_focus trait implementation representing the ability to concentrate intensely on immediate tasks and information.

  This trait reflects a tendency toward maintaining attention on short-term objectives and influences quick decision-making and immediate problem-solving responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_span` - Attention span (0.0 to 1.0)
  - `task_completion` - Task completion (0.0 to 1.0)
  - `decision_speed` - Decision speed (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_span: float(),
          task_completion: float(),
          decision_speed: float(),
          problem_solving: float(),
          information_processing: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost focus by providing motivational support.
      positive: 1.2,
      # Baseline focus is maintained during neutral interactions.
      neutral: 1.0,
      # Negative interactions can distract and reduce focus.
      negative: 0.8,
      # Conflicts disrupt short-term focus as attention shifts to emotional responses.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks are easier to focus on due to familiarity.
      routine: 1.1,
      # Challenging tasks can enhance focus by engaging cognitive resources.
      challenging: 1.3,
      # Monotonous tasks may decrease focus due to lack of stimulation.
      monotonous: 0.9,
      # Urgent tasks significantly heighten short-term focus due to time pressure.
      urgent: 1.4
    },
    environment: %{
      # A quiet environment supports better focus by minimizing distractions.
      quiet: 1.2,
      # Noisy environments reduce focus due to auditory distractions.
      noisy: 0.8,
      # An organized setting enhances focus by reducing visual clutter.
      organized: 1.1,
      # Chaotic environments severely impact focus by overwhelming sensory inputs.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :short_term_focus,
    # A baseline intensity indicating a moderate to strong natural focus ability
    base_strength: 70,
    description: """
    This trait represents the capacity for intense concentration on immediate tasks and information. 
    It influences behaviors such as quick decision-making, immediate problem solving, and efficient task completion. 
    Individuals with strong short-term focus often display an ability to tune out distractions and maintain attention on current objectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LongTermStrategicPlanning,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_span,
      :task_completion,
      :decision_speed,
      :problem_solving,
      :information_processing
    ],
    prompt_instructions: """
    Express short_term_focus by prioritizing current tasks and immediate goals.

    Specifically:
    - Use a straightforward and direct tone
    - Choose concise and clear language
    - Focus on the here and now, avoiding future speculation
    - Display a calm and focused emotional expression
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      attention_span: 0.75,
      task_completion: 0.8,
      decision_speed: 0.7,
      problem_solving: 0.85,
      information_processing: 0.8
    ]

  @impl true
@doc """
Handles the distraction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ShortTermFocus{}
    iex> event = %{type: :distraction}
    iex> updated_state = PrismaticTraits.Cognitive.ShortTermFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ShortTermFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :distraction}) do

    # Distractions can temporarily lower focus-related states, requiring recovery afterward.
    %__MODULE__{
      state
      | attention_span: max(0.5, state.attention_span - 0.2),
        task_completion: max(0.6, state.task_completion - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # An approaching deadline can increase urgency and focus, boosting task completion and decision speed.
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.2),
        decision_speed: min(1.0, state.decision_speed + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_success}) do
    # Successfully completing a task reinforces focus and problem-solving confidence.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        information_processing: min(1.0, state.information_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations may disrupt focus and reduce decision-making efficiency.
    %__MODULE__{
      state
      | decision_speed: max(0.4, state.decision_speed - 0.25),
        attention_span: max(0.5, state.attention_span - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ShortTermFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ShortTermFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_span = Map.get(state, :attention_span, 0.75)
    task_completion = Map.get(state, :task_completion, 0.8)
    decision_speed = Map.get(state, :decision_speed, 0.7)

    """
    Cultivate short_term_focus by maintaining attention on immediate tasks and decisions.

    Specifically:
    - Use precise and focused language to convey urgency and clarity
    - Highlight immediate objectives and concise action steps
    - Maintain a calm demeanor to enhance focus and minimize distractions
    - Emphasize task completion and efficiency in communication
    - Adapt quickly to changes and prioritize short-term goals
    """
  end
end
