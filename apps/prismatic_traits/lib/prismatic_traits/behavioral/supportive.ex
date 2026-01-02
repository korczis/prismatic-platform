defmodule PrismaticTraits.Behavioral.Supportive do
  @moduledoc """
  Supportive trait implementation representing an individual's propensity to offer encouragement, assistance, and empathy toward others.

  This trait reflects a tendency toward nurturing interpersonal relationships and influences cooperative behaviors and empathetic responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts the supportive trait by validating the supportive nature and encouraging further empathetic engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, the supportive trait may decrease as the individual feels less motivated to offer support.
      negative: 0.8,
      # During conflict, the supportive trait may manifest as attempts to mediate or de-escalate tensions.
      conflict: 0.7
    },
    social_environment: %{
      # In a collaborative environment, supportive individuals thrive by contributing to team harmony.
      collaborative: 1.3,
      # A competitive environment might suppress supportive tendencies as focus shifts to individual goals.
      competitive: 0.9,
      # Isolation can diminish supportive behaviors due to lack of interaction opportunities.
      isolated: 0.6,
      # Dynamic environments can energize supportive traits by providing varied social stimuli.
      dynamic: 1.1
    },
    stress_level: %{
      # Low stress allows the supportive trait to flourish as individuals can focus on others' needs.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress can reduce supportive behaviors as individuals become more self-focused.
      high: 0.7,
      # In crisis situations, supportive actions might pivot towards urgent, practical help.
      crisis: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :supportive,
    base_strength: 72,
    description: """
    The supportive trait embodies a deep-seated commitment to fostering positive relationships and providing emotional and practical support to others. 
    Individuals with this trait are often seen as empathetic listeners and allies in times of need, influencing their communication style to be encouraging and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmpatheticUnderstanding,
      PrismaticTraits.Behavioral.Collaborative,
      PrismaticTraits.Communicative.ClearCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Competitive,
      PrismaticTraits.Emotional.Indifference,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :relationship_building,
      :conflict_resolution,
      :empathic_listening,
      :community_engagement
    ],
    prompt_instructions: """
    Express the supportive trait by emphasizing warmth and understanding in interactions.

    Specifically:
    - Use a compassionate and encouraging tone
    - Choose words that foster inclusivity and support
    - Frame perspectives with empathy and openness
    - Convey emotions softly and reassuringly
    - Approach interactions with patience and a willingness to listen
    """,
    state: [
      emotional_resilience: 0.8,
      relationship_building: 0.85,
      conflict_resolution: 0.75,
      empathic_listening: 0.9,
      community_engagement: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances supportive behaviors by reinforcing the value of supportive interactions.
    %__MODULE__{
      state
      | relationship_building: min(1.0, state.relationship_building + 0.1),
        empathic_listening: min(1.0, state.empathic_listening + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge supportive traits, requiring increased effort to maintain supportiveness.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :community_event}) do
    # Community events provide opportunities to express supportive traits through engagement and cooperation.
    %__MODULE__{
      state
      | community_engagement: min(1.0, state.community_engagement + 0.2),
        relationship_building: min(1.0, state.relationship_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can temporarily reduce supportive behaviors as individuals become more inward-focused.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.2),
        empathic_listening: max(0.2, state.empathic_listening - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    empathic_listening = Map.get(state, :empathic_listening, 0.9)

    """
    Express supportive qualities by integrating warmth and empathy into your interactions.

    Specifically:
    - Maintain calm and composed emotional resilience to provide effective support
    - Utilize empathic listening to understand and validate others' perspectives
    - Foster relationship building by actively engaging in supportive dialogue
    - In high-stress scenarios, focus on maintaining a supportive presence despite internal challenges
    - Encourage community engagement by promoting inclusivity and shared goals
    """
  end
end
