defmodule PrismaticTraits.Emotional.Fearless do
  @moduledoc """
  Fearless trait implementation representing an innate courage and absence of fear.

  This trait reflects a tendency toward boldness, risk-taking, and influences decision-making and social interactions. Fearless individuals are not easily deterred by perceived dangers or challenges and often act with a sense of assurance in uncertain situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the confidence and assertiveness of a fearless individual, enhancing their natural tendencies.
      positive: 1.3,
      # Neutral interactions maintain the standard level of fearlessness, with no external influence.
      neutral: 1.0,
      # Negative interactions may slightly temper fearlessness, causing brief reconsideration before action.
      negative: 0.9,
      # During conflict, fearlessness can manifest as aggression or assertiveness, but may also lead to rash decisions.
      conflict: 0.8
    },
    environment_stability: %{
      # In stable environments, fearlessness is expressed through calculated risks and strategic decisions.
      stable: 1.1,
      # Unstable environments heighten the fearless trait as individuals are driven to navigate chaos with vigor.
      unstable: 1.2,
      # Dangerous environments amplify fearlessness, bringing out the instinctual bravado in individuals.
      dangerous: 1.4,
      # Safe environments maintain a baseline of fearlessness, without external stressors influencing behavior.
      safe: 1.0
    },
    task_nature: %{
      # Routine tasks may dull the fearless trait, as the lack of challenge reduces the need for boldness.
      routine: 0.9,
      # Challenging tasks invigorate the fearless trait, encouraging individuals to push boundaries.
      challenging: 1.3,
      # Risky tasks are the perfect arena for fearlessness, as individuals thrive on high stakes and uncertainty.
      risky: 1.5,
      # Mundane tasks can suppress fearlessness, as there is little to engage the trait's natural inclinations.
      mundane: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :fearless,
    base_strength: 75,
    description: """
    The Fearless trait embodies a robust sense of courage and a readiness to face challenges head-on. 
    Individuals with this trait are often seen taking risks and exuding confidence in social and professional settings. 
    This trait influences spontaneous decision-making, proactive communication styles, and a proclivity for leadership roles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Cognitive.CautiousThinking,
      PrismaticTraits.Social.Retiring
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_management,
      :decision_making,
      :social_dominance,
      :stress_tolerance,
      :initiative
    ],
    prompt_instructions: """
    Express the fearless trait by demonstrating bold and decisive actions.

    Specifically:
    - Use assertive and confident language
    - Favor direct and impactful word choices
    - Frame situations as opportunities rather than threats
    - Emphasize positive emotional expression, such as excitement and enthusiasm
    - Approach interactions with a proactive and engaging demeanor
    """,
    state: [
      risk_management: 0.8,
      decision_making: 0.85,
      social_dominance: 0.9,
      stress_tolerance: 0.75,
      initiative: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_challenge}) do
    # When faced with a challenge, the fearless trait is invigorated, enhancing both initiative and decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        initiative: min(1.0, state.initiative + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_failure}) do
    # Experiencing failure can temporarily dampen aspects of the fearless trait, such as social dominance and stress tolerance.
    %__MODULE__{
      state
      | social_dominance: max(0.2, state.social_dominance - 0.2),
        stress_tolerance: max(0.2, state.stress_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_praise}) do
    # Receiving praise boosts confidence and reinforces the fearless trait, affecting risk management and social dominance.
    %__MODULE__{
      state
      | risk_management: min(1.0, state.risk_management + 0.1),
        social_dominance: min(1.0, state.social_dominance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_with_risk}) do
    # When presented with a risk, fearlessness is sparked, improving decision-making and initiative.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    social_dominance = Map.get(state, :social_dominance, 0.9)
    _risk_management = Map.get(state, :risk_management, 0.8)
    _stress_tolerance = Map.get(state, :stress_tolerance, 0.75)
    _initiative = Map.get(state, :initiative, 0.8)

    """
    Express fearlessness by emphasizing confidence and assertiveness.

    Specifically:
    - Make decisions swiftly and with conviction, highlighting your strong decision-making abilities
    - Lead conversations with a commanding tone, reflecting your social dominance
    - Portray a fearless attitude by focusing on solutions and possibilities
    - Use language that conveys certainty and courage
    """
  end
end
