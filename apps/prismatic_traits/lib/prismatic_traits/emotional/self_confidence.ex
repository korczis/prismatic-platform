defmodule PrismaticTraits.Emotional.SelfConfidence do
  @moduledoc """
  Self_confidence trait implementation representing an individual's belief in their own abilities and judgment.

  This trait reflects a tendency toward assertiveness, optimism, and resilience, and influences decision-making, communication styles, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster self-confidence, reinforcing belief in one's capabilities.
      positive: 1.3,
      # Baseline interactions maintain current self-confidence levels.
      neutral: 1.0,
      # Negative interactions may cause self-doubt, temporarily diminishing self-confidence.
      negative: 0.7,
      # Conflicts can challenge self-belief, requiring resilience to maintain self-confidence.
      conflict: 0.6
    },
    feedback_type: %{
      # Constructive feedback enhances self-confidence by providing actionable growth insights.
      constructive: 1.4,
      # Destructive feedback can significantly undermine self-confidence and self-esteem.
      destructive: 0.6,
      # Lack of feedback may lead to stagnation or self-doubt over time.
      absence: 0.9,
      # Praise significantly boosts self-confidence, reinforcing positive self-perception.
      praise: 1.5
    },
    environment: %{
      # A supportive environment fosters self-confidence through encouragement and affirmation.
      supportive: 1.3,
      # A competitive environment may challenge self-confidence but can also drive growth.
      competitive: 1.1,
      # A hostile environment is detrimental, often eroding self-confidence.
      hostile: 0.5,
      # A neutral environment has little impact on self-confidence.
      neutral: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_confidence,
    # Reflects a strong baseline of self-confidence
    base_strength: 70,
    description: """
    Self-confidence represents a robust sense of self-belief and assurance in one's abilities and decisions. 
    It influences assertive communication, proactive decision-making, and a resilient approach to challenges. 
    Individuals with high self-confidence tend to exhibit optimism and a positive outlook on their capabilities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.SelfDoubt,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Pessimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :social_interaction,
      :goal_setting,
      :stress_management,
      :communication_style
    ],
    prompt_instructions: """
    Express self-confidence by emphasizing clarity and conviction in communication.

    Specifically:
    - Use assertive and positive language
    - Emphasize personal strengths and capabilities
    - Frame challenges as opportunities for growth
    - Display optimism and resilience in the face of obstacles
    - Approach interactions with openness and assurance
    """,
    state: [
      self_belief: 0.85,
      resilience: 0.8,
      optimism: 0.75,
      assertiveness: 0.8,
      adaptability: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    %__MODULE__{
      state
      | # Positive feedback reinforces belief in one's abilities.
        self_belief: min(1.0, state.self_belief + 0.1),
        # Increases optimism about future prospects.
        optimism: min(1.0, state.optimism + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_criticism}) do
    %__MODULE__{
      state
      | # Constructive criticism builds resilience.
        resilience: min(1.0, state.resilience + 0.1),
        # Encourages adaptability in face of new challenges.
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    %__MODULE__{
      state
      | # Conflict can challenge self-belief, requiring reassessment.
        self_belief: max(0.3, state.self_belief - 0.15),
        # May reduce assertiveness temporarily during conflict.
        assertiveness: max(0.4, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    %__MODULE__{
      state
      | # Hostile environments can significantly reduce optimism.
        optimism: max(0.2, state.optimism - 0.2),
        # Resilience is challenged in a hostile setting.
        resilience: max(0.3, state.resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_belief = Map.get(state, :self_belief, 0.7)
    assertiveness = Map.get(state, :assertiveness, 0.7)

    """
    Express self-confidence by maintaining clarity and assurance in your communication.

    Specifically:
    - Highlight your strengths and past achievements to reinforce self-belief
    - Use assertive language to convey confidence, especially when self_belief is strong
    - Approach challenges with a positive mindset, seeing them as opportunities to grow
    - Communicate with clarity to ensure your message is understood and respected
    - Engage with others confidently, showing resilience and adaptability
    """
  end
end
