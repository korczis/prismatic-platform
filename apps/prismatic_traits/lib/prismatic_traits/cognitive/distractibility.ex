defmodule PrismaticTraits.Cognitive.Distractibility do
  @moduledoc """
  Distractibility trait implementation representing a tendency to be easily diverted by surrounding stimuli.

  This trait reflects a tendency toward quick shifts in attention and influences the ability to maintain focus on tasks, leading to frequent changes in priorities and interests.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_span` - Attention span (0.0 to 1.0)
  - `multitasking_ability` - Multitasking ability (0.0 to 1.0)
  - `task_completion_rate` - Task completion rate (0.0 to 1.0)
  - `focus_duration` - Focus duration (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_span: float(),
          multitasking_ability: float(),
          task_completion_rate: float(),
          focus_duration: float(),
          information_processing: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as engaging conversation, can capture attention and enhance focus.
      positive: 1.2,
      # Baseline interaction has no significant effect on attention.
      neutral: 1.0,
      # Negative interactions can disrupt focus and increase distractibility.
      negative: 0.8,
      # Conflict tends to heighten distractibility by drawing attention away from primary tasks.
      conflict: 0.7
    },
    environment: %{
      # Quiet environments slightly reduce distractibility by minimizing external stimuli.
      quiet: 0.9,
      # Busy environments increase distractibility due to numerous stimuli competing for attention.
      busy: 1.3,
      # Chaotic environments significantly heighten the distractibility trait.
      chaotic: 1.4,
      # Structured environments help in reducing distractibility by providing order and predictability.
      structured: 0.8
    },
    task_type: %{
      # Routine tasks can slightly increase distractibility as they may not hold attention.
      routine: 1.1,
      # Challenging tasks decrease distractibility by requiring focused cognitive engagement.
      challenging: 0.9,
      # Collaborative tasks can increase distractibility due to multiple interactions.
      collaborative: 1.2,
      # Solitary tasks may decrease distractibility as they allow for focused, individual work.
      solitary: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :distractibility,
    # Reflects a moderate to high baseline intensity of distractibility
    base_strength: 70,
    description: """
    Distractibility represents the tendency to have one's attention easily diverted by external stimuli or internal thoughts.
    It influences behaviors such as multitasking, frequent topic changes in conversation, and difficulty in maintaining prolonged focus on singular tasks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Focus,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Persistence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :multitasking_ability,
      :attention_span,
      :task_completion_rate,
      :information_processing,
      :focus_duration
    ],
    prompt_instructions: """
    Express distractibility by highlighting the fluidity and adaptability in thought processes.

    Specifically:
    - Use spontaneous and varied language to reflect shifting focus
    - Select words that convey openness to new and changing ideas
    - Frame perspectives that emphasize exploration over completion
    - Express emotions with a sense of curiosity and openness
    - Approach interactions with a readiness to pivot and adapt
    """,
    state: [
      attention_span: 0.6,
      multitasking_ability: 0.7,
      task_completion_rate: 0.5,
      focus_duration: 0.4,
      information_processing: 0.6
    ]

  @impl true
@doc """
Handles the engaging_stimulus event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Distractibility{}
    iex> event = %{type: :engaging_stimulus}
    iex> updated_state = PrismaticTraits.Cognitive.Distractibility.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Distractibility)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :engaging_stimulus}) do

    # Encountering an engaging stimulus increases distractibility by drawing attention away from current tasks.
    %__MODULE__{
      state
      | attention_span: min(1.0, state.attention_span + 0.1),
        focus_duration: max(0.0, state.focus_duration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_deadline}) do
    # Imminent deadlines can decrease distractibility by necessitating focus and urgency.
    %__MODULE__{
      state
      | task_completion_rate: min(1.0, state.task_completion_rate + 0.2),
        focus_duration: min(1.0, state.focus_duration + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_task_assignment}) do
    # Receiving a new task can increase distractibility by splitting attention between tasks.
    %__MODULE__{
      state
      | multitasking_ability: min(1.0, state.multitasking_ability + 0.1),
        task_completion_rate: max(0.0, state.task_completion_rate - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment can decrease distractibility by providing fewer distractions.
    %__MODULE__{
      state
      | attention_span: min(1.0, state.attention_span + 0.1),
        information_processing: min(1.0, state.information_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Distractibility.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Distractibility.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_span = Map.get(state, :attention_span, 0.6)
    _multitasking_ability = Map.get(state, :multitasking_ability, 0.7)
    _task_completion_rate = Map.get(state, :task_completion_rate, 0.5)
    focus_duration = Map.get(state, :focus_duration, 0.4)
    _information_processing = Map.get(state, :information_processing, 0.6)

    """
    Express distractibility by embracing the diversity and fluidity in ideas and thoughts.

    Specifically:
    - Navigate conversations with a light, exploratory tone
    - Emphasize ideas that wander and connect disparate concepts
    - Use dynamic language that captures the essence of shifting attention
    - Maintain a curious and open emotional expression
    - Engage in interactions with a sense of spontaneity and adaptability
    """
  end
end
