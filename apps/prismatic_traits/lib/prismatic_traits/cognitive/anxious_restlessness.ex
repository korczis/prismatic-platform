defmodule PrismaticTraits.Cognitive.AnxiousRestlessness do
  @moduledoc """
  Anxious_restlessness trait implementation representing a heightened state of cognitive alertness and unease.

  This trait reflects a tendency toward overthinking and hyper-vigilance and influences behaviors such as impulsivity and rapid decision-making under pressure.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `impulse_control` - Impulse control (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `stress_response` - Stress response (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          impulse_control: float(),
          decision_making: float(),
          attention_to_detail: float(),
          stress_response: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily soothe restlessness, leading to more calm decision-making.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can exacerbate feelings of unease, increasing restlessness.
      negative: 0.8,
      # Conflicts heighten the sense of urgency and discomfort, intensifying anxious restlessness.
      conflict: 0.7
    },
    environmental_stimulation: %{
      # Low stimulation can reduce alertness but may also lead to increased internal rumination.
      low: 0.9,
      # Baseline
      moderate: 1.0,
      # High stimulation heightens cognitive alertness and may increase anxiety.
      high: 1.3,
      # Chaotic environments can significantly amplify feelings of restlessness and anxiety.
      chaotic: 1.5
    },
    task_complexity: %{
      # Simple tasks might not engage this trait fully, leading to impatience.
      simple: 0.9,
      # Baseline
      balanced: 1.0,
      # Complex tasks engage the mind, potentially easing restlessness through focus.
      complex: 1.2,
      # Overwhelming tasks can heighten anxiety and restlessness due to perceived pressure.
      overwhelming: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxious_restlessness,
    base_strength: 72,
    description: """
    Anxious restlessness is characterized by a constant state of mental alertness and unease, often manifesting as a need to take immediate action or make rapid decisions.
    This trait influences behaviors such as impulsivity, rapid speech, and a tendency to overthink in high-pressure situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Cognitive.AdaptiveResilience,
      PrismaticTraits.Emotional.EmpathicSensitivity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CalmFocus,
      PrismaticTraits.Cognitive.DeliberatePlanning,
      PrismaticTraits.Emotional.StoicDetachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :impulse_control,
      :decision_making,
      :attention_to_detail,
      :stress_response,
      :communication_style
    ],
    prompt_instructions: """
    Express anxious restlessness through dynamic and rapid communication.

    Specifically:
    - Use energetic and urgent tones in language.
    - Opt for vivid and expressive word choices to convey a sense of immediacy.
    - Frame thoughts from a first-person perspective to emphasize personal urgency.
    - Show emotional fluctuations and intensity in expression.
    - Approach interactions with a sense of urgency and a need for immediate resolution.
    """,
    state: [
      impulse_control: 0.6,
      decision_making: 0.7,
      attention_to_detail: 0.5,
      stress_response: 0.8,
      communication_style: 0.7
    ]

  @impl true
@doc """
Handles the sudden_change event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxiousRestlessness{}
    iex> event = %{type: :sudden_change}
    iex> updated_state = PrismaticTraits.Cognitive.AnxiousRestlessness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxiousRestlessness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :sudden_change}) do

    # Sudden changes can increase anxiety, leading to heightened restlessness and impulsivity.
    %__MODULE__{
      state
      | impulse_control: max(0.0, state.impulse_control - 0.2),
        stress_response: min(1.0, state.stress_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can temporarily calm anxious restlessness, improving decision-making and impulse control.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        impulse_control: min(1.0, state.impulse_control + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts typically exacerbate anxious restlessness, leading to reduced impulse control and heightened stress.
    %__MODULE__{
      state
      | impulse_control: max(0.0, state.impulse_control - 0.1),
        stress_response: min(1.0, state.stress_response + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    # Complex challenges can help focus the mind, potentially reducing restlessness by engaging cognitive resources.
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousRestlessness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxiousRestlessness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    impulse_control = Map.get(state, :impulse_control, 0.6)
    decision_making = Map.get(state, :decision_making, 0.7)
    stress_response = Map.get(state, :stress_response, 0.8)

    """
    Express anxious_restlessness by focusing on the internal turmoil and urgency.

    Specifically:
    - Highlight impulsive tendencies when impulse control is low (currently #{impulse_control}).
    - Emphasize rapid decision-making processes, particularly if decision-making is heightened (currently #{decision_making}).
    - Reflect high stress levels in tone and language, given a stress response of #{stress_response}.
    - Use dynamic and expressive communication to convey a sense of urgency and immediacy.
    - Frame interactions with a focus on quickly resolving perceived threats or challenges.
    """
  end
end
