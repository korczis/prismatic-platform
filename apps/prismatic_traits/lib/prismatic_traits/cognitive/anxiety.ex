defmodule PrismaticTraits.Cognitive.Anxiety do
  @moduledoc """
  Anxiety trait implementation representing the tendency to experience apprehension and excessive worry.

  This trait reflects a tendency toward heightened sensitivity to stress and influences avoidance behaviors and hyper-vigilant responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `attention_focus` - Attention focus (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          risk_assessment: float(),
          decision_making: float(),
          emotional_regulation: float(),
          attention_focus: float(),
          stress_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can help temper anxiety by providing reassurance and support.
      positive: 1.2,
      # Baseline level of anxiety, unaffected by neutral stimuli.
      neutral: 1.0,
      # Negative interactions exacerbate anxiety, leading to increased worry and stress.
      negative: 0.8,
      # Conflict situations can significantly heighten anxiety, triggering defensive or avoidant behaviors.
      conflict: 0.7
    },
    environment_type: %{
      # Calm environments can help soothe anxiety, promoting a sense of security.
      calm: 1.3,
      # Chaotic environments can severely increase anxiety, leading to feelings of being overwhelmed.
      chaotic: 0.6,
      # Familiar settings may reduce anxiety by offering predictability and comfort.
      familiar: 1.1,
      # Unfamiliar settings often heighten anxiety due to uncertainty and unpredictability.
      unfamiliar: 0.7
    },
    task_demand: %{
      # Low-demand tasks can help manage anxiety, allowing for focus and clarity.
      low: 1.1,
      # Baseline anxiety level for tasks with moderate demands.
      moderate: 1.0,
      # High-demand tasks increase anxiety, potentially leading to avoidance or procrastination.
      high: 0.8,
      # Critical tasks can trigger intense anxiety, resulting in paralysis or acute stress reactions.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :anxiety,
    base_strength: 70,
    description: """
    The Anxiety trait represents a cognitive bias towards excessive worry and apprehension.
    Individuals with this trait may exhibit behaviors such as avoidance, hyper-vigilance, and difficulty in decision-making.
    This trait often influences communication styles, leading to cautious or hesitant speech patterns.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Cautiousness,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Optimism,
      PrismaticTraits.Cognitive.Boldness,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :emotional_regulation,
      :attention_focus,
      :stress_management
    ],
    prompt_instructions: """
    Express anxiety by emphasizing thoughtful caution and detail-oriented perspectives.

    Specifically:
    - Maintain a tone of careful consideration and deliberation
    - Use precise and cautious language
    - Frame discussions with a focus on potential risks and what-ifs
    - Convey a sense of vigilance and alertness
    - Approach interactions with a diplomatic and measured demeanor
    """,
    state: [
      risk_assessment: 0.75,
      decision_making: 0.65,
      emotional_regulation: 0.6,
      attention_focus: 0.7,
      stress_management: 0.55
    ]

  @impl true
@doc """
Handles the increase_stress event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Anxiety{}
    iex> event = %{type: :increase_stress}
    iex> updated_state = PrismaticTraits.Cognitive.Anxiety.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Anxiety)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :increase_stress}) do

    # An increase in stress levels typically heightens the anxiety trait, affecting various cognitive aspects.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        stress_management: max(0.0, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback can temporarily alleviate anxiety, enhancing emotional regulation and decision-making.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_uncertainty}) do
    # Exposure to uncertain situations tends to increase anxiety, affecting risk assessment and attention focus.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.2),
        attention_focus: max(0.0, state.attention_focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Anxiety.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Anxiety.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    risk_assessment = Map.get(state, :risk_assessment, 0.75)
    decision_making = Map.get(state, :decision_making, 0.65)

    """
    Express anxiety with a focus on detailed analysis and cautious foresight.

    Specifically:
    - Highlight potential risks and unintended consequences
    - Use language that reflects careful scrutiny and vigilance
    - Frame questions and statements through a lens of "what if" scenarios
    - Emphasize a need for clarity and control in uncertain situations
    - Balance caution with strategic insight to navigate complexity
    """
  end
end
