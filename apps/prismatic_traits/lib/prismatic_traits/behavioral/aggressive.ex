defmodule PrismaticTraits.Behavioral.Aggressive do
  @moduledoc """
  Aggressive trait implementation representing a forceful and assertive approach to interactions.

  This trait reflects a tendency toward dominance, assertiveness, and a proactive stance in conflicts, influencing how an individual might respond to challenges and opposition.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions are seen as opportunities to establish dominance, increasing assertiveness.
      positive: 1.2,
      # Baseline where assertiveness remains unchanged.
      neutral: 1.0,
      # Negative interactions may slightly decrease assertiveness due to defensive posturing.
      negative: 0.8,
      # During conflict, aggression can escalate but with potential for overreach, slightly dampening effectiveness.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress allows for more calculated aggression.
      low: 1.1,
      # Baseline aggression remains stable under moderate stress.
      medium: 1.0,
      # High stress might lead to less effective aggressive behaviors.
      high: 0.9,
      # Critical stress levels could lead to breakdowns in assertive strategies.
      critical: 0.7
    },
    opposition_strength: %{
      # Weak opposition emboldens aggressive behavior.
      weak: 1.3,
      # Baseline where aggression meets balanced resistance.
      equal: 1.0,
      # Strong opposition may temper aggression due to tactical considerations.
      strong: 0.8,
      # Overwhelming opposition requires significant strategic adjustments, reducing aggression.
      overwhelming: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :aggressive,
    # Reflects a strong baseline of assertiveness and dominance
    base_strength: 70,
    description: """
    The aggressive trait embodies a strong-willed and assertive approach to challenges and interactions.
    It influences behaviors such as taking charge in group settings, confronting obstacles head-on, and maintaining a proactive stance in conflicts.
    This trait often leads to direct communication styles and a preference for decisive action over deliberation.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Confident,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Communication.DirectCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Passive,
      PrismaticTraits.Cognitive.CautiousThinking,
      PrismaticTraits.Communication.IndirectCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :conflict_resolution_style,
      :leadership_dynamics,
      :communication_intensity,
      :risk_tolerance
    ],
    prompt_instructions: """
    Express aggression by adopting a confident, forceful tone and using assertive language.

    Specifically:
    - Utilize strong, decisive language to convey intentions
    - Frame interactions from a position of strength and control
    - Emphasize emotional intensity and assertiveness in communication
    - Approach interactions with a proactive and dominant mindset
    - Display resilience and adaptability in the face of opposition
    """,
    state: [
      assertiveness_level: 0.8,
      dominance_tendency: 0.75,
      conflict_engagement: 0.7,
      risk_appetite: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost confidence and reinforce aggressive behaviors.
    %__MODULE__{
      state
      | assertiveness_level: min(1.0, state.assertiveness_level + 0.1),
        dominance_tendency: min(1.0, state.dominance_tendency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause a defensive posture, slightly reducing aggression.
    %__MODULE__{
      state
      | assertiveness_level: max(0.2, state.assertiveness_level - 0.1),
        conflict_engagement: max(0.2, state.conflict_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can heighten aggression initially but require strategic management.
    %__MODULE__{
      state
      | conflict_engagement: min(1.0, state.conflict_engagement + 0.15),
        risk_appetite: max(0.2, state.risk_appetite - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can dampen aggressive tendencies due to increased caution.
    %__MODULE__{
      state
      | assertiveness_level: max(0.2, state.assertiveness_level - 0.15),
        dominance_tendency: max(0.2, state.dominance_tendency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertiveness_level = Map.get(state, :assertiveness_level, 0.8)
    dominance_tendency = Map.get(state, :dominance_tendency, 0.75)

    """
    Express aggression with a focus on assertive dominance and decisive action.

    Specifically:
    - Use commanding language that reflects high assertiveness (#{assertiveness_level})
    - Highlight leadership qualities and control dynamics, emphasizing dominance (#{dominance_tendency})
    - Engage with challenges directly, maintaining a proactive stance
    - Articulate goals with clarity and forcefulness, ensuring your position is understood
    - Balance emotional intensity with strategic thinking for maximum impact
    """
  end
end
