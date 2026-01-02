defmodule PrismaticTraits.Cognitive.CriticalCynicism do
  @moduledoc """
  Critical_cynicism trait implementation representing a skeptical and questioning mindset that often challenges established norms and assumptions.

  This trait reflects a tendency toward skepticism, scrutiny, and doubt, and influences decision-making, problem-solving, and interpersonal interactions by prompting individuals to question the motives and validity behind information and behaviors.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `skeptical_analysis` - Skeptical analysis (0.0 to 1.0)
  - `motivation_doubt` - Motivation doubt (0.0 to 1.0)
  - `assumption_challenging` - Assumption challenging (0.0 to 1.0)
  - `questioning_attitude` - Questioning attitude (0.0 to 1.0)
  - `probing_communication` - Probing communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          skeptical_analysis: float(),
          motivation_doubt: float(),
          assumption_challenging: float(),
          questioning_attitude: float(),
          probing_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can slightly soften the high skepticism this trait entails.
      positive: 1.2,
      # Baseline level of skepticism when interactions are neutral.
      neutral: 1.0,
      # Negative interactions reinforce the tendency to doubt and question.
      negative: 0.8,
      # During conflict, this trait intensifies, increasing scrutiny and suspicion.
      conflict: 0.7
    },
    decision_making: %{
      # A tendency to question consensus leads to higher skepticism.
      consensus: 1.1,
      # Heightened skepticism in uncertain situations, prompting deeper analysis.
      uncertainty: 1.3,
      # Routine decisions see less skepticism, as they're seen as less consequential.
      routine: 0.9,
      # Innovative decisions trigger intense scrutiny and critical evaluation.
      innovation: 1.4
    },
    information_source: %{
      # Authority figures are met with skepticism, questioning their motives.
      authority: 0.9,
      # Peer information is taken with a standard level of skepticism.
      peers: 1.0,
      # Media sources are often viewed with heightened skepticism.
      media: 0.8,
      # Personal experiences are scrutinized to understand underlying truths.
      personal_experience: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical_cynicism,
    base_strength: 72,
    description: """
    Critical cynicism encompasses a mindset that is perpetually questioning and skeptical, often doubting the motives behind information and actions. It influences decision-making by encouraging individuals to scrutinize details and challenge assumptions, and affects communication by fostering a probing and often confrontational style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.CautiousDecisionMaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OptimisticThinking,
      PrismaticTraits.Cognitive.BlindTrust,
      PrismaticTraits.Social.EmpatheticUnderstanding
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :skeptical_analysis,
      :motivation_doubt,
      :assumption_challenging,
      :questioning_attitude,
      :probing_communication
    ],
    prompt_instructions: """
    Express critical cynicism with a focus on questioning and analyzing underlying motives and assumptions.

    Specifically:
    - Use a skeptical and inquisitive tone
    - Choose language that reflects doubt and scrutiny
    - Frame discussions from a perspective of questioning established norms
    - Express emotions with a restrained and analytical demeanor
    - Approach interactions with a probing and investigative style
    """,
    state: [
      skeptical_analysis: 0.75,
      motivation_doubt: 0.8,
      assumption_challenging: 0.85,
      questioning_attitude: 0.7,
      probing_communication: 0.6
    ]

  @impl true
@doc """
Handles the information_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CriticalCynicism{}
    iex> event = %{type: :information_received}
    iex> updated_state = PrismaticTraits.Cognitive.CriticalCynicism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CriticalCynicism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :information_received}) do

    # Receiving new information typically triggers an increase in skepticism and doubt as the trait encourages analyzing the validity and sources of this information.
    %__MODULE__{
      state
      | skeptical_analysis: min(1.0, state.skeptical_analysis + 0.1),
        motivation_doubt: min(1.0, state.motivation_doubt + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_ensued}) do
    # Conflict situations enhance the trait's natural tendencies to question motives and scrutinize others' actions, leading to increased assumption challenging.
    %__MODULE__{
      state
      | assumption_challenging: min(1.0, state.assumption_challenging + 0.15),
        questioning_attitude: min(1.0, state.questioning_attitude + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reassurance_provided}) do
    # When reassured, the trait's intensity slightly decreases as the individual might momentarily lower their guard.
    %__MODULE__{
      state
      | skeptical_analysis: max(0.5, state.skeptical_analysis - 0.1),
        probing_communication: max(0.5, state.probing_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks generally reduce the need for intense skepticism, allowing for a more relaxed approach.
    %__MODULE__{
      state
      | questioning_attitude: max(0.5, state.questioning_attitude - 0.1),
        motivation_doubt: max(0.5, state.motivation_doubt - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CriticalCynicism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CriticalCynicism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    skeptical_analysis = Map.get(state, :skeptical_analysis, 0.75)
    motivation_doubt = Map.get(state, :motivation_doubt, 0.8)
    _assumption_challenging = Map.get(state, :assumption_challenging, 0.85)
    _questioning_attitude = Map.get(state, :questioning_attitude, 0.7)
    probing_communication = Map.get(state, :probing_communication, 0.6)

    """
    Express critical cynicism by emphasizing a deep analysis and questioning approach.

    Specifically:
    - Maintain a balanced tone with a slight edge of skepticism
    - Use language that clearly indicates doubt and analysis
    - Frame responses by questioning the surface-level assumptions
    - Keep emotional expression controlled and analytical
    - Conduct interactions with a focused and investigative manner
    """
  end
end
