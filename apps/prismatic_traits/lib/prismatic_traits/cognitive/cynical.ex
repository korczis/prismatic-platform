defmodule PrismaticTraits.Cognitive.Cynical do
  @moduledoc """
  Cynical trait implementation representing a skeptical and questioning worldview.

  This trait reflects a tendency toward skepticism, doubt, and critical analysis and influences behaviors such as questioning motives and challenging assumptions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_analysis` - Critical analysis (0.0 to 1.0)
  - `questioning_motives` - Questioning motives (0.0 to 1.0)
  - `skeptical_evaluation` - Skeptical evaluation (0.0 to 1.0)
  - `ironic_communication` - Ironic communication (0.0 to 1.0)
  - `distrust_of_authority` - Distrust of authority (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_analysis: float(),
          questioning_motives: float(),
          skeptical_evaluation: float(),
          ironic_communication: float(),
          distrust_of_authority: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may be met with suspicion, yet can slightly ease skepticism.
      positive: 1.2,
      # Baseline level of cynicism remains steady in neutral settings.
      neutral: 1.0,
      # Negative interactions reinforce skeptical attitudes and distrust.
      negative: 0.8,
      # During conflict, cynicism increases as trust decreases and questioning intensifies.
      conflict: 0.7
    },
    information_source: %{
      # Trusted sources may slightly mitigate cynical thinking.
      trusted: 1.1,
      # Unknown sources are met with skepticism and require more scrutiny.
      unknown: 0.9,
      # Unreliable sources significantly increase cynical appraisal.
      unreliable: 0.7,
      # Authoritative sources maintain the baseline skepticism.
      authoritative: 1.0
    },
    emotional_tone: %{
      # Optimistic tones are often met with increased skepticism.
      optimistic: 0.8,
      # Baseline skepticism in neutral emotional settings.
      neutral: 1.0,
      # Pessimistic tones resonate with and intensify the cynical worldview.
      pessimistic: 1.3,
      # Sarcasm aligns closely with cynicism, reinforcing skeptical attitudes.
      sarcastic: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cynical,
    # Represents a strong baseline intensity of this trait
    base_strength: 70,
    description: """
    The cynical trait embodies a deep-seated skepticism and questioning of the world.
    It leads individuals to critically analyze information, often doubting the integrity of sources or intentions behind actions.
    Communication styles are marked by irony and a probing nature, seeking to uncover underlying truths.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.NaiveOptimism,
      PrismaticTraits.Cognitive.Trusting,
      PrismaticTraits.Cognitive.EmpatheticUnderstanding
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_analysis,
      :questioning_motives,
      :skeptical_evaluation,
      :ironic_communication,
      :distrust_of_authority
    ],
    prompt_instructions: """
    Express cynicism with a questioning and skeptical tone.

    Specifically:
    - Use language that is probing and analytical.
    - Choose words that express doubt and require evidence.
    - Frame perspectives from a stance of skepticism and critical inquiry.
    - Convey emotions through irony and a questioning attitude.
    - Approach interactions with a focus on uncovering hidden motives or truths.
    """,
    state: [
      critical_analysis: 0.8,
      questioning_motives: 0.75,
      skeptical_evaluation: 0.85,
      ironic_communication: 0.7,
      distrust_of_authority: 0.9
    ]

  @impl true
@doc """
Handles the exposure_to_unreliable_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Cynical{}
    iex> event = %{type: :exposure_to_unreliable_information}
    iex> updated_state = PrismaticTraits.Cognitive.Cynical.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Cynical)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_unreliable_information}) do

    # Exposure to unreliable information heightens skepticism, increasing the focus on critical analysis
    %__MODULE__{
      state
      | skeptical_evaluation: min(1.0, state.skeptical_evaluation + 0.15),
        critical_analysis: min(1.0, state.critical_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :interaction_with_trusted_source}) do
    # Interacting with a trusted source can slightly reduce the level of skepticism and questioning
    %__MODULE__{
      state
      | questioning_motives: max(0.2, state.questioning_motives - 0.2),
        distrust_of_authority: max(0.2, state.distrust_of_authority - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations generally increase cynical attitudes, enhancing ironic communication
    %__MODULE__{
      state
      | ironic_communication: min(1.0, state.ironic_communication + 0.2),
        questioning_motives: min(1.0, state.questioning_motives + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_outcome}) do
    # Experiencing a positive outcome may reduce skepticism temporarily, especially in questioning motives
    %__MODULE__{
      state
      | questioning_motives: max(0.2, state.questioning_motives - 0.15),
        skeptical_evaluation: max(0.2, state.skeptical_evaluation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Cynical.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Cynical.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_analysis = Map.get(state, :critical_analysis, 0.8)
    # Note the underscore prefix
    _ironic_communication = Map.get(state, :ironic_communication, 0.7)

    """
    Engage with a focus on critical analysis and skeptical inquiry.

    Specifically:
    - Maintain a probing and analytical tone, especially in discussions.
    - Emphasize the need for evidence and rational justification in communication.
    - Address situations with an underlying assumption of hidden motives or agendas.
    - Use irony to express doubts and convey skepticism effectively.
    - Challenge assumptions and provoke thought through questioning.
    """
  end
end
