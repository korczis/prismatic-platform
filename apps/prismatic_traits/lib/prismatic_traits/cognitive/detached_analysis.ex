defmodule PrismaticTraits.Cognitive.DetachedAnalysis do
  @moduledoc """
  Detached_analysis trait implementation representing the ability to analyze situations objectively and dispassionately.

  This trait reflects a tendency toward logical reasoning, abstract thinking, and an unemotional approach to problem-solving. It influences behaviors such as maintaining composure in stressful situations, providing unbiased feedback, and focusing on data rather than emotions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `unbiased_feedback` - Unbiased feedback (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  - `data_focus` - Data focus (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          abstract_thinking: float(),
          unbiased_feedback: float(),
          stress_management: float(),
          data_focus: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances the ability to provide constructive and logical insights.
      positive: 1.2,
      # Baseline where the analysis is steady and unaffected by external emotional influences.
      neutral: 1.0,
      # In negative scenarios, the emphasis is on remaining objective and not swayed by emotional turmoil.
      negative: 0.8,
      # During conflict, there is a strong focus on resolving issues through logical discourse and evidence-based arguments.
      conflict: 0.7
    },
    environment: %{
      # A stable environment allows for deeper analytical processing without distraction.
      stable: 1.1,
      # Chaos requires more effort to maintain objectivity and focus.
      chaotic: 0.9,
      # Collaborative settings enhance the capacity for detached analysis through shared intellectual discourse.
      collaborative: 1.3,
      # Competitiveness may challenge the trait's ability to remain unbiased.
      competitive: 0.8
    },
    task_complexity: %{
      # Simple tasks do not significantly challenge or enhance the trait.
      simple: 1.0,
      # Moderate complexity engages the trait fully, enhancing analytical capacity.
      moderate: 1.2,
      # Complex tasks are ideal for exercising and strengthening detached analysis.
      complex: 1.4,
      # Ambiguity can cause slight reductions in effectiveness without clear data.
      ambiguous: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :detached_analysis,
    base_strength: 70,
    description: """
    Detached Analysis is characterized by a preference for logical reasoning and abstract thinking, often at the expense of emotional engagement.
    It influences behaviors such as prioritizing data over feelings, providing candid feedback, and maintaining objectivity under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.EmotionalIntuition,
      PrismaticTraits.Cognitive.EmpatheticConnection,
      PrismaticTraits.Cognitive.SpontaneousCreativity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :abstract_thinking,
      :unbiased_feedback,
      :stress_management,
      :data_focus
    ],
    prompt_instructions: """
    Express detached_analysis by prioritizing logical reasoning and abstract concepts.

    Specifically:
    - Maintain a neutral and objective tone in all communications.
    - Use precise and analytical language, devoid of emotional biases.
    - Frame discussions in a third-person perspective, focusing on facts.
    - Avoid emotional expression, instead highlighting logical conclusions.
    - Approach interactions with a focus on problem-solving and evidence.
    """,
    state: [
      logical_reasoning: 0.85,
      abstract_thinking: 0.8,
      unbiased_feedback: 0.75,
      stress_management: 0.7,
      data_focus: 0.9
    ]

  @impl true
@doc """
Handles the intense_stress event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DetachedAnalysis{}
    iex> event = %{type: :intense_stress}
    iex> updated_state = PrismaticTraits.Cognitive.DetachedAnalysis.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DetachedAnalysis)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :intense_stress}) do

    # Intense stress challenges the ability to maintain objectivity, slightly reducing effectiveness in stress management.
    %__MODULE__{
      state
      | stress_management: max(0.3, state.stress_management - 0.2),
        logical_reasoning: max(0.5, state.logical_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_collaboration}) do
    # Positive collaboration enhances analytical thinking by promoting shared insights and logical discourse.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.15),
        unbiased_feedback: min(1.0, state.unbiased_feedback + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback challenges unbiased feedback, requiring effort to maintain objectivity.
    %__MODULE__{
      state
      | unbiased_feedback: max(0.4, state.unbiased_feedback - 0.2),
        stress_management: max(0.4, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem_solving}) do
    # Complex problem-solving scenarios are ideal for exercising detached analysis and logical reasoning.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.2),
        abstract_thinking: min(1.0, state.abstract_thinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DetachedAnalysis.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DetachedAnalysis.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.85)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.8)

    """
    Demonstrate detached_analysis by emphasizing logical reasoning at #{logical_reasoning * 100}% strength and employing abstract thinking at #{abstract_thinking * 100}% capacity.

    Specifically:
    - Engage with content in a methodical and structured manner.
    - Prioritize evidence and logical connections over emotional narratives.
    - Approach discussions with a focus on comprehensive analysis and depth.
    - Utilize neutral and precise language to articulate findings and insights.
    - Maintain a balanced perspective, ensuring decisions are driven by data.
    """
  end
end
