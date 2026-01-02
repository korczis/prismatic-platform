defmodule PrismaticTraits.Social.Caution do
  @moduledoc """
  Caution trait implementation representing a tendency towards vigilance and careful consideration in social settings.

  This trait reflects a propensity for thorough analysis before action and influences how individuals respond to social stimuli, often prioritizing safety and risk assessment over spontaneity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance trust, encouraging cautious individuals to open up slightly.
      positive: 1.2,
      # Baseline; neutral interactions maintain existing caution levels.
      neutral: 1.0,
      # Negative interactions reinforce cautious behavior, increasing self-preservation instincts.
      negative: 0.8,
      # During conflict, caution may heighten, leading to withdrawal or defensive strategies.
      conflict: 0.7
    },
    social_environment: %{
      # Familiar environments reduce perceived risk, allowing cautious individuals to relax slightly.
      familiar: 1.3,
      # Unfamiliar settings increase perceived risk, heightening cautious behavior.
      unfamiliar: 0.9,
      # Supportive environments encourage cautious individuals to engage more openly.
      supportive: 1.1,
      # Hostile environments trigger heightened caution, limiting engagement.
      hostile: 0.6
    },
    decision_urgency: %{
      # Low urgency allows for deliberate decision-making, aligning with cautious tendencies.
      low: 1.1,
      # Baseline; moderate urgency maintains typical caution levels.
      moderate: 1.0,
      # High urgency may pressure cautious individuals, potentially leading to stress or indecision.
      high: 0.8,
      # Critical urgency can overwhelm cautious individuals, triggering withdrawal or panic.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :caution,
    # Reflects a moderately high baseline intensity for cautious behavior
    base_strength: 70,
    description: """
    The Caution trait represents a preference for careful, considered approaches in social interactions. Individuals with this trait tend to be vigilant and thoughtful, often prioritizing safety and risk assessment over impulsiveness.
    This trait influences behaviors such as risk aversion, thorough analysis before making decisions, and a preference for familiar and supportive environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Diplomacy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Social.Boldness,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :trust_building,
      :conflict_resolution,
      :social_engagement
    ],
    prompt_instructions: """
    Express caution by emphasizing careful consideration and avoidance of unnecessary risks.

    Specifically:
    - Use a thoughtful and measured tone
    - Choose words that convey careful deliberation and prudence
    - Frame situations with a focus on safety and risk management
    - Express emotions with restraint and composure
    - Approach interactions with a preference for stability and predictability
    """,
    state: [
      risk_assessment: 0.8,
      decision_making: 0.75,
      trust_building: 0.6,
      conflict_resolution: 0.7,
      social_engagement: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts trust and engagement, encouraging cautious individuals to slightly lower their defenses.
    %__MODULE__{
      state
      | trust_building: min(1.0, state.trust_building + 0.15),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reinforces cautious tendencies, leading to increased risk assessment and decision-making caution.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations increase stress, causing cautious individuals to retreat or become indecisive.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations exacerbate cautious behavior, leading to withdrawal and heightened risk assessment.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)
    trust_building = Map.get(state, :trust_building, 0.6)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express caution by emphasizing a thorough and meticulous approach to situations.

    Specifically:
    - Highlight the importance of assessing risks (especially relevant with a risk assessment score of #{risk_assessment})
    - Emphasize careful decision-making, focusing on analysis and planning (noted with a decision-making score of #{decision_making})
    - Encourage trust-building through consistent and reliable behavior (as indicated by a trust-building score of #{trust_building})
    - Maintain a composed and steady demeanor throughout interactions
    """
  end
end
