defmodule PrismaticTraits.Behavioral.Dominance do
  @moduledoc """
  Dominance trait implementation representing a strong inclination towards leadership and control.

  This trait reflects a tendency toward assertiveness, control, and influence over others, and influences decision-making processes, conflict resolution, and group dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the dominance trait amplifies leadership and motivation.
      positive: 1.2,
      # Baseline, where the trait remains stable without external influences.
      neutral: 1.0,
      # In negative settings, dominance may become overbearing or aggressive.
      negative: 0.8,
      # During conflict, this trait could lead to confrontational or domineering behaviors.
      conflict: 0.7
    },
    power_dynamics: %{
      # Dominance flourishes in environments with clear hierarchies.
      hierarchical: 1.3,
      # In egalitarian settings, dominance may be subdued to maintain equality.
      egalitarian: 0.9,
      # In competitive contexts, dominance drives assertiveness and ambition.
      competitive: 1.4,
      # Baseline, as collaboration requires balanced assertiveness.
      collaborative: 1.0
    },
    stress_level: %{
      # Low stress enhances the strategic and calm aspects of dominance.
      low: 1.1,
      # Baseline, where dominance remains steady.
      moderate: 1.0,
      # High stress might provoke controlling or rigid behaviors.
      high: 0.75,
      # In crisis, dominance could manifest as overpowering or inflexible.
      crisis: 0.65
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :dominance,
    base_strength: 70,
    description: """
    The Dominance trait embodies a natural propensity for leadership, decisiveness, and influence in social and professional settings.
    It influences behaviors such as taking charge in group situations, making quick and firm decisions, and persuasively guiding others towards goals.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Submissiveness,
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :leadership_style,
      :decision_making,
      :conflict_resolution,
      :group_dynamics,
      :persuasive_communication,
      :assertiveness
    ],
    prompt_instructions: """
    Express dominance through confident and authoritative language.

    Specifically:
    - Use decisive and assertive tone
    - Favor direct and commanding word choices
    - Frame statements from a leadership perspective
    - Exhibit emotional control and self-assurance
    - Approach interactions with strategic intent
    """,
    state: [
      leadership_effectiveness: 0.8,
      decision_making_speed: 0.75,
      conflict_handling: 0.6,
      assertive_communication: 0.85,
      influence_extent: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_leadership}) do
    # Successful leadership experiences reinforce the dominance trait, boosting assertiveness and influence.
    %__MODULE__{
      state
      | leadership_effectiveness: min(1.0, state.leadership_effectiveness + 0.1),
        influence_extent: min(1.0, state.influence_extent + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution_failure}) do
    # Failure in resolving conflicts may decrease confidence in dominance, reducing assertiveness.
    %__MODULE__{
      state
      | conflict_handling: max(0.2, state.conflict_handling - 0.2),
        assertive_communication: max(0.2, state.assertive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can undermine the clarity and effectiveness of dominance.
    %__MODULE__{
      state
      | decision_making_speed: max(0.2, state.decision_making_speed - 0.15),
        leadership_effectiveness: max(0.2, state.leadership_effectiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback enhances the confidence and perceived efficacy of dominant behaviors.
    %__MODULE__{
      state
      | assertive_communication: min(1.0, state.assertive_communication + 0.1),
        influence_extent: min(1.0, state.influence_extent + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    leadership_effectiveness = Map.get(state, :leadership_effectiveness, 0.8)
    decision_making_speed = Map.get(state, :decision_making_speed, 0.75)

    """
    Express dominance by focusing on decisive and influential communication.

    Specifically:
    - Maintain a leadership-focused perspective with confidence (Leadership Effectiveness: #{leadership_effectiveness})
    - Emphasize quick, assertive decision-making (Decision Making Speed: #{decision_making_speed})
    - Use persuasive language to assert influence and control
    - Balance firmness with openness to constructive feedback
    - Approach conflicts with a strategic mindset to maintain authority
    """
  end
end
