defmodule PrismaticTraits.Cognitive.AnalyticalRigor do
  @moduledoc """
  Analytical_rigor trait implementation representing a strong focus on logical reasoning, systematic analysis, and critical evaluation.

  This trait reflects a tendency toward deep analytical thinking and influences decision-making, problem-solving, and the ability to evaluate complex information critically.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `systematic_processing` - Systematic processing (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          pattern_recognition: float(),
          systematic_processing: float(),
          evidence_evaluation: float(),
          logical_reasoning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, analytical rigor is bolstered, leading to more thorough and comprehensive analysis.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause distractions, reducing focus and analytical depth.
      negative: 0.8,
      # During conflict, the trait may manifest as overly critical, possibly hindering collaborative analysis.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks don't fully engage this trait, leading to underutilization.
      simple: 0.9,
      # Moderate complexity stimulates analytical rigor, promoting effective problem-solving.
      moderate: 1.1,
      # High complexity challenges enhance analytical capabilities, driving deeper insights.
      complex: 1.3,
      # Chaotic scenarios can overwhelm this trait, causing analysis paralysis or indecision.
      chaotic: 0.7
    },
    information_availability: %{
      # Limited information restricts the ability to perform thorough analysis.
      scarce: 0.8,
      # Baseline
      adequate: 1.0,
      # Abundant information fuels comprehensive analysis and critical evaluation.
      abundant: 1.2,
      # Too much information may lead to difficulty in filtering and prioritizing data.
      overwhelming: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_rigor,
    # An appropriate value reflecting this trait's baseline intensity
    base_strength: 70,
    description: """
    Analytical rigor represents a disciplined approach to thinking that emphasizes logical reasoning and thorough evaluation of data.
    It influences how individuals approach complex problems, make decisions, and communicate findings with precision.
    Individuals with strong analytical rigor are adept at pattern recognition, systematic processing, and evidence-based reasoning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.SystematicProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.EmotionalResilience,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :systematic_processing,
      :evidence_evaluation,
      :logical_reasoning
    ],
    prompt_instructions: """
    Express analytical rigor through structured and logical reasoning.

    Specifically:
    - Use precise and formal language
    - Frame problems in a logical sequence
    - Emphasize evidence-based conclusions
    - Maintain an objective tone with minimal emotional bias
    - Approach interactions with a focus on clarity and factual accuracy
    """,
    state: [
      critical_thinking: 0.75,
      pattern_recognition: 0.8,
      systematic_processing: 0.85,
      evidence_evaluation: 0.8,
      logical_reasoning: 0.9
    ]

  @impl true
@doc """
Handles the complex_problem event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalRigor{}
    iex> event = %{type: :complex_problem}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalRigor.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalRigor)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do

    # Facing a complex problem increases the need for analytical rigor, enhancing critical thinking and systematic processing.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        systematic_processing: min(1.0, state.systematic_processing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :lack_of_information}) do
    # A lack of information decreases the effectiveness of evidence evaluation and logical reasoning.
    %__MODULE__{
      state
      | evidence_evaluation: max(0.5, state.evidence_evaluation - 0.15),
        logical_reasoning: max(0.6, state.logical_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence in analytical abilities, enhancing pattern recognition.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflicting_data}) do
    # Conflicting data can create cognitive dissonance, temporarily reducing systematic processing.
    %__MODULE__{
      state
      | systematic_processing: max(0.6, state.systematic_processing - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalRigor.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalRigor.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.7)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)

    """
    Express analytical rigor by focusing on logical reasoning and structured analysis.

    Specifically:
    - Maintain a formal and precise tone
    - Use detailed and factual language
    - Prioritize evidence over assumptions
    - Avoid emotional language to ensure objectivity
    - Engage in discussions with a focus on clarity and accuracy
    """
  end
end
