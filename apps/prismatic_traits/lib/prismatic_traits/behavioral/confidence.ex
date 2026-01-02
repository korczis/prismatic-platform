defmodule PrismaticTraits.Behavioral.Confidence do
  @moduledoc """
  Confidence trait implementation representing a robust sense of self-assurance and belief in one's abilities.

  This trait reflects a tendency toward assertiveness, decisiveness, and self-reliance, influencing how individuals respond to challenges, take risks, and engage in social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as praise or encouragement, boosts confidence, reinforcing self-belief.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative feedback or criticism can undermine confidence, leading to self-doubt.
      negative: 0.8,
      # During conflict, confidence might waver, resulting in defensive or aggressive behavior.
      conflict: 0.7
    },
    task_difficulty: %{
      # Completing easy tasks successfully enhances confidence, reinforcing a sense of capability.
      easy: 1.1,
      # Baseline
      moderate: 1.0,
      # Challenging tasks can test confidence, requiring more self-assurance to proceed.
      hard: 0.9,
      # Overwhelming tasks may significantly diminish confidence, inducing hesitation.
      overwhelming: 0.6
    },
    social_environment: %{
      # A supportive environment fosters confidence, encouraging open expression and initiative.
      supportive: 1.3,
      # Baseline
      indifferent: 1.0,
      # A critical environment can suppress confidence, leading to guarded communication.
      critical: 0.7,
      # Hostility in the environment may severely impact confidence, causing withdrawal or aggression.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :confidence,
    # Reflects a strong baseline intensity for this trait.
    base_strength: 70,
    description: """
    Confidence encapsulates a strong belief in one's abilities and decisions. It influences assertive communication, proactive decision-making, and the willingness to embrace new challenges. Individuals high in confidence often exhibit decisive actions, clear opinions, and resilience in the face of setbacks.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Insecurity,
      PrismaticTraits.Cognitive.Doubtfulness,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :social_engagement,
      :problem_solving,
      :leadership_skills
    ],
    prompt_instructions: """
    Express confidence by maintaining a steady and assertive tone.

    Specifically:
    - Use decisive and clear language
    - Embrace a positive and encouraging perspective
    - Convey emotions with sincerity and conviction
    - Approach interactions with openness and assertiveness
    """,
    state: [
      self_assurance: 0.8,
      decisiveness: 0.75,
      social_engagement: 0.7,
      risk_taking: 0.6,
      resilience: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_praise}) do
    # Receiving praise boosts self-assurance and resilience, reinforcing confidence in abilities.
    %__MODULE__{
      state
      | self_assurance: min(1.0, state.self_assurance + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_setback}) do
    # A setback can challenge confidence, reducing self-assurance and risk-taking slightly.
    %__MODULE__{
      state
      | self_assurance: max(0.5, state.self_assurance - 0.1),
        risk_taking: max(0.4, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_project}) do
    # Successfully completing a project enhances decisiveness and social engagement.
    %__MODULE__{
      state
      | decisiveness: min(1.0, state.decisiveness + 0.15),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Receiving criticism can decrease decisiveness and social engagement.
    %__MODULE__{
      state
      | decisiveness: max(0.5, state.decisiveness - 0.2),
        social_engagement: max(0.5, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_assurance = Map.get(state, :self_assurance, 0.8)
    decisiveness = Map.get(state, :decisiveness, 0.75)
    _social_engagement = Map.get(state, :social_engagement, 0.7)
    _risk_taking = Map.get(state, :risk_taking, 0.6)
    resilience = Map.get(state, :resilience, 0.85)

    """
    Demonstrate unwavering confidence through assertive communication and action.

    Specifically:
    - Articulate thoughts with clarity and authority
    - Make decisions promptly and stand by them
    - Approach challenges with resilience and an unwavering positive outlook
    - Maintain a balance of self-assurance and openness to feedback
    """
  end
end
