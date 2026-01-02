defmodule PrismaticTraits.Behavioral.Aggressiveness do
  @moduledoc """
  Aggressiveness trait implementation representing a heightened readiness to engage in assertive and sometimes confrontational behaviors.

  This trait reflects a tendency toward decisive action, assertive communication, and influences responses in competitive or high-stakes environments.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, aggressiveness may enhance assertiveness and confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, aggressiveness can lead to defensive or confrontational responses.
      negative: 0.8,
      # During conflict, aggressiveness may manifest as heightened confrontation or dominance.
      conflict: 0.7
    },
    stress_level: %{
      # Baseline
      low: 1.0,
      # Moderate stress may lead to increased assertiveness as a coping mechanism.
      moderate: 1.1,
      # High stress often amplifies aggressive tendencies to seize control.
      high: 1.3,
      # Critical stress may trigger aggressive outbursts or forceful action.
      critical: 1.5
    },
    social_setting: %{
      # In competitive settings, aggressiveness is often heightened to outdo others.
      competitive: 1.4,
      # In cooperative settings, aggressiveness might be tempered slightly to maintain harmony.
      cooperative: 0.9,
      # Baseline when alone, as external influences are minimal.
      solitary: 1.0,
      # In public, aggressiveness can be more pronounced due to social pressures.
      public: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :aggressiveness,
    base_strength: 70,
    description: """
    Aggressiveness is characterized by a proactive stance and a readiness to assert one's position forcefully. 
    It influences behaviors such as competitive drive, assertive communication, and a preference for decisive action.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Determination,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :communication_style,
      :risk_taking,
      :social_dynamics
    ],
    prompt_instructions: """
    Express aggressiveness with assertiveness and clarity in communication.

    Specifically:
    - Use direct and confident language
    - Prioritize action-oriented and outcome-focused perspectives
    - Display intense emotional expression without aggression
    - Approach interactions with a goal-driven mindset
    """,
    state: [
      decisiveness: 0.8,
      assertiveness: 0.85,
      competitiveness: 0.9,
      conflict_inclination: 0.75,
      emotional_intensity: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :competition_won}) do
    # Winning a competition boosts assertiveness and confidence, reinforcing aggressive tendencies.
    %__MODULE__{
      state
      | decisiveness: min(1.0, state.decisiveness + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.15),
        competitiveness: min(1.0, state.competitiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolved}) do
    # Resolving a conflict can moderate aggressive tendencies, as resolution brings balance.
    %__MODULE__{
      state
      | conflict_inclination: max(0.5, state.conflict_inclination - 0.2),
        emotional_intensity: max(0.5, state.emotional_intensity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increased}) do
    # Increased stress elevates emotional intensity and aggressive responses.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.2),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # Collaboration in a team setting can reduce competitiveness and aggressive stance.
    %__MODULE__{
      state
      | competitiveness: max(0.6, state.competitiveness - 0.2),
        decisiveness: max(0.7, state.decisiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decisiveness = Map.get(state, :decisiveness, 0.8)
    assertiveness = Map.get(state, :assertiveness, 0.85)
    _competitiveness = Map.get(state, :competitiveness, 0.9)
    _conflict_inclination = Map.get(state, :conflict_inclination, 0.75)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.7)

    """
    Express aggressiveness by channeling assertiveness and decisiveness in interactions.

    Specifically:
    - Communicate with direct and confident language
    - Emphasize action and results in discussions
    - Allow for intense emotional expressions that drive the point home
    - Maintain a goal-oriented focus in all dealings
    """
  end
end
