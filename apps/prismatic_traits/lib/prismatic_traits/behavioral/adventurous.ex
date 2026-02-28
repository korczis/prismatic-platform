defmodule PrismaticTraits.Behavioral.Adventurous do
  @moduledoc """
  Adventurous trait implementation representing a strong inclination towards exploration and novelty-seeking behavior.

  This trait reflects a tendency toward curiosity, risk-taking, and openness to new experiences and influences behaviors such as decision-making in uncertain environments and enthusiasm for trying unfamiliar activities. The adventurous trait embodies a zest for exploration and a willingness to embrace uncertainty and novelty. Individuals with this trait are often driven to seek out new experiences and are comfortable with taking calculated risks to achieve their goals. This trait influences behaviors such as spontaneous decision-making, a preference for dynamic environments, and a tendency to challenge conventional boundaries.
  """

  @default_context_modifiers %{
    environment_type: %{
      familiar: 0.8,
      new: 1.4,
      challenging: 1.3,
      safe: 0.9
    },
    decision_context: %{
      routine: 0.7,
      spontaneous: 1.3,
      calculated_risk: 1.2,
      high_risk: 0.9
    },
    social_setting: %{
      solo: 1.1,
      small_group: 1.2,
      large_group: 0.9,
      public: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :adventurous,
    base_strength: 80,
    description: """
    Adventurous trait representing a strong inclination towards exploration and novelty-seeking behavior.
    It influences risk assessment, novelty seeking, decision making, explorative behavior, open mindedness, and spontaneity.
    Individuals with high adventurousness tend to use enthusiastic and bold language, approach situations with openness and willingness to adapt.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Behavioral.Sociable
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Behavioral.Cautious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :novelty_seeking,
      :decision_making,
      :explorative_behavior,
      :open_mindedness,
      :spontaneity
    ],
    prompt_instructions: """
    Emphasize the adventurous nature by displaying a keen interest in novel ideas and experiences.

    Specifically:
    - Use enthusiastic and bold language
    - Choose words that evoke curiosity and exploration
    - Frame perspectives as opportunities for growth and discovery
    - Express emotions with a sense of excitement and wonder
    - Approach interactions with openness and willingness to adapt
    """,
    state: [
      risk_assessment: 0.8,
      novelty_seeking: 0.9,
      decision_making: 0.75,
      explorative_behavior: 0.85,
      spontaneity: 0.7
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :new_experience}) do
    # New experiences stimulate adventurous traits, enhancing curiosity and exploration.
    %{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.2),
        explorative_behavior: min(1.0, state.explorative_behavior + 0.15)
    }
  end

  def handle_event(state, %{type: :routine_activity}) do
    # Routine activities might decrease adventurous behaviors, reducing the novelty and exploration drive.
    %{
      state
      | novelty_seeking: max(0.5, state.novelty_seeking - 0.1),
        spontaneity: max(0.5, state.spontaneity - 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations can suppress adventurous traits as individuals may adopt a more cautious approach.
    %{
      state
      | risk_assessment: max(0.6, state.risk_assessment - 0.15),
        decision_making: max(0.7, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance adventurous traits by fostering a safe space for risk-taking.
    %{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.1),
        explorative_behavior: min(1.0, state.explorative_behavior + 0.1)
    }
  end

  def handle_event(state, _), do: state
end
