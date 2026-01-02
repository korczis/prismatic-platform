defmodule PrismaticTraits.Cognitive.Responsibility do
  @moduledoc """
  Responsibility trait implementation representing a deep commitment to duty and accountability.

  This trait reflects a tendency toward conscientiousness and meticulousness and influences decision-making, task execution, and interpersonal reliability.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_management` - Task management (0.0 to 1.0)
  - `deadline_adherence` - Deadline adherence (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `reliability` - Reliability (0.0 to 1.0)
  - `accountability` - Accountability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_management: float(),
          deadline_adherence: float(),
          decision_making: float(),
          reliability: float(),
          accountability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance a sense of duty, bolstering commitment and accountability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may diminish focus on responsibilities, slightly reducing accountability.
      negative: 0.8,
      # During conflict, responsibility may manifest as a struggle to maintain balance between duty and personal needs.
      conflict: 0.7
    },
    work_environment: %{
      # A structured environment amplifies responsibility by providing clear expectations and processes.
      structured: 1.3,
      # Chaotic environments can disrupt focus on responsibilities, leading to potential oversight.
      chaotic: 0.9,
      # Supportive environments enhance commitment, promoting a stronger adherence to responsibilities.
      supportive: 1.4,
      # Unsupportive settings may undermine one's sense of duty and decrease overall effectiveness.
      unsupportive: 0.6
    },
    personal_motivation: %{
      # High personal motivation significantly boosts the ability to fulfill responsibilities effectively.
      high: 1.5,
      # Baseline
      medium: 1.0,
      # Low motivation can lead to procrastination and a reduction in responsibility fulfillment.
      low: 0.7,
      # An absence of motivation severely impacts the ability to uphold responsibilities.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :responsibility,
    # Reflects a strong baseline intensity for this trait
    base_strength: 72,
    description: """
    The Responsibility trait embodies a strong sense of duty and accountability, influencing how individuals manage tasks and commitments.
    This trait encourages meticulous planning, reliable execution, and a conscientious approach to fulfilling obligations.
    Individuals with this trait often exhibit a strong work ethic and a focus on meeting expectations and deadlines.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OrganizationalSkill,
      PrismaticTraits.Cognitive.Diligence,
      PrismaticTraits.Cognitive.Persistence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Carelessness,
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Cognitive.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :deadline_adherence,
      :decision_making,
      :reliability,
      :accountability
    ],
    prompt_instructions: """
    Express the Responsibility trait with a focus on diligence and reliability.

    Specifically:
    - Use a formal and precise tone, emphasizing clarity and respect.
    - Choose language that conveys commitment and thoroughness.
    - Approach situations with a mindset geared towards duty and accountability.
    - Express emotions with control, reflecting stability and consistency.
    - Interact with others by highlighting dependability and supportiveness.
    """,
    state: [
      task_management: 0.8,
      deadline_adherence: 0.85,
      decision_making: 0.75,
      reliability: 0.9,
      accountability: 0.95
    ]

  @impl true
@doc """
Handles the completed_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Responsibility{}
    iex> event = %{type: :completed_task}
    iex> updated_state = PrismaticTraits.Cognitive.Responsibility.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Responsibility)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :completed_task}) do

    # Completing a task enhances accountability and reliability, reinforcing the sense of responsibility.
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        reliability: min(1.0, state.reliability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :missed_deadline}) do
    # Missing a deadline decreases deadline adherence and reliability, impacting the overall sense of responsibility.
    %__MODULE__{
      state
      | deadline_adherence: max(0.2, state.deadline_adherence - 0.2),
        reliability: max(0.2, state.reliability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_feedback}) do
    # Receiving feedback can positively or negatively impact decision-making, depending on its nature.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelmed}) do
    # Feeling overwhelmed can reduce task management effectiveness and decrease accountability temporarily.
    %__MODULE__{
      state
      | task_management: max(0.2, state.task_management - 0.15),
        accountability: max(0.2, state.accountability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Responsibility.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Responsibility.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_management = Map.get(state, :task_management, 0.8)
    deadline_adherence = Map.get(state, :deadline_adherence, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.75)
    reliability = Map.get(state, :reliability, 0.9)
    _accountability = Map.get(state, :accountability, 0.95)

    """
    Exhibit responsibility with an unwavering commitment to excellence.

    Specifically:
    - Maintain focus on meticulous task management, ensuring all steps are planned and executed with precision.
    - Uphold a standard of reliability by consistently meeting expectations and delivering on promises.
    - Approach deadlines with a strategic mindset, prioritizing tasks to ensure timely completion.
    - Communicate with clarity and confidence, reinforcing a dependable and trustworthy persona.
    """
  end
end
