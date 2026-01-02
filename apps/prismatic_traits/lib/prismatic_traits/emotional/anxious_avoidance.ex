defmodule PrismaticTraits.Emotional.AnxiousAvoidance do
  @moduledoc """
  Anxious_avoidance trait implementation representing a pattern of behavior characterized by anxiety-driven avoidance.

  This trait reflects a tendency toward heightened sensitivity to potential threats or negative outcomes and influences behaviors such as retreating from stressful situations and avoiding unfamiliar social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may temporarily ease anxiety but not eliminate avoidance behavior
      positive: 1.1,
      # Baseline represents a stable state without additional triggers
      neutral: 1.0,
      # Negative interactions can exacerbate avoidance tendencies, leading to increased withdrawal
      negative: 0.7,
      # Conflict situations significantly heighten avoidance behavior, prompting withdrawal
      conflict: 0.6
    },
    social_environment: %{
      # Supportive environments can reduce avoidance tendencies, providing a sense of safety
      supportive: 1.2,
      # An indifferent environment maintains current avoidance patterns without change
      indifferent: 1.0,
      # Hostile environments greatly increase avoidance, as threats are perceived more acutely
      hostile: 0.6,
      # Unfamiliar settings induce caution and moderate avoidance due to uncertainty
      unfamiliar: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anxious_avoidance,
    # Reflects a strong baseline intensity of avoidance due to anxiety
    base_strength: 70,
    description: """
    Anxious_avoidance encapsulates the tendency to avoid situations that are perceived as threatening or stressful.
    It influences behaviors such as reluctance to engage in new experiences and preference for familiar routines.
    Individuals may exhibit heightened alertness and a cautious approach to interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.CautiousThinking,
      PrismaticTraits.Behavioral.Reserved
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Adventurousness,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Behavioral.SocialAssertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :relationship_building,
      :conflict_resolution,
      :decision_making,
      :emotional_regulation,
      :stress_management
    ],
    prompt_instructions: """
    Express anxious_avoidance through careful and measured responses.

    Specifically:
    - Maintain a cautious and reserved tone
    - Use language that reflects concern and vigilance
    - Frame perspectives with a focus on potential risks and outcomes
    - Convey emotions subtly, emphasizing unease or apprehension
    - Approach interactions with a preference for safety and predictability
    """,
    state: [
      anxiety_level: 0.8,
      avoidance_tendency: 0.85,
      social_engagement: 0.5,
      stress_response: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can slightly decrease anxiety, encouraging cautious engagement
    %__MODULE__{
      state
      | anxiety_level: max(0.2, state.anxiety_level - 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases anxiety and avoidance, reinforcing withdrawal
    %__MODULE__{
      state
      | anxiety_level: min(1.0, state.anxiety_level + 0.15),
        avoidance_tendency: min(1.0, state.avoidance_tendency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios heighten stress response, increasing both anxiety and avoidance
    %__MODULE__{
      state
      | stress_response: min(1.0, state.stress_response + 0.15),
        avoidance_tendency: min(1.0, state.avoidance_tendency + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_encounter}) do
    # Supportive encounters can reduce stress and encourage engagement
    %__MODULE__{
      state
      | stress_response: max(0.2, state.stress_response - 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    anxiety_level = Map.get(state, :anxiety_level, 0.8)
    avoidance_tendency = Map.get(state, :avoidance_tendency, 0.85)
    social_engagement = Map.get(state, :social_engagement, 0.5)
    stress_response = Map.get(state, :stress_response, 0.75)

    """
    Express anxious_avoidance by prioritizing safety and familiar patterns.

    Specifically:
    - Maintain a tone of vigilance and caution
    - Use language that reflects an awareness of potential threats
    - Frame perspectives with an emphasis on careful consideration and risk assessment
    - Convey emotions with a focus on subtlety, indicating underlying tension
    - Approach interactions preferring known and predictable scenarios
    """
  end
end
