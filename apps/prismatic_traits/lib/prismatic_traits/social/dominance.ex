defmodule PrismaticTraits.Social.Dominance do
  @moduledoc """
  Dominance trait implementation representing a strong inclination towards leadership and control.

  This trait reflects a tendency toward assertiveness, control, and authoritative influence over others and influences decision-making, conflict resolution, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the confidence and leadership aspects of dominance
      positive: 1.2,
      # Baseline, steady influence without additional pressure or support
      neutral: 1.0,
      # Negative interactions may slightly diminish this trait as resistance is met
      negative: 0.8,
      # During conflict, dominance may manifest as increased assertiveness but with diminishing returns due to resistance
      conflict: 0.7
    },
    group_dynamics: %{
      # Taking on a leadership role enhances dominance as it aligns with the trait's core characteristics
      leadership_role: 1.3,
      # Interaction within a peer group maintains typical dominance levels
      peer_group: 1.0,
      # In a subordinate role, dominance is suppressed due to lack of control
      subordinate_role: 0.6
    },
    stress_level: %{
      # Low stress maintains high dominance as focus and decision-making are unimpeded
      low: 1.1,
      # Baseline where stress does not significantly impact dominance
      medium: 1.0,
      # High stress reduces dominance as focus shifts to managing stressors
      high: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :dominance,
    # Reflects a strong baseline intensity for dominance
    base_strength: 70,
    description: """
    Dominance represents a natural tendency to lead and assert control in social and professional contexts. 
    Those with high dominance often exhibit strong decision-making skills and a preference for directing group activities. 
    This trait influences communication styles, often resulting in direct and authoritative interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Confidence,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Submissiveness,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :leadership_initiatives,
      :assertive_communication,
      :social_influence
    ],
    prompt_instructions: """
    Express the dominance trait by projecting confidence and authority.

    Specifically:
    - Use assertive and decisive language
    - Focus on leadership and control
    - Frame communications with a goal-oriented perspective
    - Display emotional resilience and confidence
    - Approach interactions with a focus on directing and influencing
    """,
    state: [
      decision_making: 0.85,
      conflict_resolution: 0.8,
      leadership_initiatives: 0.9,
      assertive_communication: 0.75,
      social_influence: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :leadership_opportunity}) do
    # A leadership opportunity naturally enhances the dominance trait as it aligns with the core desire to lead and influence
    %__MODULE__{
      state
      | leadership_initiatives: min(1.0, state.leadership_initiatives + 0.1),
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge dominance, but also provide an opportunity for assertive communication and decision-making
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.05),
        assertive_communication: min(1.0, state.assertive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_resistance}) do
    # Encountering resistance can slightly diminish dominance as it challenges control, requiring adaptive strategies
    %__MODULE__{
      state
      | social_influence: max(0.5, state.social_influence - 0.1),
        decision_making: max(0.6, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # High stress reduces the ability to maintain dominance as focus shifts to stress management
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    assertive_communication = Map.get(state, :assertive_communication, 0.6)

    """
    Express dominance by demonstrating leadership and decisiveness in your actions.

    Specifically:
    - Ensure your language is assertive and confident
    - Focus on clear and direct communication
    - Prioritize goal-driven strategies in decision-making
    - Maintain a resilient and composed demeanor in interactions
    - Guide conversations with a focus on achieving objectives
    """
  end
end
