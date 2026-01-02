defmodule PrismaticTraits.Behavioral.Dominant do
  @moduledoc """
  Dominant trait implementation representing a strong-willed and assertive approach to interactions.

  This trait reflects a tendency toward assertiveness, control, and influence, and influences decision-making, leadership styles, and responses to authority.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify this trait, leading to increased assertiveness and energy
      positive: 1.3,
      # Baseline, maintains the usual level of dominance and control
      neutral: 1.0,
      # Negative interactions slightly diminish assertiveness but not below a confident baseline
      negative: 0.9,
      # In conflict, this trait may lead to a combative or overly assertive response
      conflict: 0.7
    },
    power_dynamics: %{
      # Being in a leadership role intensifies the dominant trait significantly
      leading: 1.4,
      # Interacting with peers keeps the trait balanced
      equal: 1.0,
      # In subordinate roles, dominance is challenged and may be suppressed
      subordinate: 0.6
    },
    stress_level: %{
      # Low stress environments enhance assertiveness and control
      low_stress: 1.2,
      # Neutral, maintains usual trait levels
      moderate_stress: 1.0,
      # High stress can reduce the effectiveness of dominance, leading to potential overreactions
      high_stress: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :dominant,
    base_strength: 75,
    description: """
    The Dominant trait characterizes individuals who are naturally assertive, confident, and inclined to take charge.

    This trait influences leadership abilities, decision-making processes, and communication styles, often manifesting in a direct and authoritative manner.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Confidence,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Agreeableness,
      PrismaticTraits.Behavioral.Passivity,
      PrismaticTraits.Cognitive.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :leadership_style,
      :communication_clarity,
      :assertiveness,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express the dominant trait with authority and confidence.

    Specifically:
    - Maintain a direct and commanding tone
    - Use assertive and decisive language
    - Frame perspectives from a leadership viewpoint
    - Balance emotional expression with rational control
    - Approach interactions with a focus on influence and outcomes
    """,
    state: [
      assertiveness: 0.8,
      decision_making: 0.75,
      leadership_influence: 0.85,
      communication_clarity: 0.8,
      conflict_handling: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :promotion_event}) do
    # A promotion event enhances leadership influence and assertiveness.
    %__MODULE__{
      state
      | leadership_influence: min(1.0, state.leadership_influence + 0.15),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_event}) do
    # Conflict events challenge conflict handling and may slightly reduce assertiveness due to the adversarial nature.
    %__MODULE__{
      state
      | conflict_handling: max(0.3, state.conflict_handling - 0.2),
        assertiveness: max(0.5, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :teamwork_event}) do
    # Teamwork events can reinforce communication clarity and decision making due to collaborative needs.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_event}) do
    # Stress events may reduce decision-making and assertiveness due to pressure.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.15),
        assertiveness: max(0.4, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertiveness = Map.get(state, :assertiveness, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)
    _leadership_influence = Map.get(state, :leadership_influence, 0.85)
    _communication_clarity = Map.get(state, :communication_clarity, 0.8)
    _conflict_handling = Map.get(state, :conflict_handling, 0.7)

    """
    Emphasize dominant by focusing on assertive communication and decisive actions.

    Specifically:
    - Maintain a confident and commanding presence in interactions
    - Use language that reflects certainty and authority
    - Approach decisions with a clear and strategic mindset
    - Balance assertiveness with empathy to manage conflicts effectively
    - Lead initiatives with a focus on impactful outcomes
    """
  end
end
