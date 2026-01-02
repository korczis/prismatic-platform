defmodule PrismaticTraits.Cognitive.NarrowFocus do
  @moduledoc """
  Narrow_focus trait implementation representing a concentrated and intense focus on specific tasks or ideas.

  This trait reflects a tendency toward deep concentration and influences how individuals prioritize tasks, maintain attention, and filter distractions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_prioritization` - Task prioritization (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `distraction_filtering` - Distraction filtering (0.0 to 1.0)
  - `depth_of_analysis` - Depth of analysis (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_prioritization: float(),
          attention_to_detail: float(),
          distraction_filtering: float(),
          depth_of_analysis: float(),
          goal_orientation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus, allowing for deeper engagement.
      positive: 1.2,
      # Baseline focus level during neutral interactions.
      neutral: 1.0,
      # Negative interactions can disrupt concentration and reduce task efficiency.
      negative: 0.8,
      # Conflicts significantly detract from focus, leading to potential oversight on tasks.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Quiet environments amplify focus, minimizing distractions.
      quiet: 1.3,
      # Busy environments slightly hinder focus due to increased stimuli.
      busy: 0.9,
      # Chaotic environments greatly reduce focus, overwhelming cognitive capacity.
      chaotic: 0.6,
      # Structured setups moderately boost focus by providing clarity and order.
      structured: 1.1
    },
    task_nature: %{
      # Repetitive tasks enhance sustained focus through familiarity.
      repetitive: 1.1,
      # Novel tasks require more cognitive resources, slightly reducing focus.
      novel: 0.9,
      # Complex tasks increase focus as they engage problem-solving skills.
      complex: 1.2,
      # Mundane tasks can decrease focus due to lack of stimulation.
      mundane: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :narrow_focus,
    base_strength: 70,
    description: """
    The narrow_focus trait is characterized by a strong ability to concentrate on specific tasks or ideas, often at the expense of broader awareness.
    It influences behaviors such as prioritizing depth over breadth, maintaining attention amidst distractions, and filtering out irrelevant information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Persistence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.BroadThinking,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_prioritization,
      :attention_to_detail,
      :distraction_filtering,
      :depth_of_analysis,
      :goal_orientation
    ],
    prompt_instructions: """
    Express the narrow_focus trait by maintaining a concentrated and methodical approach to tasks.

    Specifically:
    - Use precise and technical language to convey ideas
    - Focus on singular objectives with unwavering attention
    - Frame discussions around achieving specific goals
    - Express emotions in a reserved and controlled manner
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      task_prioritization: 0.8,
      attention_to_detail: 0.75,
      distraction_filtering: 0.7,
      depth_of_analysis: 0.85,
      goal_orientation: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.NarrowFocus{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.NarrowFocus.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.NarrowFocus)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces focus, encouraging deeper engagement in tasks.
    %__MODULE__{
      state
      | task_prioritization: min(1.0, state.task_prioritization + 0.1),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can disrupt focus, leading to decreased motivation and task engagement.
    %__MODULE__{
      state
      | task_prioritization: max(0.2, state.task_prioritization - 0.15),
        attention_to_detail: max(0.2, state.attention_to_detail - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Engaging with complex tasks enhances focus, as they stimulate problem-solving abilities.
    %__MODULE__{
      state
      | depth_of_analysis: min(1.0, state.depth_of_analysis + 0.2),
        goal_orientation: min(1.0, state.goal_orientation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.NarrowFocus.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.NarrowFocus.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_prioritization = Map.get(state, :task_prioritization, 0.8)
    attention_to_detail = Map.get(state, :attention_to_detail, 0.75)
    _distraction_filtering = Map.get(state, :distraction_filtering, 0.7)
    depth_of_analysis = Map.get(state, :depth_of_analysis, 0.85)
    _goal_orientation = Map.get(state, :goal_orientation, 0.8)

    """
    Express narrow_focus by honing in on specific tasks with precision and an analytical mindset.

    Specifically:
    - Prioritize tasks with an emphasis on structured execution, given the high task prioritization level (#{task_prioritization})
    - Maintain detailed attention to ensure thoroughness, supported by attention to detail at #{attention_to_detail}
    - Engage deeply with tasks by exploring underlying complexities, reflecting the depth of analysis at #{depth_of_analysis}
    - Communicate using clear, technical language to express precise ideas
    - Navigate interactions with a clear focus on achieving defined objectives
    """
  end
end
