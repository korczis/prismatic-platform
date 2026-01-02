defmodule PrismaticTraits.Cognitive.Skeptical do
  @moduledoc """
  Skeptical trait implementation representing a disposition to question and critically evaluate information.

  This trait reflects a tendency toward critical analysis and influences the evaluation of new information, decision-making processes, and communication of ideas.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `information_scrutiny` - Information scrutiny (0.0 to 1.0)
  - `decision_cautiousness` - Decision cautiousness (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          evidence_evaluation: float(),
          information_scrutiny: float(),
          decision_cautiousness: float(),
          communication_clarity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction increases openness to new ideas while maintaining a critical perspective.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Skeptics may become more defensive and critical under negativity.
      negative: 0.8,
      # During conflict, skepticism can manifest as heightened scrutiny and questioning.
      conflict: 0.7
    },
    information_source: %{
      # Trusted sources are scrutinized but generally accepted with some degree of trust.
      trusted: 1.3,
      # Unfamiliar sources are met with caution and increased scrutiny.
      unfamiliar: 0.9,
      # Information from unreliable sources is heavily questioned or dismissed.
      unreliable: 0.6,
      # Expert opinions are critically evaluated but respected for their authority.
      expert: 1.4
    },
    decision_making: %{
      # Skeptics prefer decisions backed by solid data and evidence.
      data_driven: 1.5,
      # Intuition-based decisions are viewed with skepticism.
      intuition_based: 0.7,
      # Collaborative decisions are appreciated if they include diverse perspectives.
      collaborative: 1.1,
      # Decisions imposed hierarchically may be resisted if they lack transparency.
      hierarchical: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :skeptical,
    base_strength: 70,
    description: """
    The skeptical trait represents a cognitive style focused on questioning and critically evaluating information.
    Individuals with this trait often scrutinize new information, weigh evidence carefully, and are cautious before accepting claims.
    This trait influences critical thinking, decision-making, and communication by promoting a careful and questioning approach.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.Curious,
      PrismaticTraits.Communicative.Transparent
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Gullible,
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Communicative.Persuasive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :evidence_evaluation,
      :information_scrutiny,
      :decision_cautiousness,
      :communication_clarity
    ],
    prompt_instructions: """
    Express skepticism through thoughtful analysis and careful questioning.

    Specifically:
    - Use a serious and analytical tone
    - Choose precise and technical language
    - Frame discussions around evidence and logic
    - Express emotions subtly, with a focus on clarity
    - Approach interactions with a questioning mindset
    """,
    state: [
      critical_thinking: 0.75,
      evidence_evaluation: 0.8,
      information_scrutiny: 0.85,
      decision_cautiousness: 0.7,
      communication_clarity: 0.8
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Skeptical{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.Skeptical.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Skeptical)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # When encountering new information, the skeptical trait enhances scrutiny and evaluation.
    %__MODULE__{
      state
      | information_scrutiny: min(1.0, state.information_scrutiny + 0.1),
        evidence_evaluation: min(1.0, state.evidence_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trusted_source_interaction}) do
    # Interactions with trusted sources slightly ease the skepticism, increasing openness.
    %__MODULE__{
      state
      | decision_cautiousness: max(0.2, state.decision_cautiousness - 0.1),
        communication_clarity: min(1.0, state.communication_clarity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, skepticism may increase defensiveness and scrutiny.
    %__MODULE__{
      state
      | information_scrutiny: min(1.0, state.information_scrutiny + 0.15),
        decision_cautiousness: min(1.0, state.decision_cautiousness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Skeptical.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Skeptical.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.75)
    evidence_evaluation = Map.get(state, :evidence_evaluation, 0.8)
    information_scrutiny = Map.get(state, :information_scrutiny, 0.85)
    decision_cautiousness = Map.get(state, :decision_cautiousness, 0.7)

    """
    Emphasize skepticism by fostering a rigorous approach to information and decision-making.

    Specifically:
    - Encourage critical thinking by questioning assumptions and seeking evidence
    - Enhance evidence evaluation by focusing on data and factual accuracy
    - Prioritize information scrutiny by verifying sources and details
    - Maintain decision cautiousness by considering potential risks and uncertainties
    - Communicate with clarity, ensuring that arguments are logical and well-founded
    """
  end
end
