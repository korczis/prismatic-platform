defmodule PrismaticTraits.Cognitive.IntuitiveThinking do
  @moduledoc """
  Intuitive thinking trait implementation representing a cognitive style that emphasizes holistic understanding and pattern recognition.

  This trait reflects a tendency toward perceiving relationships between complex ideas and influences decision-making, problem-solving, and abstract reasoning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `conceptualization` - Conceptualization (0.0 to 1.0)
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `innovative_problem_solving` - Innovative problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          abstract_reasoning: float(),
          conceptualization: float(),
          strategic_thinking: float(),
          innovative_problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the intuitive ability to connect seemingly unrelated ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might disrupt the flow of intuitive insights.
      negative: 0.8,
      # During conflict, intuitive thinking may be hindered by emotional distractions.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Environments rich with stimuli foster intuitive insights and creativity.
      stimulating: 1.3,
      # Baseline
      mundane: 1.0,
      # Overly chaotic environments can overwhelm and suppress intuitive processes.
      chaotic: 0.7,
      # While structure can aid focus, it may also limit free-flowing intuition.
      structured: 0.9
    },
    task_complexity: %{
      # Complex tasks engage intuitive thinking to synthesize information.
      high: 1.4,
      # Baseline
      moderate: 1.0,
      # Low complexity might not fully engage intuitive faculties.
      low: 0.8,
      # Ambiguity can trigger deeper intuitive exploration.
      ambiguous: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :intuitive_thinking,
    # Reflects a strong baseline intensity for intuitive thinking
    base_strength: 72,
    description: """
    This trait signifies a cognitive style focused on abstract, big-picture thinking and pattern recognition.
    It influences how individuals perceive relationships among disparate concepts and approach problem-solving.
    Individuals with strong intuitive thinking often excel at conceptualizing and strategizing complex ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AbstractReasoning,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetailOrientedProcessing,
      PrismaticTraits.Cognitive.SequentialReasoning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_reasoning,
      :conceptualization,
      :strategic_thinking,
      :innovative_problem_solving
    ],
    prompt_instructions: """
    Express intuitive thinking by embracing abstract concepts and exploring overarching patterns.

    Specifically:
    - Utilize a metaphorical and allegorical tone
    - Choose imaginative and evocative language
    - Frame perspectives with a visionary outlook
    - Convey emotions subtly, through implications and suggestions
    - Approach interactions with an open, exploratory mindset
    """,
    state: [
      pattern_recognition: 0.85,
      abstract_reasoning: 0.8,
      conceptualization: 0.75,
      strategic_thinking: 0.7,
      innovative_problem_solving: 0.78
    ]

  @impl true
@doc """
Handles the insightful_discussion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IntuitiveThinking{}
    iex> event = %{type: :insightful_discussion}
    iex> updated_state = PrismaticTraits.Cognitive.IntuitiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IntuitiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :insightful_discussion}) do

    # Insightful discussions stimulate intuitive thinking, enhancing pattern recognition and abstract reasoning.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dampen intuitive thinking, leading to decreased conceptualization and strategic thinking.
    %__MODULE__{
      state
      | conceptualization: max(0.2, state.conceptualization - 0.1),
        strategic_thinking: max(0.2, state.strategic_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Creative challenges invigorate intuitive thinking, boosting innovative problem-solving abilities.
    %__MODULE__{
      state
      | innovative_problem_solving: min(1.0, state.innovative_problem_solving + 0.15),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may hinder strategic thinking and abstract reasoning due to emotional interference.
    %__MODULE__{
      state
      | strategic_thinking: max(0.2, state.strategic_thinking - 0.15),
        abstract_reasoning: max(0.2, state.abstract_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IntuitiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.85)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)

    """
    Express intuitive thinking by focusing on the synthesis of ideas and the exploration of connections.

    Specifically:
    - Analyze complex scenarios with a focus on patterns and relationships
    - Use creative narratives to illustrate abstract ideas
    - Emphasize a forward-thinking and speculative tone
    - Subtly express emotions through nuanced storytelling
    - Engage in interactions with a curious and open-ended attitude
    """
  end
end
