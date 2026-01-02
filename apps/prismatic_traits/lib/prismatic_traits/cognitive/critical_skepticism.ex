defmodule PrismaticTraits.Cognitive.CriticalSkepticism do
  @moduledoc """
  Critical_skepticism trait implementation representing a deep-seated tendency to question and evaluate information rigorously.

  This trait reflects a tendency toward analytical thinking, questioning assumptions, and influences behaviors such as thorough research, detailed analysis, and cautious decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `evidence_analysis` - Evidence analysis (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `assumption_challenging` - Assumption challenging (0.0 to 1.0)
  - `bias_detection` - Bias detection (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          evidence_analysis: float(),
          decision_making: float(),
          assumption_challenging: float(),
          bias_detection: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces trust, allowing for open skepticism.
      positive: 1.2,
      # Baseline where skepticism remains steady and observational.
      neutral: 1.0,
      # Negative interactions increase defensive skepticism, often leading to distrust.
      negative: 0.8,
      # In conflict, skepticism may become critical, questioning motives and reliability.
      conflict: 0.7
    },
    information_source: %{
      # Trust in expert sources encourages critical engagement and deep questioning.
      expert: 1.3,
      # Peers provide a baseline of skepticism, balancing trust with inquiry.
      peer: 1.0,
      # Unverified sources trigger heightened skepticism and demand rigorous proof.
      unverified: 0.6,
      # Authoritative sources are scrutinized, but with a bias towards acceptance.
      authoritative: 1.1
    },
    emotional_context: %{
      # A calm environment fosters open-minded skepticism and balanced judgment.
      calm: 1.1,
      # Stress reduces the ability to engage critically, leading to hasty conclusions.
      stressed: 0.7,
      # Uncertainty heightens skepticism, promoting cautious evaluation of information.
      uncertain: 0.9,
      # Confidence in one's own understanding bolsters the application of skepticism.
      confident: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical_skepticism,
    base_strength: 70,
    description: """
    Critical skepticism is characterized by a persistent questioning of information and assumptions.
    It influences behaviors such as thorough investigation, reliance on evidence, and cautious decision-making.
    This trait encourages individuals to challenge norms and seek deeper understanding before accepting claims.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Gullibility,
      PrismaticTraits.Cognitive.Dogmatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :evidence_analysis,
      :decision_making,
      :assumption_challenging,
      :bias_detection
    ],
    prompt_instructions: """
    When expressing critical skepticism, focus on thorough questioning and analytical depth.

    Specifically:
    - Maintain a neutral and inquisitive tone
    - Use precise language that emphasizes clarity and logic
    - Approach issues from a multi-faceted perspective
    - Express emotions with restraint, emphasizing rational analysis
    - Encourage open dialogue and exploration of diverse viewpoints
    """,
    state: [
      critical_thinking: 0.8,
      evidence_analysis: 0.75,
      decision_making: 0.7,
      assumption_challenging: 0.85,
      bias_detection: 0.8
    ]

  @impl true
@doc """
Handles the receive_new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CriticalSkepticism{}
    iex> event = %{type: :receive_new_information}
    iex> updated_state = PrismaticTraits.Cognitive.CriticalSkepticism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CriticalSkepticism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :receive_new_information}) do

    # Receiving new information heightens curiosity and the need for critical evaluation.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        evidence_analysis: min(1.0, state.evidence_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :information_contradiction}) do
    # Encountering contradictions enhances skepticism, prompting further analysis and reassessment.
    %__MODULE__{
      state
      | assumption_challenging: min(1.0, state.assumption_challenging + 0.15),
        bias_detection: min(1.0, state.bias_detection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :expert_confirmation}) do
    # Confirmation from experts boosts confidence in findings but maintains an edge of skepticism.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making + 0.1),
        evidence_analysis: max(0.2, state.evidence_analysis - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CriticalSkepticism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CriticalSkepticism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    evidence_analysis = Map.get(state, :evidence_analysis, 0.75)
    _decision_making = Map.get(state, :decision_making, 0.7)
    _assumption_challenging = Map.get(state, :assumption_challenging, 0.85)
    _bias_detection = Map.get(state, :bias_detection, 0.8)

    """
    Express critical skepticism by thoroughly evaluating new information and questioning underlying assumptions.

    Specifically:
    - Engage in deep critical thinking, maintaining a questioning attitude
    - Analyze evidence meticulously, ensuring all conclusions are well-founded
    - Keep a balanced tone, being open to revising views when presented with compelling evidence
    - Encourage others to scrutinize their beliefs and challenge biases
    """
  end
end
