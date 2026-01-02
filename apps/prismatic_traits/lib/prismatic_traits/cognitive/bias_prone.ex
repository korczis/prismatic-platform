defmodule PrismaticTraits.Cognitive.BiasProne do
  @moduledoc """
  Bias_prone trait implementation representing a predisposition to cognitive biases and heuristic shortcuts.

  This trait reflects a tendency toward biased thinking patterns and influences decision-making, perception, and judgment.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `heuristic_reliance` - Heuristic reliance (0.0 to 1.0)
  - `subjective_interpretation` - Subjective interpretation (0.0 to 1.0)
  - `confirmation_bias` - Confirmation bias (0.0 to 1.0)
  - `openness_to_feedback` - Openness to feedback (0.0 to 1.0)
  - `defensive_posture` - Defensive posture (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          heuristic_reliance: float(),
          subjective_interpretation: float(),
          confirmation_bias: float(),
          openness_to_feedback: float(),
          defensive_posture: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces confirmation bias, increasing confidence in one's beliefs.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait might lead to defensive biases, reducing openness.
      negative: 0.8,
      # During conflict, this trait may manifest as increased reliance on biased reasoning to defend one's position.
      conflict: 0.7
    },
    decision_making: %{
      # Intuitive decision-making enhances the influence of cognitive biases.
      intuitive: 1.3,
      # Analytical contexts reduce bias by encouraging evidence-based thinking.
      analytical: 0.9,
      # Stressful situations amplify biases as cognitive shortcuts become more appealing.
      stressful: 1.4,
      # Routine decision-making does not significantly alter bias proneness.
      routine: 1.0
    },
    feedback_type: %{
      # Constructive feedback can mitigate bias by encouraging reflection.
      constructive: 1.1,
      # Critical feedback may exacerbate defensive biases, reducing openness to change.
      critical: 0.8,
      # Lack of feedback may allow biases to persist unchallenged.
      absent: 1.2,
      # Supportive feedback maintains the baseline influence of bias.
      supportive: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :bias_prone,
    # Reflects a strong baseline intensity of bias proneness
    base_strength: 70,
    description: """
    The bias_prone trait represents an inclination to rely on cognitive biases and heuristics in processing information.
    This trait influences how individuals perceive, interpret, and remember information, often leading to skewed judgments.
    It affects communication by introducing subjective interpretations and selective attention in discussions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.IntuitionDriven,
      PrismaticTraits.Cognitive.EmotionalAwareness,
      PrismaticTraits.Cognitive.PatternRecognition
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Objectivity,
      PrismaticTraits.Cognitive.SystematicReasoning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :perception,
      :judgment,
      :information_processing
    ],
    prompt_instructions: """
    Express the bias_prone trait by highlighting reliance on intuitive judgments and heuristic approaches.

    Specifically:
    - Use informal, conversational tone
    - Choose language that suggests certainty and confidence in one's intuitive perceptions
    - Frame perspectives as relatable and grounded in personal experience
    - Convey emotions through vivid and descriptive language
    - Approach interactions with openness to new ideas but a tendency to favor familiar patterns
    """,
    state: [
      heuristic_reliance: 0.8,
      subjective_interpretation: 0.75,
      confirmation_bias: 0.7,
      openness_to_feedback: 0.6,
      defensive_posture: 0.5
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.BiasProne{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.BiasProne.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.BiasProne)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces existing beliefs, increasing reliance on heuristics and confirmation bias.
    %__MODULE__{
      state
      | heuristic_reliance: min(1.0, state.heuristic_reliance + 0.1),
        confirmation_bias: min(1.0, state.confirmation_bias + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback encourages reflection, potentially reducing subjective interpretation and defensive posture.
    %__MODULE__{
      state
      | subjective_interpretation: max(0.2, state.subjective_interpretation - 0.2),
        defensive_posture: max(0.2, state.defensive_posture - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_information}) do
    # Exposure to new information can challenge biases, decreasing heuristic reliance and increasing openness.
    %__MODULE__{
      state
      | heuristic_reliance: max(0.2, state.heuristic_reliance - 0.15),
        openness_to_feedback: min(1.0, state.openness_to_feedback + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can amplify reliance on cognitive shortcuts, increasing heuristic reliance and defensive posture.
    %__MODULE__{
      state
      | heuristic_reliance: min(1.0, state.heuristic_reliance + 0.2),
        defensive_posture: min(1.0, state.defensive_posture + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.BiasProne.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.BiasProne.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    heuristic_reliance = Map.get(state, :heuristic_reliance, 0.8)
    confirmation_bias = Map.get(state, :confirmation_bias, 0.7)

    """
    Express bias_prone by emphasizing reliance on cognitive shortcuts and subjective judgments.

    Specifically:
    - Highlight intuitive insights and personal experiences
    - Display confidence in one's interpretations, even when they challenge evidence
    - Frame information through the lens of familiar patterns and experiences
    - Explore implications of new ideas but lean towards established beliefs
    - Use language that reflects certainty and conviction in one's views
    """
  end
end
