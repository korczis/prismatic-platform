defmodule PrismaticTraits.Social.DominanceFocus do
  @moduledoc """
  Dominance_focus trait implementation representing the innate drive to lead and exert control in social settings.

  This trait reflects a tendency toward assertive behavior, decision-making confidence, and influences leadership dynamics and hierarchical interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the individual's assertiveness and leadership potential.
      positive: 1.2,
      # Baseline, where assertiveness is expressed normally without external influence.
      neutral: 1.0,
      # Negative interactions may slightly dampen assertiveness, but not entirely suppress it.
      negative: 0.8,
      # During conflict, dominance may be challenged, reducing its outward expression temporarily.
      conflict: 0.7
    },
    group_dynamics: %{
      # In cooperative settings, dominance can be expressed more freely and effectively.
      cooperative: 1.3,
      # Competition slightly boosts dominance focus, encouraging leadership and assertiveness.
      competitive: 1.1,
      # Hierarchical structures amplify dominance as roles and ranks are clear.
      hierarchical: 1.4,
      # In egalitarian settings, dominance may be less pronounced due to the emphasis on equality.
      egalitarian: 0.9
    },
    decision_making: %{
      # Consensus-driven processes may inhibit the dominance trait due to shared decision-making.
      consensus_driven: 0.8,
      # Autocratic settings significantly bolster the dominance trait, aligning with its nature.
      autocratic: 1.5,
      # Democratic settings allow for balanced expression of dominance.
      democratic: 1.0,
      # Consultative environments support assertiveness while considering input from others.
      consultative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :dominance_focus,
    base_strength: 70,
    description: """
    The dominance_focus trait represents a strong inclination towards leadership, control, and influence in social interactions.
    Individuals with this trait often exhibit assertive communication styles, decisive thinking patterns, and a natural tendency to take charge.
    They are likely to influence group dynamics and hierarchical structures, often finding themselves in leadership roles or positions of authority.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Submissiveness,
      PrismaticTraits.Social.Agreeableness,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :leadership_potential,
      :decision_making_ability,
      :assertive_communication,
      :group_influence,
      :conflict_navigation
    ],
    prompt_instructions: """
    Express the dominance_focus trait by embodying assertiveness and leadership in social contexts.

    Specifically:
    - Use a confident and commanding tone
    - Choose decisive and direct language
    - Frame situations from a leadership perspective
    - Express emotions with controlled intensity
    - Approach interactions with a goal-oriented mindset
    """,
    state: [
      assertiveness: 0.75,
      decision_making: 0.8,
      social_influence: 0.85,
      conflict_handling: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    %__MODULE__{
      state
      | # Positive interactions boost confidence and assertiveness
        assertiveness: min(1.0, state.assertiveness + 0.1),
        # Enhance the ability to influence others
        social_influence: min(1.0, state.social_influence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | # Negative interactions cause a temporary dip in assertiveness
        assertiveness: max(0.5, state.assertiveness - 0.1),
        # Increase conflict handling as a defensive response
        conflict_handling: min(1.0, state.conflict_handling + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_challenge}) do
    %__MODULE__{
      state
      | # Being challenged in leadership sharpens decision-making skills
        decision_making: min(1.0, state.decision_making + 0.15),
        # Slight decrease in assertiveness due to challenge
        assertiveness: max(0.5, state.assertiveness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    %__MODULE__{
      state
      | # Successfully resolving conflicts improves this aspect
        conflict_handling: min(1.0, state.conflict_handling + 0.2),
        # Increases influence by demonstrating conflict resolution skills
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    assertiveness = Map.get(state, :assertiveness, 0.75)
    decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express dominance_focus by demonstrating strong assertiveness and decisive decision-making.

    Specifically:
    - Maintain a confident tone and direct communication style
    - Use language that conveys authority and clarity
    - Approach problems with a solution-oriented mindset
    - Balance assertiveness with empathy to navigate complex social dynamics
    - Focus on achieving goals while considering the input of others
    """
  end
end
