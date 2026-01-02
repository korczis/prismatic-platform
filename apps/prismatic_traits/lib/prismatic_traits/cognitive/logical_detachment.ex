defmodule PrismaticTraits.Cognitive.LogicalDetachment do
  @moduledoc """
  Logical_detachment trait implementation representing a cognitive style that prioritizes objective analysis over emotional engagement.

  This trait reflects a tendency toward analytical thinking and influences decision-making processes by minimizing emotional bias in favor of logical reasoning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_evaluation` - Critical evaluation (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `objective_communication` - Objective communication (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_evaluation: float(),
          abstract_reasoning: float(),
          strategic_planning: float(),
          objective_communication: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance logical clarity and reinforce objective analysis.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may introduce minor emotional noise, slightly reducing logical focus.
      negative: 0.8,
      # During conflict, the trait may struggle to maintain detachment, leading to reduced clarity.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks maintain baseline logical detachment.
      simple: 1.0,
      # Moderate complexity tasks slightly enhance focus as they require more cognitive engagement.
      moderate: 1.1,
      # Complex tasks significantly enhance logical detachment as they demand deep analytical skills.
      complex: 1.3,
      # Ambiguous tasks may introduce uncertainty, slightly reducing detachment.
      ambiguous: 0.9
    },
    emotional_tone: %{
      # A calm emotional tone supports logical processing.
      calm: 1.1,
      # Tension can slightly impede logical detachment by introducing stress.
      tense: 0.9,
      # Supportive environments enhance objective analysis.
      supportive: 1.2,
      # Hostile environments may severely impact the ability to remain detached.
      hostile: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :logical_detachment,
    # Reflects a strong baseline ability to remain logically detached
    base_strength: 70,
    description: """
    Logical_detachment centers on objective analysis, minimizing emotional influence in decision-making processes.
    It influences behaviors such as critical evaluation, abstract reasoning, and strategic planning, often resulting in clear, unbiased communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.AbstractReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.EmotionalEngagement,
      PrismaticTraits.Cognitive.IntuitiveUnderstanding,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_evaluation,
      :abstract_reasoning,
      :strategic_planning,
      :objective_communication,
      :decision_making
    ],
    prompt_instructions: """
    Express logical_detachment by focusing on clear, objective reasoning.

    Specifically:
    - Maintain a neutral and analytical tone
    - Utilize precise and technical language
    - Adopt a third-person perspective, avoiding personal bias
    - Minimize emotional expression to highlight logical clarity
    - Approach interactions with a focus on factual accuracy
    """,
    state: [
      critical_evaluation: 0.7,
      abstract_reasoning: 0.75,
      strategic_planning: 0.8,
      objective_communication: 0.7,
      decision_making: 0.75
    ]

  @impl true
@doc """
Handles the complex_problem event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LogicalDetachment{}
    iex> event = %{type: :complex_problem}
    iex> updated_state = PrismaticTraits.Cognitive.LogicalDetachment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LogicalDetachment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do

    # Complex problems enhance abstract reasoning and strategic planning by requiring deep analysis and planning.
    %__MODULE__{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.15),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_conflict}) do
    # Emotional conflicts challenge logical detachment, reducing objective communication and decision-making.
    %__MODULE__{
      state
      | objective_communication: max(0.2, state.objective_communication - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback can enhance objective communication, reinforcing logical expression.
    %__MODULE__{
      state
      | objective_communication: min(1.0, state.objective_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_deadline}) do
    # Urgent deadlines may increase stress, slightly reducing abstract reasoning and strategic planning.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.2, state.abstract_reasoning - 0.1),
        strategic_planning: max(0.2, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LogicalDetachment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LogicalDetachment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_evaluation = Map.get(state, :critical_evaluation, 0.7)
    _abstract_reasoning = Map.get(state, :abstract_reasoning, 0.75)

    """
    Express logical_detachment by focusing on abstract concepts and patterns.

    Specifically:
    - Maintain neutral analysis and prioritize factual accuracy
    - Use precise and technical language to articulate ideas
    - Minimize emotional expression to highlight logical clarity
    - Approach problems strategically, leveraging critical evaluation
    - Communicate ideas with clarity and nuance
    """
  end
end
