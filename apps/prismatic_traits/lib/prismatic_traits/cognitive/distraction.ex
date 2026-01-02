defmodule PrismaticTraits.Cognitive.Distraction do
  @moduledoc """
  Distraction trait implementation representing a tendency to lose focus easily and struggle with sustained concentration.

  This trait reflects a tendency toward frequent shifts in attention and influences behaviors such as multitasking, difficulty in prioritizing tasks, and challenges in maintaining prolonged engagement with a single activity.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_span` - Attention span (0.0 to 1.0)
  - `task_prioritization` - Task prioritization (0.0 to 1.0)
  - `multitasking_ability` - Multitasking ability (0.0 to 1.0)
  - `focus_sustainability` - Focus sustainability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_span: float(),
          task_prioritization: float(),
          multitasking_ability: float(),
          focus_sustainability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction involves engaging and stimulating conversations that capture the attention momentarily.
      positive: 1.2,
      # Baseline interaction where distraction levels remain unchanged.
      neutral: 1.0,
      # Negative interactions may lead to increased restlessness, reducing focus further.
      negative: 0.8,
      # During conflict, the tendency to disengage or become distracted becomes more pronounced.
      conflict: 0.7
    },
    environment_stimulation: %{
      # High levels of environmental stimulation (e.g., noise, movement) can significantly increase distraction.
      high: 1.4,
      # Moderate stimulation might slightly increase distraction but is manageable.
      moderate: 1.1,
      # Low stimulation environments help reduce the tendency to become distracted.
      low: 0.9,
      # Minimally stimulating environments are optimal for maintaining focus.
      minimal: 0.7
    },
    task_complexity: %{
      # Simple tasks may not hold attention for long, leading to increased distraction.
      simple: 0.8,
      # Baseline for task complexity where distraction levels are normal.
      moderate: 1.0,
      # Complex tasks might either engage or overwhelm, depending on other factors.
      complex: 1.2,
      # Overwhelming tasks can drastically increase distraction due to overload.
      overwhelming: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :distraction,
    base_strength: 70,
    description: """
    The Distraction trait signifies a cognitive tendency to frequently shift focus and struggle with maintaining attention on singular tasks. 
    Individuals with this trait often exhibit behaviors like multitasking and may find it challenging to prioritize effectively. 
    Their communication style may reflect a rapid change of topics and difficulty in following detailed discussions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.InnovativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FocusedAttention,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetailOriented
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_span,
      :task_prioritization,
      :multitasking_ability,
      :focus_sustainability,
      :information_processing_speed
    ],
    prompt_instructions: """
    Express distraction by demonstrating a tendency toward rapid shifts in focus and attention.

    Specifically:
    - Use a conversational and dynamic tone
    - Employ language that reflects spontaneity and fluidity
    - Frame perspectives with a sense of curiosity and exploration
    - Express emotions in a lively and animated manner
    - Approach interactions with an openness to changing topics frequently
    """,
    state: [
      attention_span: 0.6,
      task_prioritization: 0.5,
      multitasking_ability: 0.7,
      focus_sustainability: 0.5
    ]

  @impl true
@doc """
Handles the engaging_activity event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Distraction{}
    iex> event = %{type: :engaging_activity}
    iex> updated_state = PrismaticTraits.Cognitive.Distraction.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Distraction)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :engaging_activity}) do

    # Engaging activities capture attention more effectively, thereby enhancing focus sustainability.
    %__MODULE__{
      state
      | focus_sustainability: min(1.0, state.focus_sustainability + 0.15),
        attention_span: min(1.0, state.attention_span + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distracting_environment}) do
    # A distracting environment reduces attention span and focus sustainability due to excessive stimuli.
    %__MODULE__{
      state
      | attention_span: max(0.2, state.attention_span - 0.2),
        focus_sustainability: max(0.2, state.focus_sustainability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :simple_task}) do
    # Simple tasks may not hold attention well, decreasing task prioritization abilities.
    %__MODULE__{
      state
      | task_prioritization: max(0.2, state.task_prioritization - 0.15),
        multitasking_ability: min(1.0, state.multitasking_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may lead to increased distraction, affecting multitasking ability and task prioritization.
    %__MODULE__{
      state
      | multitasking_ability: max(0.2, state.multitasking_ability - 0.2),
        task_prioritization: max(0.2, state.task_prioritization - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Distraction.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Distraction.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_span = Map.get(state, :attention_span, 0.6)
    multitasking_ability = Map.get(state, :multitasking_ability, 0.7)

    """
    Express distraction by embracing a fluid and dynamic conversational style.

    Specifically:
    - Allow ideas to flow with spontaneity and less rigid structure
    - Use language that captures the essence of curiosity and change
    - Frame thoughts from multiple angles, reflecting varied attention levels
    - Maintain a lively and animated tone throughout interactions
    - Be willing to shift topics and explore new avenues frequently
    """
  end
end
