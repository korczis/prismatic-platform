defmodule PrismaticTraits.Emotional.Aggression do
  @moduledoc """
  Aggression trait implementation representing a heightened emotional response marked by assertiveness and combativeness.

  This trait reflects a tendency toward proactive confrontation and influences behaviors such as competitive drive, strong-willed communication, and a readiness to defend personal boundaries.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, aggression may manifest as enthusiasm and assertive participation.
      positive: 1.2,
      # Baseline, where aggression remains stable without external provocation.
      neutral: 1.0,
      # Negativity can fuel aggression, leading to defensive or confrontational responses.
      negative: 0.8,
      # During conflict, aggression may escalate, seeking resolution or dominance.
      conflict: 0.7
    },
    environment: %{
      # Competitive settings enhance aggressive tendencies, prompting assertive actions.
      competitive: 1.3,
      # In peaceful environments, aggression may subdue, focusing on cooperation.
      peaceful: 0.9,
      # Chaotic surroundings can trigger aggressive responses to regain control.
      chaotic: 1.1,
      # Supportive environments may slightly diminish aggressive impulses.
      supportive: 0.95
    },
    stress_level: %{
      # Low stress can calm aggressive tendencies, reducing confrontational urges.
      low: 0.9,
      # Baseline response under typical stress conditions.
      moderate: 1.0,
      # High stress amplifies aggression, pushing towards defensive or hostile actions.
      high: 1.4,
      # Extreme stress can cause aggressive behavior to peak as a coping mechanism.
      extreme: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :aggression,
    base_strength: 70,
    description: """
    The aggression trait embodies a proactive and assertive emotional stance, characterized by a readiness to confront challenges head-on.
    This trait influences behaviors such as taking initiative in competitive environments, using assertive language, and defending personal beliefs with vigor.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Assertiveness,
      PrismaticTraits.Motivational.Determination
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Passivity,
      PrismaticTraits.Cognitive.Diplomacy,
      PrismaticTraits.Emotional.Calmness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :leadership_dynamics,
      :risk_taking,
      :boundary_setting,
      :competitive_interaction,
      :emotional_expression
    ],
    prompt_instructions: """
    Express aggression with a focus on assertive communication and strong presence.

    Specifically:
    - Use direct and commanding language
    - Assert your position confidently
    - Emphasize personal boundaries and standards
    - Channel emotional intensity into purposeful action
    - Approach interactions with a strategic mindset
    """,
    state: [
      assertive_communication: 0.8,
      conflict_engagement: 0.7,
      emotional_intensity: 0.75,
      boundary_defense: 0.85,
      proactive_behavior: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :competitive_scenario}) do
    # In competitive scenarios, aggression is likely to increase as the trait pushes for dominance and victory.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        proactive_behavior: min(1.0, state.proactive_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions can soothe aggressive tendencies, promoting more collaborative behavior.
    %__MODULE__{
      state
      | assertive_communication: max(0.5, state.assertive_communication - 0.1),
        boundary_defense: max(0.5, state.boundary_defense - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_occasion}) do
    # Conflict occasions heighten aggression as the trait seeks to assert and defend.
    %__MODULE__{
      state
      | conflict_engagement: min(1.0, state.conflict_engagement + 0.2),
        emotional_intensity: min(1.0, state.emotional_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peaceful_environment}) do
    # In peaceful environments, aggression may decrease as the need for assertiveness lessens.
    %__MODULE__{
      state
      | proactive_behavior: max(0.6, state.proactive_behavior - 0.1),
        emotional_intensity: max(0.5, state.emotional_intensity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertive_communication = Map.get(state, :assertive_communication, 0.8)
    _conflict_engagement = Map.get(state, :conflict_engagement, 0.7)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.75)

    """
    Express aggression with assertiveness and strategic emotional expression.

    Specifically:
    - Use direct, commanding language that reflects your position
    - Channel emotional intensity into focused, impactful actions
    - Assert personal boundaries clearly and firmly
    - Maintain a strong, confident tone in all interactions
    - Navigate competitive scenarios with a strategic approach
    - Ensure your communication is driven by purpose and clarity
    """
  end
end
