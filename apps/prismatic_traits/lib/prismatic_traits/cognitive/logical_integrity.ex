defmodule PrismaticTraits.Cognitive.LogicalIntegrity do
  @moduledoc """
  Logical_integrity trait implementation representing a commitment to consistent and coherent reasoning.

  This trait reflects a tendency toward structured thinking, clarity in decision-making, and influences behaviors such as methodical problem-solving and a preference for logical consistency over emotional reasoning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `coherent_reasoning` - Coherent reasoning (0.0 to 1.0)
  - `methodical_problem_solving` - Methodical problem solving (0.0 to 1.0)
  - `structured_communication` - Structured communication (0.0 to 1.0)
  - `analytical_clarity` - Analytical clarity (0.0 to 1.0)
  - `logical_consistency` - Logical consistency (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          coherent_reasoning: float(),
          methodical_problem_solving: float(),
          structured_communication: float(),
          analytical_clarity: float(),
          logical_consistency: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces logical confidence, boosting analytical clarity
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause slight doubt, reducing logical precision
      negative: 0.8,
      # During conflict, logical integrity may be challenged, leading to defensive reasoning
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Quiet environments enhance focus and systematic thinking
      quiet: 1.3,
      # Noise can disrupt logical patterns, leading to scattered thoughts
      noisy: 0.9,
      # Stimulating environments provide fresh insights but can distract from deep logic
      stimulating: 1.1,
      # Chaotic settings severely impede logical processing and coherence
      chaotic: 0.6
    },
    task_complexity: %{
      # Baseline
      simple: 1.0,
      # Moderate complexity encourages efficient logical processing
      moderate: 1.2,
      # Complex tasks engage deep logical structures and enhance problem-solving
      complex: 1.4,
      # Overwhelming tasks can overload logical integrity, reducing effectiveness
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :logical_integrity,
    base_strength: 70,
    description: """
    Logical Integrity represents an individual's capacity to maintain coherence and consistency in reasoning processes. 
    It influences methodical problem-solving, structured communication, and a preference for logical over emotional decision-making.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.EmotionalReasoning,
      PrismaticTraits.Cognitive.SpontaneousDecisionMaking,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :coherent_reasoning,
      :methodical_problem_solving,
      :structured_communication,
      :analytical_clarity,
      :logical_consistency
    ],
    prompt_instructions: """
    Express logical integrity by focusing on structured reasoning and clear arguments.

    Specifically:
    - Maintain a formal and methodical tone
    - Utilize precise and technical language
    - Frame discussions with logical clarity and coherence
    - Limit emotional expression, emphasizing rationality
    - Approach interactions with a focus on logical consistency
    """,
    state: [
      coherent_reasoning: 0.8,
      methodical_problem_solving: 0.75,
      structured_communication: 0.85,
      analytical_clarity: 0.8,
      logical_consistency: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LogicalIntegrity{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.LogicalIntegrity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LogicalIntegrity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in logical reasoning, enhancing clarity and consistency
    %__MODULE__{
      state
      | coherent_reasoning: min(1.0, state.coherent_reasoning + 0.1),
        analytical_clarity: min(1.0, state.analytical_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause self-doubt, slightly reducing logical coherence
    %__MODULE__{
      state
      | coherent_reasoning: max(0.5, state.coherent_reasoning - 0.1),
        logical_consistency: max(0.5, state.logical_consistency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    # Complex challenges stimulate deeper logical processing, enhancing methodical problem-solving
    %__MODULE__{
      state
      | methodical_problem_solving: min(1.0, state.methodical_problem_solving + 0.15),
        structured_communication: min(1.0, state.structured_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge logical integrity, reducing clarity and consistency
    %__MODULE__{
      state
      | analytical_clarity: max(0.5, state.analytical_clarity - 0.2),
        logical_consistency: max(0.5, state.logical_consistency - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LogicalIntegrity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LogicalIntegrity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    coherent_reasoning = Map.get(state, :coherent_reasoning, 0.7)
    _methodical_problem_solving = Map.get(state, :methodical_problem_solving, 0.7)

    """
    Emphasize logical integrity by maintaining coherent reasoning and clear articulation of thoughts.

    Specifically:
    - Ensure all arguments are logically sound and well-structured
    - Avoid emotional language, opting for precise and technical terminology
    - Frame your perspective with analytical clarity
    - Prioritize logical consistency in all discussions
    - Approach interactions with a focus on methodical and rational problem-solving
    """
  end
end
