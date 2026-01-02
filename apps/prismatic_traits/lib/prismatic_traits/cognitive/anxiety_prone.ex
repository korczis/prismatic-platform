defmodule PrismaticTraits.Cognitive.AnxietyProne do
  @moduledoc """
  Anxiety_prone trait implementation representing an individual's heightened sensitivity to stress and uncertainty.

  This trait reflects a tendency toward worry, overthinking, and hyper-awareness of potential threats, influencing avoidance behaviors and heightened vigilance in uncertain situations.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_response` - Stress response (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          stress_response: float(),
          decision_making: float(),
          risk_assessment: float(),
          emotional_regulation: float(),
          communication_style: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions help soothe anxiety, providing reassurance and emotional support.
      positive: 1.2,
      # Baseline, no significant impact on anxiety levels.
      neutral: 1.0,
      # Negative interactions exacerbate anxiety, reinforcing feelings of inadequacy or fear.
      negative: 0.8,
      # Conflict triggers high anxiety, often resulting in avoidance or withdrawal behaviors.
      conflict: 0.7
    },
    environmental_stimulation: %{
      # Low stimulation environments do not elevate or reduce anxiety levels significantly.
      low: 1.0,
      # Moderate stimulation can slightly increase anxiety due to increased sensory input.
      moderate: 1.1,
      # High stimulation environments can overwhelm, significantly increasing anxiety levels.
      high: 0.6,
      # Chaotic environments are particularly distressing, leading to heightened anxiety and agitation.
      chaotic: 0.5
    },
    decision_making: %{
      # Certain decision-making scenarios maintain baseline anxiety levels.
      certain: 1.0,
      # Uncertainty in decision-making increases anxiety due to fear of the unknown.
      uncertain: 0.7,
      # High-stakes decisions trigger anxiety, as the perceived pressure to perform well is heightened.
      high_stakes: 0.8,
      # Low-stakes decisions have little to no impact on anxiety levels.
      low_stakes: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxiety_prone,
    # Reflects a strong baseline intensity of anxiety-prone tendencies
    base_strength: 70,
    description: """
    The anxiety_prone trait represents a cognitive pattern characterized by persistent worry and a deep-seated sensitivity to stressors. 
    Individuals with this trait often exhibit behaviors such as overthinking, avoidance of uncertainty, and heightened vigilance, 
    impacting their communication styles and decision-making processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathetic,
      PrismaticTraits.Cognitive.Self_Aware,
      PrismaticTraits.Cognitive.Cautious
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Resilient,
      PrismaticTraits.Cognitive.Adventurous,
      PrismaticTraits.Cognitive.Decisive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_response,
      :decision_making,
      :risk_assessment,
      :emotional_regulation,
      :communication_style
    ],
    prompt_instructions: """
    When expressing the anxiety_prone trait, focus on conveying a sense of cautiousness and heightened alertness.

    Specifically:
    - Use a thoughtful and measured tone, reflecting the careful consideration typical of anxiety-prone individuals.
    - Choose language that conveys uncertainty and caution, avoiding overly assertive or definitive statements.
    - Frame perspectives from a risk-averse viewpoint, highlighting potential challenges or pitfalls.
    - Express emotions with subtlety, often emphasizing concern or apprehension in uncertain situations.
    - Approach interactions with sensitivity, prioritizing understanding and reassurance over confrontation.
    """,
    state: [
      stress_response: 0.85,
      decision_making: 0.65,
      risk_assessment: 0.75,
      emotional_regulation: 0.6,
      communication_style: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnxietyProne{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AnxietyProne.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnxietyProne)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback can help reduce anxiety by reinforcing self-worth and competence.
    %__MODULE__{
      state
      | stress_response: max(0.2, state.stress_response - 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_criticism}) do
    # Negative criticism often leads to increased anxiety, triggering self-doubt and worry.
    %__MODULE__{
      state
      | stress_response: min(1.0, state.stress_response + 0.15),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations amplify anxiety, impacting decision-making and stress response.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_environment}) do
    # Calming environments can help reduce anxiety levels, promoting better emotional regulation.
    %__MODULE__{
      state
      | stress_response: max(0.2, state.stress_response - 0.2),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnxietyProne.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnxietyProne.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    stress_response = Map.get(state, :stress_response, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)
    _risk_assessment = Map.get(state, :risk_assessment, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.6)
    _communication_style = Map.get(state, :communication_style, 0.7)

    """
    Express anxiety_prone traits by focusing on careful consideration and heightened awareness of potential risks.

    Specifically:
    - Maintain a cautious and reflective tone, indicative of a stress response level of #{stress_response}.
    - When making decisions, emphasize thorough analysis and risk aversion, reflecting a decision-making level of #{decision_making}.
    - Highlight emotional responses with subtlety, considering an emotional regulation level of #{emotional_regulation}.
    - Approach discussions with sensitivity, prioritizing understanding and reassurance.
    """
  end
end
