defmodule PrismaticTraits.Cognitive.AnxiousReactivity do
  @moduledoc """
  Anxious_reactivity trait implementation representing a heightened sensitivity to stress and uncertainty.

  This trait reflects a tendency toward heightened vigilance and worry, influencing behaviors such as cautious decision-making and heightened emotional responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `vigilance` - Vigilance (0.0 to 1.0)
  - `emotional_sensitivity` - Emotional sensitivity (0.0 to 1.0)
  - `caution` - Caution (0.0 to 1.0)
  - `stress_tolerance` - Stress tolerance (0.0 to 1.0)
  - `reassurance_seeking` - Reassurance seeking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          vigilance: float(),
          emotional_sensitivity: float(),
          caution: float(),
          stress_tolerance: float(),
          reassurance_seeking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance and can temporarily alleviate anxiety.
      positive: 1.2,
      # Baseline where the trait maintains its standard level of reactivity.
      neutral: 1.0,
      # Negative interactions amplify anxiety, leading to increased stress and worry.
      negative: 0.8,
      # During conflict, this trait intensifies, causing heightened vigilance and defensive behavior.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress environments slightly reduce anxious reactivity, providing calm.
      low: 1.1,
      # Baseline where the trait functions normally without additional stressors.
      moderate: 1.0,
      # High stress environments significantly increase anxious tendencies.
      high: 0.6,
      # Chaotic settings drastically amplify anxiety, often leading to overwhelm.
      chaotic: 0.5
    },
    personal_security: %{
      # Feeling secure can moderate anxiety, promoting a sense of safety.
      secure: 1.1,
      # Uncertainty maintains baseline anxiety levels.
      uncertain: 0.9,
      # Perceived threats drastically increase anxious reactions and defensive measures.
      threatened: 0.6,
      # Stability helps maintain typical anxious reactivity without escalation.
      stable: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxious_reactivity,
    # Reflects a relatively strong baseline intensity for this trait
    base_strength: 70,
    description: """
    Anxious_reactivity represents a cognitive pattern characterized by heightened sensitivity to potential threats and a predisposition towards worry.
    It influences cautious decision-making, frequent anticipation of negative outcomes, and a strong need for reassurance and security.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.OptimisticOutlook,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_responsiveness,
      :risk_assessment,
      :stress_management,
      :interpersonal_interaction
    ],
    prompt_instructions: """
    Express anxious_reactivity by highlighting a focus on potential risks and uncertainties.

    Specifically:
    - Use a cautious and deliberate tone
    - Select words that convey careful consideration and potential caution
    - Frame situations with an emphasis on potential challenges and outcomes
    - Express emotions with heightened sensitivity and awareness
    - Approach interactions with a focus on seeking reassurance and clarity
    """,
    state: [
      vigilance: 0.75,
      emotional_sensitivity: 0.8,
      caution: 0.7,
      stress_tolerance: 0.6,
      reassurance_seeking: 0.85
    ]

  @impl true
@doc """
Handles the increase_positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxiousReactivity{}
    iex> event = %{type: :increase_positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.AnxiousReactivity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxiousReactivity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :increase_positive_interaction}) do

    # Positive interactions lower anxiety by providing reassurance, thus increasing stress tolerance.
    %__MODULE__{
      state
      | stress_tolerance: min(1.0, state.stress_tolerance + 0.1),
        reassurance_seeking: max(0.2, state.reassurance_seeking - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_conflict}) do
    # Conflict heightens anxiety, reducing stress tolerance and increasing emotional sensitivity.
    %__MODULE__{
      state
      | stress_tolerance: max(0.2, state.stress_tolerance - 0.2),
        emotional_sensitivity: min(1.0, state.emotional_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_uncertainty}) do
    # Uncertainty increases the need for reassurance and vigilance.
    %__MODULE__{
      state
      | vigilance: min(1.0, state.vigilance + 0.15),
        reassurance_seeking: min(1.0, state.reassurance_seeking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_environment}) do
    # High stress environments drastically increase caution and reduce stress tolerance.
    %__MODULE__{
      state
      | caution: min(1.0, state.caution + 0.2),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.25)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousReactivity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousReactivity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    vigilance = Map.get(state, :vigilance, 0.75)
    stress_tolerance = Map.get(state, :stress_tolerance, 0.6)

    """
    Express anxious_reactivity by focusing on vigilance and the importance of preparedness.

    Specifically:
    - Maintain a vigilant stance towards potential risks
    - Use language that emphasizes careful risk assessment and preparation
    - Frame communications with a focus on proactive measures and foresight
    - Balance emotional expression with a drive for clarity and security
    - Engage interactions with a cautious, yet considerate approach
    """
  end
end
