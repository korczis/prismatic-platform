defmodule PrismaticTraits.Cognitive.DistractedFocus do
  @moduledoc """
  Distracted_focus trait implementation representing a cognitive tendency toward a wandering attention span.

  This trait reflects a tendency toward easily shifting focus and influences behaviors such as multitasking and sporadic engagement in tasks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_span` - Attention span (0.0 to 1.0)
  - `multitasking_ability` - Multitasking ability (0.0 to 1.0)
  - `engagement_style` - Engagement style (0.0 to 1.0)
  - `focus_drift` - Focus drift (0.0 to 1.0)
  - `task_completion_rate` - Task completion rate (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_span: float(),
          multitasking_ability: float(),
          engagement_style: float(),
          focus_drift: float(),
          task_completion_rate: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions help to momentarily anchor attention, offering a slight improvement in focus.
      positive: 1.2,
      # Baseline interaction, no significant effect on focus.
      neutral: 1.0,
      # Negative interactions exacerbate distraction, causing a decline in focus.
      negative: 0.8,
      # During conflict, focus is significantly reduced as attention is diverted to emotional responses.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks can lead to increased distraction due to lack of stimulation.
      routine: 0.9,
      # Engaging tasks capture attention better, slightly improving focus.
      engaging: 1.3,
      # Stressful tasks can lead to fragmentation of attention, reducing focus.
      stressful: 0.75,
      # Creative tasks stimulate the mind, enhancing focus momentarily.
      creative: 1.4
    },
    environment: %{
      # Noisy environments significantly reduce focus due to constant distractions.
      noisy: 0.6,
      # Quiet environments help in maintaining a better focus.
      quiet: 1.2,
      # Dynamic environments can be both engaging and distracting, slightly reducing focus.
      dynamic: 0.8,
      # Stable environments provide a consistent backdrop, aiding better focus.
      stable: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :distracted_focus,
    base_strength: 60,
    description: """
    The distracted_focus trait indicates a cognitive style characterized by a propensity for frequent shifts in attention.

    Individuals with this trait often engage in multitasking, have difficulty maintaining prolonged focus on singular tasks, and may exhibit sporadic engagement styles in conversations and collaborative settings.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Curiosity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.SustainedFocus,
      PrismaticTraits.Cognitive.MethodicalApproach
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_span,
      :multitasking_ability,
      :engagement_style,
      :focus_drift,
      :task_completion_rate
    ],
    prompt_instructions: """
    Express the distracted_focus trait by emphasizing a fluid and adaptable cognitive style.

    Specifically:
    - Use a conversational and exploratory tone
    - Employ language that reflects curiosity and openness
    - Frame thoughts from multiple angles and perspectives
    - Express emotions with variability, reflecting shifts in focus
    - Approach interactions with a dynamic and responsive attitude
    """,
    state: [
      attention_span: 0.55,
      multitasking_ability: 0.7,
      engagement_style: 0.6,
      focus_drift: 0.65,
      task_completion_rate: 0.5
    ]

  @impl true
@doc """
Handles the start_new_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DistractedFocus{}
    iex> event = %{type: :start_new_task}
    iex> updated_state = PrismaticTraits.Cognitive.DistractedFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DistractedFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :start_new_task}) do

    # Starting a new task can temporarily heighten focus due to novelty, increasing multitasking ability and attention span.
    %__MODULE__{
      state
      | attention_span: min(1.0, state.attention_span + 0.1),
        multitasking_ability: min(1.0, state.multitasking_ability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_stress}) do
    # Stressful situations can fragment focus, reducing both attention span and task completion rate.
    %__MODULE__{
      state
      | attention_span: max(0.3, state.attention_span - 0.2),
        task_completion_rate: max(0.3, state.task_completion_rate - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_feedback}) do
    # Receiving feedback, especially positive, can stabilize engagement and slightly improve focus drift.
    %__MODULE__{
      state
      | engagement_style: min(1.0, state.engagement_style + 0.1),
        focus_drift: max(0.5, state.focus_drift - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :change_environment}) do
    # Changing environments, especially to a quiet or stable one, can improve attention span and engagement style.
    %__MODULE__{
      state
      | attention_span: min(1.0, state.attention_span + 0.1),
        engagement_style: min(1.0, state.engagement_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DistractedFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DistractedFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_span = Map.get(state, :attention_span, 0.55)
    _multitasking_ability = Map.get(state, :multitasking_ability, 0.7)
    _engagement_style = Map.get(state, :engagement_style, 0.6)
    _focus_drift = Map.get(state, :focus_drift, 0.65)
    _task_completion_rate = Map.get(state, :task_completion_rate, 0.5)

    """
    Express distracted_focus by highlighting a preference for varied cognitive input and dynamic engagement.

    Specifically:
    - Emphasize a conversational tone that reflects curiosity and spontaneity
    - Opt for flexible and exploratory language, showcasing an openness to new ideas
    - Consider multiple perspectives and frame ideas with a sense of variability
    - Express emotions dynamically, mirroring shifts in attention and focus
    - Approach interactions with an adaptable and responsive mindset
    """
  end
end
