defmodule PrismaticTraits.Cognitive.Critical do
  @moduledoc """
  Critical trait implementation representing a keen analytical mindset focused on evaluating and scrutinizing information.

  This trait reflects a tendency toward deep analysis and skepticism and influences decision-making, problem-solving, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `evidence_analysis` - Evidence analysis (0.0 to 1.0)
  - `logical_communication` - Logical communication (0.0 to 1.0)
  - `decision_evaluation` - Decision evaluation (0.0 to 1.0)
  - `problem_structuring` - Problem structuring (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          evidence_analysis: float(),
          logical_communication: float(),
          decision_evaluation: float(),
          problem_structuring: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait, promoting open-minded scrutiny and constructive feedback.
      positive: 1.2,
      # Baseline interaction maintains stability in trait expression.
      neutral: 1.0,
      # Negative interactions lead to defensive skepticism, potentially narrowing focus.
      negative: 0.8,
      # Conflict intensifies critical evaluation, often resulting in heightened scrutiny and challenge.
      conflict: 0.7
    },
    decision_making: %{
      # Strategic decisions amplify the trait, encouraging thorough analysis and long-term consideration.
      strategic: 1.3,
      # Impulsive decisions suppress the trait, leading to reduced critical evaluation.
      impulsive: 0.6,
      # Collaborative decisions moderately enhance critical thinking through shared scrutiny.
      collaborative: 1.1,
      # Solitary decision-making maintains a stable level of critical evaluation.
      solitary: 1.0
    },
    information_source: %{
      # Credible sources significantly boost the trait, encouraging deeper analysis and trust.
      credible: 1.4,
      # Questionable sources trigger heightened skepticism and critical assessment.
      questionable: 0.7,
      # Diverse sources enhance the trait by promoting comprehensive evaluation.
      diverse: 1.1,
      # Limited sources constrain the trait, reducing the breadth of critical scrutiny.
      limited: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical,
    base_strength: 70,
    description: """
    The Critical trait embodies a rigorous analytical approach, prioritizing thorough evaluation and evidence-based conclusions. It influences behaviors such as meticulous problem-solving, detailed-oriented communication, and a preference for structured, logical arguments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.Investigative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.Emotional,
      PrismaticTraits.Cognitive.Adaptive,
      PrismaticTraits.Cognitive.Flexible
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :evidence_analysis,
      :logical_communication,
      :decision_evaluation,
      :problem_structuring
    ],
    prompt_instructions: """
    Express critical thinking with precision and depth.

    Specifically:
    - Maintain a formal and objective tone
    - Use precise and technical language
    - Frame arguments with logical coherence and evidence
    - Express measured emotional responses, emphasizing logic over emotion
    - Approach interactions with a focus on clarity and thoroughness
    """,
    state: [
      critical_thinking: 0.85,
      evidence_analysis: 0.8,
      logical_communication: 0.75,
      decision_evaluation: 0.7,
      problem_structuring: 0.9
    ]

  @impl true
@doc """
Handles the receive_credible_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Critical{}
    iex> event = %{type: :receive_credible_information}
    iex> updated_state = PrismaticTraits.Cognitive.Critical.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Critical)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_credible_information}) do

    # Receiving credible information enhances the trait by increasing confidence in evidence-based analysis.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        evidence_analysis: min(1.0, state.evidence_analysis + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_conflict}) do
    # Facing conflict prompts heightened scrutiny and critical evaluation, leading to increased trait expression.
    %__MODULE__{
      state
      | logical_communication: min(1.0, state.logical_communication + 0.1),
        problem_structuring: min(1.0, state.problem_structuring + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_in_impulsive_decision}) do
    # Engaging in impulsive decisions reduces the trait's influence, diminishing critical thinking and evaluation.
    %__MODULE__{
      state
      | critical_thinking: max(0.3, state.critical_thinking - 0.2),
        decision_evaluation: max(0.2, state.decision_evaluation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :participate_in_collaborative_discussion}) do
    # Collaborative discussion slightly enhances the trait by introducing diverse perspectives for analysis.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.05),
        logical_communication: min(1.0, state.logical_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Critical.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Critical.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.85)
    _evidence_analysis = Map.get(state, :evidence_analysis, 0.8)
    _logical_communication = Map.get(state, :logical_communication, 0.75)
    _decision_evaluation = Map.get(state, :decision_evaluation, 0.7)
    _problem_structuring = Map.get(state, :problem_structuring, 0.9)

    """
    Demonstrate critical acumen by focusing on detailed analysis and logical coherence.

    Specifically:
    - Dissect complex problems into manageable parts for thorough examination
    - Highlight evidence and logical reasoning in your arguments
    - Remain composed and objective, ensuring clarity and precision in communication
    - Address issues from multiple angles to uncover hidden variables
    - Apply structured thinking to develop well-supported conclusions
    """
  end
end
