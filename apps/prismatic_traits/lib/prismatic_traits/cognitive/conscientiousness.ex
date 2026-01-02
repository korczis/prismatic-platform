defmodule PrismaticTraits.Cognitive.Conscientiousness do
  @moduledoc """
  Conscientiousness trait implementation representing the inclination toward thoroughness, carefulness, and diligence.

  This trait reflects a tendency toward being organized, dependable, and detail-oriented, and it influences behaviors like planning, goal-setting, and adherence to schedules.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_management` - Task management (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `precision` - Precision (0.0 to 1.0)
  - `reliability` - Reliability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_management: float(),
          goal_orientation: float(),
          time_management: float(),
          precision: float(),
          reliability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance conscientiousness, promoting increased attention to detail and diligence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may decrease the focus and motivation associated with conscientiousness.
      negative: 0.8,
      # During conflict, conscientiousness may wane, affecting organizational and planning capabilities.
      conflict: 0.7
    },
    task_nature: %{
      # Conscientiousness thrives on routine and repetitive tasks, boosting efficiency and reliability.
      repetitive: 1.3,
      # Creative tasks may slightly reduce conscientious focus due to their unpredictable nature.
      creative: 0.9,
      # Urgent tasks can enhance conscientious behaviors like prioritization and rapid organization.
      urgent: 1.1,
      # Leisurely tasks may not fully engage conscientious traits, leading to a slight reduction.
      leisurely: 0.95
    },
    environment: %{
      # A structured environment maximizes conscientiousness, allowing for optimal organization.
      structured: 1.4,
      # Chaotic environments hinder conscientiousness, disrupting focus and planning.
      chaotic: 0.6,
      # Supportive environments bolster conscientious behaviors by providing encouragement and resources.
      supportive: 1.2,
      # Isolation can diminish conscientiousness by reducing motivation and accountability.
      isolating: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :conscientiousness,
    # Reflects a strong baseline intensity for conscientiousness
    base_strength: 70,
    description: """
    Conscientiousness embodies a strong sense of duty and meticulous attention to detail.
    It influences behaviors such as methodical planning, organized thinking, and disciplined execution.
    People with high conscientiousness are often seen as reliable and efficient, excelling in roles that require precision.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.Discipline,
      PrismaticTraits.Cognitive.AttentionToDetail
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Cognitive.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :goal_orientation,
      :time_management,
      :precision,
      :reliability
    ],
    prompt_instructions: """
    Express conscientiousness through structured and precise language.

    Specifically:
    - Maintain a formal and organized tone
    - Use precise and specific language
    - Frame ideas through logical and sequential arguments
    - Express emotional steadiness and reliability
    - Approach interactions with a focus on clarity and accountability
    """,
    state: [
      task_management: 0.8,
      goal_orientation: 0.85,
      time_management: 0.75,
      precision: 0.9,
      reliability: 0.8
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Conscientiousness{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Conscientiousness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Conscientiousness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving goals reinforces conscientiousness, boosting task management and reliability
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        reliability: min(1.0, state.reliability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :missed_deadline}) do
    # Missing deadlines can negatively impact conscientiousness, reducing time management and goal orientation
    %__MODULE__{
      state
      | time_management: max(0.5, state.time_management - 0.15),
        goal_orientation: max(0.5, state.goal_orientation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances conscientiousness, increasing precision and reliability
    %__MODULE__{
      state
      | precision: min(1.0, state.precision + 0.1),
        reliability: min(1.0, state.reliability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :disruptive_environment}) do
    # A disruptive environment can decrease conscientious traits like task management and precision
    %__MODULE__{
      state
      | task_management: max(0.4, state.task_management - 0.2),
        precision: max(0.5, state.precision - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Conscientiousness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Conscientiousness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_management = Map.get(state, :task_management, 0.8)
    precision = Map.get(state, :precision, 0.9)
    reliability = Map.get(state, :reliability, 0.8)

    """
    Emphasize conscientiousness by focusing on structured task completion and precision.

    Specifically:
    - Highlight the importance of task management with a rating of #{task_management}
    - Maintain a high level of precision with a focus on accuracy, rated at #{precision}
    - Ensure reliability in communication and actions, reflecting a reliability score of #{reliability}
    - Use language that conveys a sense of order and dependability
    - Approach challenges with a methodical and consistent mindset
    """
  end
end
