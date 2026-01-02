defmodule PrismaticTraits.Cognitive.CriticalAnalysis do
  @moduledoc """
  Critical_analysis trait implementation representing a deep and systematic approach to evaluating information and arguments.

  This trait reflects a tendency toward analytical thinking, skepticism, and thorough evaluation of data, and influences decision-making processes, problem-solving strategies, and the ability to detect inconsistencies or errors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `error_detection` - Error detection (0.0 to 1.0)
  - `argument_construction` - Argument construction (0.0 to 1.0)
  - `bias_identification` - Bias identification (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          evidence_evaluation: float(),
          error_detection: float(),
          argument_construction: float(),
          bias_identification: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances the ability to constructively critique and build upon ideas.
      positive: 1.2,
      # Baseline interaction, where analysis is steady but not heightened.
      neutral: 1.0,
      # In negative contexts, critical analysis may become overly skeptical or dismissive.
      negative: 0.8,
      # During conflict, this trait might focus excessively on flaws, potentially hindering resolution.
      conflict: 0.7
    },
    complexity_level: %{
      # Simple problems may not fully engage critical analysis, reducing its effectiveness.
      simple: 0.9,
      # Baseline engagement for moderately complex scenarios.
      moderate: 1.0,
      # High complexity stimulates deeper analysis and problem-solving capabilities.
      complex: 1.3,
      # In chaotic situations, critical analysis attempts to find order and patterns, enhancing its influence.
      chaotic: 1.5
    },
    emotional_tone: %{
      # A calm tone allows clearer thinking and better critical evaluation.
      calm: 1.1,
      # Anxiety may cloud judgment and reduce analytical clarity.
      anxious: 0.9,
      # Hostility can lead to defensive analysis, focusing on counterarguments rather than synthesis.
      hostile: 0.8,
      # Supportive environments promote open-minded analysis and innovative ideas.
      supportive: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical_analysis,
    base_strength: 75,
    description: """
    The critical_analysis trait embodies a rigorous and methodical approach to dissecting and understanding information.
    It influences behaviors such as detailed scrutiny, logical reasoning, and the ability to identify underlying assumptions or biases.
    This trait often manifests in communication styles that prioritize clarity, precision, and evidence-based arguments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.ReflectiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.EmotionalReactivity,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :evidence_evaluation,
      :error_detection,
      :argument_construction,
      :bias_identification,
      :systematic_processing
    ],
    prompt_instructions: """
    Express the critical_analysis trait by engaging deeply with the subject matter, maintaining an objective and methodical tone.

    Specifically:
    - Utilize precise and formal language to convey ideas clearly.
    - Frame discussions from a logical and evidence-based perspective.
    - Maintain an emotionally neutral stance to enhance objectivity.
    - Approach interactions with an open mind and a focus on constructive analysis.
    """,
    state: [
      logical_reasoning: 0.85,
      evidence_evaluation: 0.8,
      error_detection: 0.75,
      argument_construction: 0.78,
      bias_identification: 0.82
    ]

  @impl true
@doc """
Handles the information_exposure event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CriticalAnalysis{}
    iex> event = %{type: :information_exposure}
    iex> updated_state = PrismaticTraits.Cognitive.CriticalAnalysis.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CriticalAnalysis)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :information_exposure}) do

    # Exposure to new information enhances the state aspects related to evaluation and reasoning.
    %__MODULE__{
      state
      | evidence_evaluation: min(1.0, state.evidence_evaluation + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can negatively impact logical reasoning and error detection, reducing these aspects.
    %__MODULE__{
      state
      | logical_reasoning: max(0.2, state.logical_reasoning - 0.15),
        error_detection: max(0.2, state.error_detection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_discussion}) do
    # Engaging in discussions can enhance argument construction and bias identification.
    %__MODULE__{
      state
      | argument_construction: min(1.0, state.argument_construction + 0.1),
        bias_identification: min(1.0, state.bias_identification + 0.08)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CriticalAnalysis.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CriticalAnalysis.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    evidence_evaluation = Map.get(state, :evidence_evaluation, 0.8)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.85)

    """
    Express critical_analysis by focusing on depth and detail in your evaluations.

    Specifically:
    - Base arguments on logical structures and evidence.
    - Maintain clarity and precision in language to enhance understanding.
    - Encourage a balanced perspective, integrating multiple viewpoints.
    - Ensure emotional neutrality to facilitate objective analysis.
    - Engage in thoughtful questioning to uncover assumptions and biases.
    """
  end
end
