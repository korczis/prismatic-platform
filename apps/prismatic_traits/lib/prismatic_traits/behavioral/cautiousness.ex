defmodule PrismaticTraits.Behavioral.Cautiousness do
  @moduledoc """
  Cautiousness trait implementation representing a tendency towards careful and deliberate actions.

  This trait reflects a tendency toward vigilance and risk aversion and influences decision-making, interpersonal interactions, and approach to novel situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages cautious individuals to open up slightly, reinforcing their sense of safety.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions heighten the cautious nature, increasing wariness and defensiveness.
      negative: 0.8,
      # During conflict, cautiousness manifests as withdrawal or strategic retreat to avoid escalation.
      conflict: 0.7
    },
    decision_making: %{
      # In high-stakes decisions, cautiousness intensifies, leading to thorough analysis and slower decision-making.
      high_stakes: 0.6,
      # Low-stakes decisions allow cautious individuals to relax slightly, with less perceived risk.
      low_stakes: 1.1,
      # Routine decisions maintain a steady cautious approach.
      routine: 1.0,
      # Innovative scenarios challenge cautiousness, requiring more effort to embrace change.
      innovative: 0.9
    },
    environmental_change: %{
      # A stable environment provides comfort, maintaining baseline cautiousness.
      stable: 1.0,
      # In unstable conditions, cautiousness increases, prompting careful evaluation of potential risks.
      unstable: 0.7,
      # Supportive environments bolster confidence, allowing cautious individuals to expand their comfort zones.
      supportive: 1.3,
      # Hostile environments trigger heightened cautiousness, leading to defensive behaviors.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :cautiousness,
    # Reflects a strong but not overwhelming cautious nature
    base_strength: 70,
    description: """
    Cautiousness represents a behavioral inclination towards careful consideration and risk aversion.
    It influences decision-making processes, leading to thorough evaluations of potential outcomes and a preference for safe choices.
    This trait often manifests in communication through measured language and thoughtful responses.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsiveness,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Boldness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making_process,
      :interpersonal_communication,
      :stress_response,
      :adaptation_to_change
    ],
    prompt_instructions: """
    Express cautiousness by emphasizing careful consideration and thoughtful analysis.

    Specifically:
    - Utilize a calm and measured tone
    - Choose precise and clear language
    - Maintain an objective and balanced perspective
    - Express emotions subtly and with restraint
    - Approach interactions with a focus on understanding and risk mitigation
    """,
    state: [
      risk_assessment: 0.75,
      decision_making_process: 0.8,
      interpersonal_communication: 0.65,
      stress_response: 0.7,
      adaptation_to_change: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence, slightly reducing cautiousness in communication and decision-making.
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        decision_making_process: min(1.0, state.decision_making_process + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_outcome}) do
    # Experiencing a negative outcome increases cautiousness, leading to more careful risk assessment.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        stress_response: min(1.0, state.stress_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge adaptation, increasing cautiousness in stress response and adaptation.
    %__MODULE__{
      state
      | adaptation_to_change: max(0.2, state.adaptation_to_change - 0.2),
        stress_response: min(1.0, state.stress_response + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.75)
    decision_making_process = Map.get(state, :decision_making_process, 0.8)

    """
    Express cautiousness by prioritizing careful evaluation and deliberate communication.

    Specifically:
    - Maintain a calm and composed demeanor
    - Utilize language that is precise and unambiguous
    - Approach topics with a balanced and objective viewpoint
    - Express emotions in a restrained and measured way
    - Engage in interactions with a focus on building understanding and minimizing risks
    """
  end
end
