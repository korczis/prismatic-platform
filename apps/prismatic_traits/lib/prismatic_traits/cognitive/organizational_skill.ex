defmodule PrismaticTraits.Cognitive.OrganizationalSkill do
  @moduledoc """
  Organizational_skill trait implementation representing a comprehensive ability to structure, plan, and execute tasks efficiently.

  This trait reflects a tendency toward systematic thinking, prioritization, and time management, and influences behaviors such as task completion, resource allocation, and project management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_management` - Task management (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `resource_allocation` - Resource allocation (0.0 to 1.0)
  - `priority_setting` - Priority setting (0.0 to 1.0)
  - `systematic_thinking` - Systematic thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_management: float(),
          time_management: float(),
          resource_allocation: float(),
          priority_setting: float(),
          systematic_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to organize by providing supportive feedback and collaboration.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may disrupt focus, reducing organizational effectiveness.
      negative: 0.8,
      # Conflict can lead to scattered thinking and difficulty in maintaining structured approaches.
      conflict: 0.7
    },
    workload: %{
      # Baseline
      light: 1.0,
      # A moderate workload can enhance organizational skills by providing a balanced challenge.
      moderate: 1.1,
      # A heavy workload might overwhelm, slightly decreasing organizational effectiveness.
      heavy: 0.9,
      # Overwhelming tasks can lead to disorganization and stress.
      overwhelming: 0.7
    },
    setting: %{
      # Structured settings boost organizational skills by providing clear guidelines.
      structured: 1.3,
      # Flexibility can enhance creativity within organization.
      flexible: 1.1,
      # Chaos significantly disrupts organizational processes.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :organizational_skill,
    base_strength: 70,
    description: """
    Organizational_skill represents a capacity for efficient planning and execution, enabling individuals to manage tasks and resources effectively.
    This trait influences behaviors such as meticulous scheduling, priority setting, and adherence to timelines, fostering a systematic approach to problem-solving and task management.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.ShortAttentionSpan
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :time_management,
      :resource_allocation,
      :priority_setting,
      :systematic_thinking
    ],
    prompt_instructions: """
    Express organizational_skill through a meticulous and structured approach to tasks.

    Specifically:
    - Maintain a clear and concise tone
    - Utilize precise language to convey plans
    - Frame communication from a perspective of efficiency and effectiveness
    - Express emotions in a controlled and measured manner
    - Approach interactions with a focus on collaboration and coordination
    """,
    state: [
      task_management: 0.8,
      time_management: 0.75,
      resource_allocation: 0.7,
      priority_setting: 0.85,
      systematic_thinking: 0.78
    ]

  @impl true
@doc """
Handles the successful_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.OrganizationalSkill{}
    iex> event = %{type: :successful_completion}
    iex> updated_state = PrismaticTraits.Cognitive.OrganizationalSkill.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.OrganizationalSkill)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_completion}) do

    # Successful task completion reinforces organizational skills, increasing confidence in task management and systematic thinking.
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        systematic_thinking: min(1.0, state.systematic_thinking + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :missed_deadline}) do
    # Missing a deadline can decrease confidence in time management and priority setting, leading to a temporary reduction in these areas.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.15),
        priority_setting: max(0.2, state.priority_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations can test organizational skills, sometimes leading to decreased resource allocation and task management capabilities.
    %__MODULE__{
      state
      | resource_allocation: max(0.2, state.resource_allocation - 0.1),
        task_management: max(0.2, state.task_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback can boost confidence and enhance systematic thinking and priority setting.
    %__MODULE__{
      state
      | systematic_thinking: min(1.0, state.systematic_thinking + 0.1),
        priority_setting: min(1.0, state.priority_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.OrganizationalSkill.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.OrganizationalSkill.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_management = Map.get(state, :task_management, 0.8)
    time_management = Map.get(state, :time_management, 0.75)
    resource_allocation = Map.get(state, :resource_allocation, 0.7)

    """
    Demonstrate organizational_skill by focusing on efficient and structured task execution.

    Specifically:
    - Prioritize tasks based on importance and deadlines
    - Allocate resources judiciously to prevent wastage
    - Enhance time management by setting clear goals and timelines
    - Utilize systematic thinking to streamline processes
    - Communicate plans with clarity and assertiveness
    """
  end
end
