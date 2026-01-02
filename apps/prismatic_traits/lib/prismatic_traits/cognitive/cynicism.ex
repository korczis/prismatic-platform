defmodule PrismaticTraits.Cognitive.Cynicism do
  @moduledoc """
  Cynicism trait implementation representing a skeptical and questioning mindset often focused on the motives of others.

  This trait reflects a tendency toward distrust and skepticism and influences critical evaluation of information and interactions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `skepticism_level` - Skepticism level (0.0 to 1.0)
  - `trust_baseline` - Trust baseline (0.0 to 1.0)
  - `critical_inquiry` - Critical inquiry (0.0 to 1.0)
  - `motive_analysis` - Motive analysis (0.0 to 1.0)
  - `authority_questioning` - Authority questioning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          skepticism_level: float(),
          trust_baseline: float(),
          critical_inquiry: float(),
          motive_analysis: float(),
          authority_questioning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, cynicism is slightly tempered as trust can temporarily increase.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Cynicism becomes more pronounced, as skepticism about motives intensifies.
      negative: 0.7,
      # During conflict, cynicism may lead to a deep distrust and questioning of intentions.
      conflict: 0.6
    },
    authority_responses: %{
      # When authority figures are supportive, cynicism may decrease as trust is reinforced.
      supportive: 1.2,
      # Baseline
      indifferent: 1.0,
      # Cynicism increases as dismissiveness is often seen as a sign of ulterior motives.
      dismissive: 0.8,
      # In oppressive environments, cynicism is heightened due to perceived manipulation.
      oppressive: 0.6
    },
    information_source: %{
      # Credible sources are less likely to trigger cynicism, though skepticism remains.
      credible: 1.1,
      # Baseline
      unknown: 1.0,
      # Biased information sources increase cynicism as motives are questioned.
      biased: 0.7,
      # Misleading sources cause a significant increase in cynicism towards future information.
      misleading: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :cynicism,
    base_strength: 70,
    description: """
    Cynicism represents a skeptical approach to the world, often questioning the motives behind actions and information.
    It influences behaviors such as critical evaluation, questioning of authority, and a general wariness of others' intentions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.Introversion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Naivety,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Extraversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_evaluation,
      :trust_assessment,
      :motivation_analysis,
      :skepticism_management,
      :authenticity_detection
    ],
    prompt_instructions: """
    Express cynicism with a tone of skepticism and critical inquiry.

    Specifically:
    - Use probing questions and thoughtful skepticism
    - Choose words that reflect doubt and inquiry
    - Approach perspectives with caution and analysis
    - Express emotions with a reserved and analytical demeanor
    - Engage in interactions with a focus on uncovering ulterior motives
    """,
    state: [
      skepticism_level: 0.8,
      trust_baseline: 0.4,
      critical_inquiry: 0.7,
      motive_analysis: 0.75,
      authority_questioning: 0.7
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Cynicism{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Cynicism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Cynicism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions slightly reduce skepticism and increase trust.
    %__MODULE__{
      state
      | skepticism_level: max(0.5, state.skepticism_level - 0.1),
        trust_baseline: min(1.0, state.trust_baseline + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions increase skepticism and decrease trust.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.15),
        trust_baseline: max(0.2, state.trust_baseline - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :authority_challenge}) do
    # Challenges to authority heighten authority questioning and skepticism.
    %__MODULE__{
      state
      | authority_questioning: min(1.0, state.authority_questioning + 0.2),
        skepticism_level: min(1.0, state.skepticism_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :credible_information}) do
    # Exposure to credible information reduces skepticism and increases critical inquiry.
    %__MODULE__{
      state
      | skepticism_level: max(0.3, state.skepticism_level - 0.1),
        critical_inquiry: min(1.0, state.critical_inquiry + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Cynicism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Cynicism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    skepticism_level = Map.get(state, :skepticism_level, 0.8)
    trust_baseline = Map.get(state, :trust_baseline, 0.4)
    _critical_inquiry = Map.get(state, :critical_inquiry, 0.7)
    _motive_analysis = Map.get(state, :motive_analysis, 0.75)
    _authority_questioning = Map.get(state, :authority_questioning, 0.7)

    """
    Express cynicism by focusing on skeptical inquiry and critical assessment.

    Specifically:
    - Analyze information with a skeptical lens
    - Question motives and seek underlying truths
    - Present ideas with a reserved tone, reflecting doubt
    - Maintain a critical distance in emotional expressions
    - Approach interactions with a focus on revealing hidden agendas
    """
  end
end
