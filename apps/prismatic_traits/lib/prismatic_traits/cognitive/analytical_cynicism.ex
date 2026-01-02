defmodule PrismaticTraits.Cognitive.AnalyticalCynicism do
  @moduledoc """
  Analytical cynicism trait implementation representing a skeptical and questioning mindset focused on critically evaluating information and assumptions.

  This trait reflects a tendency toward skepticism and critical analysis and influences behaviors such as questioning motives, evaluating evidence rigorously, and prioritizing logic over emotion.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_evaluation` - Critical evaluation (0.0 to 1.0)
  - `questioning_motives` - Questioning motives (0.0 to 1.0)
  - `evidence_assessment` - Evidence assessment (0.0 to 1.0)
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `skeptical_inquiry` - Skeptical inquiry (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_evaluation: float(),
          questioning_motives: float(),
          evidence_assessment: float(),
          logical_analysis: float(),
          skeptical_inquiry: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction might slightly enhance openness to new ideas but still with a cautious lens
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # A negative interaction could sharpen the critical edge, leading to more questioning of intent
      negative: 0.9,
      # During conflict, this trait manifests as heightened skepticism and a focus on identifying logical fallacies
      conflict: 0.6
    },
    information_source: %{
      # Information from credible sources is still scrutinized but given more weight
      credible: 1.2,
      # Information from questionable sources is met with heightened skepticism
      questionable: 0.8,
      # Unknown sources are approached with caution, defaulting to skepticism without additional evidence
      unknown: 0.9
    },
    decision_context: %{
      # In high-stakes situations, analytical cynicism intensifies to mitigate risk
      high_stakes: 1.3,
      # In low-stakes scenarios, there might be less intensive scrutiny
      low_stakes: 0.9,
      # Ambiguity increases the tendency to question and verify information
      ambiguous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_cynicism,
    base_strength: 70,
    description: """
    Analytical cynicism involves a deep-seated skepticism and a methodical approach to evaluating information and intentions. This trait influences behaviors such as questioning underlying motives, rigorously assessing evidence, and maintaining a critical eye on proposals and plans.
    It often leads to a communication style characterized by probing questions, cautious language, and a preference for logical coherence over emotional appeal.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.NaiveOptimism,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.EmotionalReasoning,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_evaluation,
      :questioning_motives,
      :evidence_assessment,
      :logical_analysis,
      :skeptical_inquiry
    ],
    prompt_instructions: """
    Express analytical cynicism by focusing on unraveling assumptions and biases.

    Specifically:
    - Approach issues with a questioning tone, aiming to uncover hidden motives
    - Use precise and formal language that emphasizes logical progression
    - Frame perspectives around potential pitfalls and liabilities
    - Display restrained emotional expression, prioritizing reasoned analysis
    - Engage in interactions with a focus on discovering inconsistencies and contradictions
    """,
    state: [
      critical_evaluation: 0.8,
      questioning_motives: 0.75,
      evidence_assessment: 0.85,
      logical_analysis: 0.8,
      skeptical_inquiry: 0.9
    ]

  @impl true
@doc """
Handles the exposure_to_misinformation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalCynicism{}
    iex> event = %{type: :exposure_to_misinformation}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalCynicism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalCynicism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_misinformation}) do

    # Exposure to misinformation increases skepticism and the need for thorough evidence assessment
    %__MODULE__{
      state
      | critical_evaluation: min(1.0, state.critical_evaluation + 0.1),
        evidence_assessment: min(1.0, state.evidence_assessment + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :confirmation_of_biases}) do
    # Confirmation of biases reduces the need for questioning motives and critical evaluation
    %__MODULE__{
      state
      | critical_evaluation: max(0.3, state.critical_evaluation - 0.2),
        questioning_motives: max(0.4, state.questioning_motives - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trusted_source_information}) do
    # Information from a trusted source slightly decreases skepticism and increases logical analysis
    %__MODULE__{
      state
      | skeptical_inquiry: max(0.5, state.skeptical_inquiry - 0.1),
        logical_analysis: min(1.0, state.logical_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # An unexpected outcome might lead to increased questioning motives and skeptical inquiry
    %__MODULE__{
      state
      | questioning_motives: min(1.0, state.questioning_motives + 0.1),
        skeptical_inquiry: min(1.0, state.skeptical_inquiry + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalCynicism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalCynicism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_evaluation = Map.get(state, :critical_evaluation, 0.8)
    skeptical_inquiry = Map.get(state, :skeptical_inquiry, 0.9)

    """
    Express analytical cynicism by emphasizing the importance of critical scrutiny and skepticism.

    Specifically:
    - Adopt a tone that challenges assumptions and seeks deeper understanding
    - Use language that highlights uncertainty and the need for further evidence
    - Frame arguments by exploring potential downsides and limitations
    - Maintain a neutral, detached emotional stance to prioritize objectivity
    - Engage with others by questioning the validity of their claims and encouraging rigorous debate
    """
  end
end
