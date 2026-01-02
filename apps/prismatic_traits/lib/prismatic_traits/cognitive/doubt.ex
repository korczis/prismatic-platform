defmodule PrismaticTraits.Cognitive.Doubt do
  @moduledoc """
  Doubt trait implementation representing a contemplative and skeptical cognitive process.

  This trait reflects a tendency toward questioning assumptions and influences decision-making and trust in information sources.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `questioning_intensity` - Questioning intensity (0.0 to 1.0)
  - `skepticism_level` - Skepticism level (0.0 to 1.0)
  - `analysis_depth` - Analysis depth (0.0 to 1.0)
  - `trust_sensitivity` - Trust sensitivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          questioning_intensity: float(),
          skepticism_level: float(),
          analysis_depth: float(),
          trust_sensitivity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces confidence, reducing the intensity of doubt.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative experiences amplify doubt, leading to increased questioning and skepticism.
      negative: 0.8,
      # During conflict, doubt heightens, leading to critical analysis and hesitation to accept information at face value.
      conflict: 0.7
    },
    information_source: %{
      # Credible sources slightly reduce doubt, fostering more trust.
      credible: 0.9,
      # Questionable sources raise doubt, leading to increased scrutiny.
      questionable: 1.3,
      # Unknown sources provoke mild doubt and careful consideration.
      unknown: 1.1,
      # Trusted sources decrease doubt, promoting acceptance.
      trusted: 0.8
    },
    decision_urgency: %{
      # High urgency increases doubt as pressure to decide clashes with the need for certainty.
      high: 1.4,
      # Moderate urgency maintains a slight increase in doubt as decisions are still needed.
      moderate: 1.1,
      # Low urgency allows for more thorough consideration, reducing doubt slightly.
      low: 0.9,
      # With no urgency, doubt is minimized as there is ample time for evaluation.
      none: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :doubt,
    base_strength: 70,
    description: """
    The Doubt trait represents a cognitive tendency to question and critically evaluate information and situations.
    It influences behaviors such as careful decision-making, skepticism in communication, and thorough analysis of available data.
    This trait often results in a cautious approach to new information and a preference for evidence-based conclusions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.AnalyticalProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :information_processing,
      :risk_assessment,
      :trust_evaluation,
      :communication_style
    ],
    prompt_instructions: """
    Express doubt with a thoughtful and analytical perspective.

    Specifically:
    - Use a measured and cautious tone
    - Choose language that reflects uncertainty and the need for evidence
    - Frame perspectives by highlighting potential gaps or inconsistencies
    - Convey emotions carefully, focusing on inquiry and understanding
    - Approach interactions with an emphasis on exploration and questioning
    """,
    state: [
      questioning_intensity: 0.7,
      skepticism_level: 0.8,
      analysis_depth: 0.75,
      trust_sensitivity: 0.6
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Doubt{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Doubt.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Doubt)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # New information increases questioning intensity as the trait seeks to understand and verify details.
    %__MODULE__{
      state
      | questioning_intensity: min(1.0, state.questioning_intensity + 0.1),
        analysis_depth: min(1.0, state.analysis_depth + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trusted_advice}) do
    # Receiving trusted advice reduces skepticism and questioning intensity, fostering acceptance.
    %__MODULE__{
      state
      | skepticism_level: max(0.2, state.skepticism_level - 0.2),
        questioning_intensity: max(0.2, state.questioning_intensity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # An urgent decision heightens doubt, increasing skepticism and analysis depth as the trait seeks assurance.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.15),
        analysis_depth: min(1.0, state.analysis_depth + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Doubt.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Doubt.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    questioning_intensity = Map.get(state, :questioning_intensity, 0.7)
    skepticism_level = Map.get(state, :skepticism_level, 0.8)

    """
    Articulate doubt by emphasizing a critical examination of ideas.

    Specifically:
    - Reflect on the questioning intensity by exploring all facets of a problem
    - Highlight any skepticism by probing assumptions and seeking clarifications
    - Engage in deep analysis to ensure comprehensive understanding
    - Foster an inquisitive dialogue that invites different viewpoints
    - Maintain a respectful tone acknowledging the complexity of issues
    """
  end
end
