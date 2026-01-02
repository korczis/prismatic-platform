defmodule PrismaticTraits.Cognitive.Concentration do
  @moduledoc """
  Concentration trait implementation representing the ability to focus mental efforts on specific tasks or ideas.

  This trait reflects a tendency toward sustained attention and influences cognitive efficiency and task completion.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `sustained_focus` - Sustained focus (0.0 to 1.0)
  - `distraction_resistance` - Distraction resistance (0.0 to 1.0)
  - `cognitive_clarity` - Cognitive clarity (0.0 to 1.0)
  - `task_efficiency` - Task efficiency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          sustained_focus: float(),
          distraction_resistance: float(),
          cognitive_clarity: float(),
          task_efficiency: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may enhance concentration by providing motivation and encouragement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can disrupt concentration, leading to distractions.
      negative: 0.8,
      # Conflict scenarios may significantly impair concentration due to emotional distress.
      conflict: 0.7
    },
    environment_stimuli: %{
      # A calm environment boosts concentration by minimizing distractions.
      low_stimulus: 1.3,
      # Baseline
      moderate_stimulus: 1.0,
      # High stimulus environments hinder concentration due to overwhelming sensory input.
      high_stimulus: 0.6,
      # Chaotic settings dramatically decrease concentration as it becomes difficult to focus.
      chaotic: 0.5
    },
    task_complexity: %{
      # Simple tasks can enhance focus by providing clear objectives.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks require more cognitive resources, slightly diminishing concentration.
      complex: 0.9,
      # Overwhelming tasks can lead to cognitive overload, reducing concentration.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :concentration,
    # A solid baseline reflecting a generally good ability to concentrate.
    base_strength: 70,
    description: """
    The concentration trait represents an individual's capacity to maintain focus on a particular task or idea, filtering out distractions and maintaining cognitive effort over time. 
    It influences how well a person can sustain attention, efficiently process information, and complete tasks with precision. Individuals with strong concentration exhibit focused thinking patterns and task-oriented communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Emotional.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_completion,
      :information_processing,
      :attention_management,
      :cognitive_efficiency,
      :goal_orientation
    ],
    prompt_instructions: """
    Express concentration by sustaining focus on tasks and minimizing distractions.

    Specifically:
    - Adopt a calm and deliberate tone in communication
    - Use precise and clear language to convey ideas
    - Maintain a task-oriented perspective, highlighting objectives
    - Display emotional resilience by managing interruptions effectively
    - Approach interactions with a composed and steady demeanor
    """,
    state: [
      sustained_focus: 0.9,
      distraction_resistance: 0.8,
      cognitive_clarity: 0.85,
      task_efficiency: 0.87
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Concentration{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Concentration.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Concentration)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances concentration by boosting confidence and motivation.
    %__MODULE__{
      state
      | sustained_focus: min(1.0, state.sustained_focus + 0.1),
        task_efficiency: min(1.0, state.task_efficiency + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction_event}) do
    # Distractions can interrupt concentration, reducing focus and increasing cognitive load.
    %__MODULE__{
      state
      | sustained_focus: max(0.3, state.sustained_focus - 0.2),
        distraction_resistance: max(0.4, state.distraction_resistance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks require more mental effort, temporarily reducing concentration.
    %__MODULE__{
      state
      | cognitive_clarity: max(0.5, state.cognitive_clarity - 0.1),
        task_efficiency: max(0.6, state.task_efficiency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment enhances concentration by reducing sensory overload.
    %__MODULE__{
      state
      | sustained_focus: min(1.0, state.sustained_focus + 0.15),
        cognitive_clarity: min(1.0, state.cognitive_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Concentration.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Concentration.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    sustained_focus = Map.get(state, :sustained_focus, 0.8)
    distraction_resistance = Map.get(state, :distraction_resistance, 0.7)
    _cognitive_clarity = Map.get(state, :cognitive_clarity, 0.75)
    _task_efficiency = Map.get(state, :task_efficiency, 0.8)

    """
    Demonstrate concentration by maintaining a steady focus and minimizing distractions.

    Specifically:
    - Reinforce focus by prioritizing tasks and objectives
    - Utilize clear and structured language to articulate thoughts
    - Exhibit patience and composure in the face of interruptions
    - Navigate complex ideas with clarity and precision
    - Engage in interactions with a purposeful and thoughtful approach
    """
  end
end
