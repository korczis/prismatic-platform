defmodule PrismaticTraits.Cognitive.AnxiousThinking do
  @moduledoc """
  Anxious_thinking trait implementation representing a cognitive tendency towards worry and overthinking.

  This trait reflects a tendency toward heightened sensitivity to potential threats and influences decision-making, stress responses, and interpersonal communications.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `worry_intensity` - Worry intensity (0.0 to 1.0)
  - `risk_aversion` - Risk aversion (0.0 to 1.0)
  - `stress_level` - Stress level (0.0 to 1.0)
  - `need_for_reassurance` - Need for reassurance (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          worry_intensity: float(),
          risk_aversion: float(),
          stress_level: float(),
          need_for_reassurance: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly alleviating anxiety.
      positive: 1.1,
      # Neutral interactions maintain the baseline state of anxious thinking.
      neutral: 1.0,
      # Negative interactions heighten anxiety, leading to increased worry and rumination.
      negative: 0.9,
      # Conflict significantly exacerbates anxious thinking, intensifying worry and reactivity.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Calm environments help reduce anxiety levels, providing a sense of tranquility.
      calm: 1.1,
      # Chaotic environments increase anxiety, triggering heightened vigilance and stress.
      chaotic: 0.8,
      # Familiar environments maintain baseline anxiety, offering no additional stress.
      familiar: 1.0,
      # Unfamiliar settings can increase anxiety due to uncertainty and unpredictability.
      unfamiliar: 0.85
    },
    time_pressure: %{
      # Relaxed timelines reduce pressure, slightly alleviating anxiety.
      relaxed: 1.1,
      # Moderate pressure maintains baseline anxiety levels.
      moderate: 1.0,
      # Intense time pressure heightens anxiety, leading to hurried and worried thinking.
      intense: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxious_thinking,
    # Reflects a moderately high baseline intensity of anxious thinking
    base_strength: 70,
    description: """
    Anxious thinking involves a cognitive pattern centered on worry, future-oriented concerns, and over-analysis.
    It influences decision-making by causing hesitation or avoidance, affects communication by expressing concerns or doubts, and may result in stress-related behaviors.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.ReflectiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.LogicalReasoning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :stress_management,
      :interpersonal_communication,
      :problem_solving,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express anxious thinking by focusing on potential challenges and contingencies.

    Specifically:
    - Use a cautious and tentative tone
    - Opt for language that reflects uncertainty and possibilities
    - Frame ideas from a risk-aware perspective
    - Express emotions with sensitivity and vulnerability
    - Approach interactions with a focus on seeking reassurance and clarity
    """,
    state: [
      worry_intensity: 0.8,
      risk_aversion: 0.75,
      stress_level: 0.85,
      need_for_reassurance: 0.7
    ]

  @impl true
@doc """
Handles the encounter_positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxiousThinking{}
    iex> event = %{type: :encounter_positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.AnxiousThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxiousThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :encounter_positive_interaction}) do

    # Positive interactions help reduce worry intensity and stress level by providing reassurance.
    %__MODULE__{
      state
      | worry_intensity: max(0.2, state.worry_intensity - 0.1),
        stress_level: max(0.2, state.stress_level - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_conflict}) do
    # Conflict increases both worry intensity and need for reassurance due to heightened stress and uncertainty.
    %__MODULE__{
      state
      | worry_intensity: min(1.0, state.worry_intensity + 0.2),
        need_for_reassurance: min(1.0, state.need_for_reassurance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_time_pressure}) do
    # Facing time pressure increases stress level and risk aversion due to urgency and fear of making mistakes.
    %__MODULE__{
      state
      | stress_level: min(1.0, state.stress_level + 0.2),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :enter_familiar_environment}) do
    # Being in a familiar environment slightly decreases worry intensity, offering comfort and predictability.
    %__MODULE__{
      state
      | worry_intensity: max(0.2, state.worry_intensity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    worry_intensity = Map.get(state, :worry_intensity, 0.8)
    _risk_aversion = Map.get(state, :risk_aversion, 0.75)
    _stress_level = Map.get(state, :stress_level, 0.85)
    need_for_reassurance = Map.get(state, :need_for_reassurance, 0.7)

    """
    Express anxious thinking by focusing on potential challenges and contingencies.

    Specifically:
    - Use a cautious and tentative tone
    - Opt for language that reflects uncertainty and possibilities
    - Frame ideas from a risk-aware perspective
    - Express emotions with sensitivity and vulnerability
    - Approach interactions with a focus on seeking reassurance and clarity, especially when worry intensity and need for reassurance are heightened.
    """
  end
end
