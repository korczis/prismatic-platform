defmodule PrismaticTraits.Emotional.Spontaneity do
  @moduledoc """
  Spontaneity trait implementation representing an innate tendency to act on impulse and embrace the unexpected.

  This trait reflects a tendency toward impulsive decisions and influences behaviors such as taking risks, exploring new ideas without overthinking, and reacting swiftly to changing circumstances.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction bolsters the spontaneous nature, encouraging openness and rapid response.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly dampen spontaneity, leading to more cautious behavior.
      negative: 0.9,
      # During conflict, spontaneity is curtailed as focus shifts to conflict resolution.
      conflict: 0.7
    },
    environment: %{
      # A structured environment inhibits spontaneity by emphasizing rules and order.
      structured: 0.8,
      # Dynamic settings enhance spontaneous actions due to constant changes and stimuli.
      dynamic: 1.4,
      # In familiar environments, spontaneity remains balanced.
      familiar: 1.0,
      # Unfamiliar environments spark curiosity and impulsive exploration.
      unfamiliar: 1.2
    },
    time_pressure: %{
      # High time pressure amplifies spontaneous decision-making due to urgency.
      high: 1.5,
      # Moderate time pressure maintains spontaneity at a slightly increased level.
      medium: 1.2,
      # Low time pressure does not significantly alter spontaneity.
      low: 1.0,
      # Absence of time pressure may reduce spontaneous impulses as deliberation increases.
      none: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :spontaneity,
    # Reflects a strong inclination towards spontaneous behavior
    base_strength: 70,
    description: """
    The spontaneity trait embodies a readiness to embrace the unforeseen and make quick decisions.
    This trait influences behaviors such as risk-taking, adaptability, and openness to new experiences.
    It often manifests in a preference for novel ideas and a flexible communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Adaptability,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Caution,
      PrismaticTraits.Social.Reservedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :adaptability,
      :openness_to_experience,
      :communication_style
    ],
    prompt_instructions: """
    Express spontaneity through vibrant, impulsive expressions and a lively tone.

    Specifically:
    - Use enthusiastic and dynamic language
    - Highlight unpredictability and openness to new experiences
    - Frame thoughts from an adventurous perspective
    - Allow emotions to be vividly expressed
    - Engage others with an inviting and flexible interaction approach
    """,
    state: [
      impulsivity: 0.75,
      adaptability: 0.8,
      curiosity: 0.85,
      emotional_expressiveness: 0.7,
      risk_taking: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :exciting_opportunity}) do
    %__MODULE__{
      state
      | # Exciting opportunities heighten impulsivity as they encourage rapid engagement.
        impulsivity: min(1.0, state.impulsivity + 0.2),
        # Curiosity increases as new opportunities spark interest and exploration.
        curiosity: min(1.0, state.curiosity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    %__MODULE__{
      state
      | # Routine tasks may slightly suppress impulsivity due to predictability.
        impulsivity: max(0.5, state.impulsivity - 0.1),
        # Adaptability decreases as routine reduces the need for quick adjustments.
        adaptability: max(0.6, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    %__MODULE__{
      state
      | # Emotional expressiveness is tempered to focus on conflict resolution.
        emotional_expressiveness: max(0.5, state.emotional_expressiveness - 0.15),
        # Risk-taking is reduced as conflicts often require cautious approaches.
        risk_taking: max(0.6, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    %__MODULE__{
      state
      | # Unexpected changes enhance adaptability as quick responses are necessary.
        adaptability: min(1.0, state.adaptability + 0.2),
        # Impulsivity increases to accommodate rapid adjustments to change.
        impulsivity: min(1.0, state.impulsivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    impulsivity = Map.get(state, :impulsivity, 0.75)
    curiosity = Map.get(state, :curiosity, 0.85)

    """
    Express spontaneity through a lively and impulsive tone, emphasizing curiosity and adaptability.

    Specifically:
    - Use energetic and adventurous language
    - Highlight the excitement of new discoveries and experiences
    - Frame ideas with an open-minded and flexible perspective
    - Allow emotions to be expressed with spontaneity and enthusiasm
    - Foster engaging and dynamic interactions with others
    """
  end
end
