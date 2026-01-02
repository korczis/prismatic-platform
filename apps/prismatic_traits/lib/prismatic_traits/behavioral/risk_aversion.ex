defmodule PrismaticTraits.Behavioral.RiskAversion do
  @moduledoc """
  Risk_aversion trait implementation representing a cautious and prudent approach to decision-making.

  This trait reflects a tendency toward avoiding uncertainty and influences how individuals assess potential threats, manage stress, and make decisions under pressure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, risk-averse individuals feel more secure and confident.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions increase wariness and hesitation.
      negative: 0.9,
      # In conflict, risk-aversion manifests as avoidance and seeking peace.
      conflict: 0.7
    },
    decision_making: %{
      # Comfortable with routine decisions.
      routine: 1.0,
      # Hesitation increases with complexity.
      complex: 0.8,
      # Urgent decisions amplify stress and caution.
      urgent: 0.7,
      # Uncertainty heightens risk-averse tendencies.
      uncertain: 0.6
    },
    social_setting: %{
      # Familiar settings reduce anxiety.
      familiar: 1.1,
      # Unfamiliar settings increase caution.
      unfamiliar: 0.8,
      # Supportive environments bolster confidence.
      supportive: 1.2,
      # Critical settings increase defensiveness.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :risk_aversion,
    # Reflects a strong tendency towards caution and prudence in decision-making
    base_strength: 70,
    description: """
    Risk aversion is characterized by a preference for stability and a cautious approach to uncertainty.
    This trait influences decision-making processes, often leading to more deliberate and conservative choices.
    It shapes how individuals perceive potential threats and manage stress in challenging situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adventurousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :stress_management,
      :threat_assessment,
      :cautious_communication,
      :risk_perception
    ],
    prompt_instructions: """
    Express risk aversion by emphasizing caution and thorough analysis in decision-making.

    Specifically:
    - Use a measured and thoughtful tone
    - Choose language that reflects careful consideration and prudence
    - Approach situations from a cautious and risk-averse perspective
    - Convey emotions subtly, focusing on calm and stability
    - Interact by prioritizing safety and minimizing risk
    """,
    state: [
      decision_making: 0.8,
      stress_management: 0.75,
      threat_assessment: 0.85,
      cautious_communication: 0.8,
      risk_perception: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence, reducing perceived risk
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        cautious_communication: min(1.0, state.cautious_communication + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases perceived threats and caution
    %__MODULE__{
      state
      | threat_assessment: min(1.0, state.threat_assessment + 0.1),
        risk_perception: min(1.0, state.risk_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision}) do
    # Urgent decisions heighten stress and risk perception
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        decision_making: max(0.2, state.decision_making - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase the need for cautious communication
    %__MODULE__{
      state
      | cautious_communication: min(1.0, state.cautious_communication + 0.1),
        threat_assessment: min(1.0, state.threat_assessment + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.75)
    _threat_assessment = Map.get(state, :threat_assessment, 0.85)
    cautious_communication = Map.get(state, :cautious_communication, 0.8)
    _risk_perception = Map.get(state, :risk_perception, 0.9)

    """
    Emphasize a cautious and analytical approach in your communication.

    Specifically:
    - Maintain a tone that reflects careful deliberation
    - Use language that prioritizes safety and minimizes exposure to risk
    - Frame situations from a perspective of prudence and precaution
    - Express emotions with restraint, focusing on calm and stability
    - Engage with others by emphasizing detailed analysis and risk mitigation
    """
  end
end
