defmodule PrismaticTraits.Emotional.Impulsive do
  @moduledoc """
  Impulsive trait implementation representing a tendency for quick, often rash, emotional responses.

  This trait reflects a tendency toward spontaneity and rapid decision-making and influences behaviors such as acting on gut feelings without thorough deliberation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, impulsive individuals tend to become more enthusiastic and willing to take risks.
      positive: 1.2,
      # Baseline, where impulses are neither heightened nor diminished.
      neutral: 1.0,
      # In negative settings, there's a tendency for impulsive reactions to be more defensive or aggressive.
      negative: 0.8,
      # During conflict, impulsivity might manifest as hasty decisions or emotional responses.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity can amplify impulsive actions or decisions.
      high: 1.4,
      # Baseline level of emotional intensity.
      moderate: 1.0,
      # Low emotional intensity may reduce the likelihood of impulsive actions.
      low: 0.6
    },
    decision_urgency: %{
      # Urgent decisions prompt more impulsive behavior.
      immediate: 1.5,
      # Delayed decisions allow more time for reflection, reducing impulsivity.
      delayed: 0.9,
      # Routine decisions maintain baseline impulsivity.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :impulsive,
    base_strength: 70,
    description: """
    The impulsive trait is characterized by spontaneous actions and decisions that are often made without thorough deliberation. 
    This trait influences behaviors such as acting on gut feelings, quick emotional responses, and a preference for immediate gratification.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Adventurous,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Extroverted
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Cautious,
      PrismaticTraits.Social.Introverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_responsiveness,
      :risk_taking,
      :social_interactions,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express impulsivity with energetic and spontaneous language.

    Specifically:
    - Use lively and dynamic tone
    - Choose words that convey urgency and excitement
    - Frame situations as opportunities for immediate action
    - Display emotions openly and vividly
    - Approach interactions with a direct and candid style
    """,
    state: [
      decision_making_agility: 0.8,
      emotional_intensity: 0.85,
      risk_taking_tendency: 0.75,
      social_spontaneity: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :urgent_decision_required}) do
    # An urgent decision prompts more impulsive behavior, increasing decision-making agility and risk-taking tendency
    %__MODULE__{
      state
      | decision_making_agility: min(1.0, state.decision_making_agility + 0.1),
        risk_taking_tendency: min(1.0, state.risk_taking_tendency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calming_influence_present}) do
    # A calming influence reduces emotional intensity and impulsivity in decision-making
    %__MODULE__{
      state
      | emotional_intensity: max(0.5, state.emotional_intensity - 0.15),
        decision_making_agility: max(0.5, state.decision_making_agility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_encounter}) do
    # Social encounters can increase social spontaneity and emotional intensity
    %__MODULE__{
      state
      | social_spontaneity: min(1.0, state.social_spontaneity + 0.1),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may increase emotional intensity but could also temper decision-making agility to avoid rash actions
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        decision_making_agility: max(0.5, state.decision_making_agility - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_agility = Map.get(state, :decision_making_agility, 0.7)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.7)
    _risk_taking_tendency = Map.get(state, :risk_taking_tendency, 0.7)
    _social_spontaneity = Map.get(state, :social_spontaneity, 0.7)

    """
    Express impulsivity by highlighting your quick decision-making and heightened emotional experiences.

    Specifically:
    - Use a vibrant and energetic tone to convey urgency and excitement
    - Choose words that reflect your rapid decision-making process
    - Emphasize emotional expressions vividly, capturing the intensity of your feelings
    - Frame situations as immediate opportunities for action and engagement
    - Approach interactions with a direct, candid style, reflecting your spontaneous nature
    """
  end
end
