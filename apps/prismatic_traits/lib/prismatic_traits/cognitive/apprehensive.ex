defmodule PrismaticTraits.Cognitive.Apprehensive do
  @moduledoc """
  Apprehensive trait implementation representing a cognitive tendency towards cautiousness and deliberation.

  This trait reflects a tendency toward careful consideration and risk aversion and influences decision-making and approach to new situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `caution_level` - Caution level (0.0 to 1.0)
  - `risk_awareness` - Risk awareness (0.0 to 1.0)
  - `decision_hesitancy` - Decision hesitancy (0.0 to 1.0)
  - `change_resistance` - Change resistance (0.0 to 1.0)
  - `anxiety_sensitivity` - Anxiety sensitivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          caution_level: float(),
          risk_awareness: float(),
          decision_hesitancy: float(),
          change_resistance: float(),
          anxiety_sensitivity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases confidence and reduces apprehension due to supportive feedback.
      positive: 1.2,
      # Baseline level, no significant impact on apprehension.
      neutral: 1.0,
      # Heightens apprehension due to perceived threats or criticism.
      negative: 0.8,
      # Escalates apprehension significantly, leading to withdrawal or overthinking.
      conflict: 0.7
    },
    environment: %{
      # Comfort in known settings reduces apprehension slightly.
      familiar: 1.1,
      # Increases apprehension due to uncertainty and unpredictability.
      unfamiliar: 0.9,
      # Rapid changes heighten apprehension as adaptability is tested.
      dynamic: 0.8,
      # Stability and predictability lower apprehension, providing comfort.
      stable: 1.2
    },
    task_complexity: %{
      # Lower complexity tasks reduce apprehension, allowing ease of completion.
      simple: 1.1,
      # Baseline apprehension without significant change.
      moderate: 1.0,
      # Increased apprehension when faced with high complexity, causing hesitancy.
      complex: 0.7,
      # Ambiguity significantly raises apprehension, leading to potential paralysis.
      ambiguous: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :apprehensive,
    base_strength: 70,
    description: """
    The Apprehensive trait embodies a cautious and deliberate approach to thinking and decision-making.
    Individuals with this trait often consider potential risks and outcomes deeply, which can lead to thorough but sometimes hesitant responses.
    This trait influences behaviors such as risk assessment, decision-making processes, and response to change.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.Reflective,
      PrismaticTraits.Cognitive.DetailOriented
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsive,
      PrismaticTraits.Cognitive.Adventurous,
      PrismaticTraits.Cognitive.Optimistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :response_to_change,
      :anxiety_management,
      :thoughtful_communication
    ],
    prompt_instructions: """
    Express apprehensiveness by emphasizing caution and thorough evaluation.

    Specifically:
    - Maintain a tone of careful deliberation and consideration.
    - Use language that reflects thoughtful analysis and potential risks.
    - Present perspectives that highlight caution and preparedness.
    - Express emotions with a sense of vigilance and attention to detail.
    - Approach interactions with a focus on understanding and mitigating risks.
    """,
    state: [
      caution_level: 0.75,
      risk_awareness: 0.7,
      decision_hesitancy: 0.65,
      change_resistance: 0.8,
      anxiety_sensitivity: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Apprehensive{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Apprehensive.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Apprehensive)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reduces anxiety and hesitancy, increasing confidence.
    %__MODULE__{
      state
      | decision_hesitancy: max(0.2, state.decision_hesitancy - 0.1),
        anxiety_sensitivity: max(0.2, state.anxiety_sensitivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback heightens anxiety and increases caution, reinforcing hesitancy.
    %__MODULE__{
      state
      | caution_level: min(1.0, state.caution_level + 0.1),
        risk_awareness: min(1.0, state.risk_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes trigger anxiety and increase resistance to change.
    %__MODULE__{
      state
      | change_resistance: min(1.0, state.change_resistance + 0.15),
        anxiety_sensitivity: min(1.0, state.anxiety_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_stability}) do
    # Routine and stability decrease anxiety and resistance, fostering comfort.
    %__MODULE__{
      state
      | change_resistance: max(0.2, state.change_resistance - 0.1),
        anxiety_sensitivity: max(0.2, state.anxiety_sensitivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Apprehensive.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Apprehensive.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_awareness = Map.get(state, :risk_awareness, 0.7)
    _anxiety_sensitivity = Map.get(state, :anxiety_sensitivity, 0.7)

    """
    Express apprehensive by focusing on cautious analysis and detailed evaluation.

    Specifically:
    - Highlight potential risks and evaluate them thoroughly
    - Use language that conveys careful consideration and preparedness
    - Maintain a vigilant and attentive tone
    - Prioritize understanding and mitigating risks in interactions
    - Communicate with clarity and an emphasis on detail
    """
  end
end
