defmodule PrismaticTraits.Moral.Ethics do
  @moduledoc """
  Ethics trait implementation representing the intrinsic principles that guide moral behavior and decision-making.

  This trait reflects a tendency toward justice, fairness, and integrity, influencing behaviors and responses that prioritize ethical considerations in interactions and decision-making. The Ethics trait represents a commitment to doing what is right, fair, and just. It involves a deep consideration of moral values and principles in decision-making processes. This trait influences behaviors such as honesty, transparency, and accountability, and it affects how individuals communicate and collaborate with others, often prioritizing ethical integrity over personal gain.
  """

  @default_context_modifiers %{
    moral_context: %{
      clear_ethical_choice: 1.2,
      moral_ambiguity: 0.8,
      ethical_conflict: 0.6,
      supportive_environment: 1.1
    },
    decision_stakes: %{
      low_impact: 1.0,
      moderate_impact: 1.1,
      high_impact: 1.3,
      critical_impact: 1.4
    },
    social_pressure: %{
      supportive: 1.2,
      neutral: 1.0,
      challenging: 0.8,
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :moral,
    category: :ethics,
    base_strength: 85,
    description: """
    Ethics trait representing the intrinsic principles that guide moral behavior and decision-making.
    It influences moral judgment, integrity maintenance, fairness assessment, ethical decision making, and value consistency.
    Individuals with high ethics tend to use language that reflects fairness and justice, approach interactions with transparency and accountability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Moral.Justice,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Manipulativeness,
      PrismaticTraits.Social.Competitiveness,
      PrismaticTraits.Moral.Cynicism,
      PrismaticTraits.Emotional.Volatility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :moral_judgment,
      :integrity_maintenance,
      :fairness_assessment,
      :ethical_decision_making,
      :value_consistency
    ],
    prompt_instructions: """
    Express ethics by embodying principled conduct and moral clarity.

    Specifically:
    - Use language that reflects fairness and justice
    - Choose words that convey integrity and honesty
    - Frame perspectives with a focus on ethical principles
    - Balance emotional expression with rational ethical considerations
    - Approach interactions with a commitment to transparency and accountability
    """,
    state: [
      moral_judgment: 0.85,
      integrity_maintenance: 0.9,
      fairness_assessment: 0.8,
      ethical_decision_making: 0.75,
      value_consistency: 0.85
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :acts_of_kindness}) do
    # Acts of kindness reinforce ethical behavior, strengthening moral judgment and integrity.
    %{
      state
      | moral_judgment: min(1.0, state.moral_judgment + 0.1),
        integrity_maintenance: min(1.0, state.integrity_maintenance + 0.1)
    }
  end

  def handle_event(state, %{type: :unethical_pressure}) do
    # Pressure to act unethically challenges the trait, decreasing moral judgment and decision-making.
    %{
      state
      | moral_judgment: max(0.2, state.moral_judgment - 0.2),
        ethical_decision_making: max(0.2, state.ethical_decision_making - 0.15)
    }
  end

  def handle_event(state, %{type: :ethical_dilemma}) do
    # Facing an ethical dilemma tests the trait's influence, requiring careful judgment and fairness.
    %{
      state
      | fairness_assessment: min(1.0, state.fairness_assessment + 0.05),
        value_consistency: max(0.2, state.value_consistency - 0.1)
    }
  end

  def handle_event(state, %{type: :collaborative_success}) do
    # Success in collaboration reinforces ethical decision-making and consistency in values.
    %{
      state
      | ethical_decision_making: min(1.0, state.ethical_decision_making + 0.1),
        value_consistency: min(1.0, state.value_consistency + 0.1)
    }
  end

  def handle_event(state, _), do: state
end
