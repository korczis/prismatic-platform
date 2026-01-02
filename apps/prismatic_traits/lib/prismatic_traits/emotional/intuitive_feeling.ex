defmodule PrismaticTraits.Emotional.IntuitiveFeeling do
  @moduledoc """
  Intuitive_feeling trait implementation representing a deep connection with emotions and gut instincts.

  This trait reflects a tendency toward emotional awareness, empathy, and a reliance on intuition, which influences decision-making, social interactions, and personal relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance intuitive clarity and emotional resonance.
      positive: 1.3,
      # Baseline where intuition functions at a stable level.
      neutral: 1.0,
      # Negativity induces emotional turbulence, clouding intuitive judgment.
      negative: 0.7,
      # Conflicts cause internal discord, diminishing intuitive accuracy.
      conflict: 0.6
    },
    social_environment: %{
      # Supportive environments amplify emotional sensitivity and intuitive insights.
      supportive: 1.4,
      # Indifference maintains a neutral impact on intuitive feelings.
      indifferent: 1.0,
      # Hostility suppresses intuitive expression, leading to withdrawal.
      hostile: 0.6,
      # Chaos disrupts emotional balance, hindering intuitive processing.
      chaotic: 0.5
    },
    stress_level: %{
      # Low stress enhances emotional receptivity and intuitive flow.
      low: 1.2,
      # Moderate stress maintains standard intuitive function.
      moderate: 1.0,
      # High stress overwhelms emotional processing, reducing intuitive clarity.
      high: 0.6,
      # Extreme stress causes emotional shutdown, blocking intuition.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :intuitive_feeling,
    base_strength: 70,
    description: """
    The intuitive_feeling trait embodies a profound connection to emotions and subconscious insights. 
    Individuals with this trait often rely on their gut feelings and emotional understanding to navigate the world. 
    This trait influences behaviors such as empathizing deeply with others, interpreting nuanced emotional cues, 
    and making decisions based on a holistic understanding rather than purely logical analysis.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.EmpatheticUnderstanding,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.CollaborativeInteraction,
      PrismaticTraits.Emotional.ResilientAdaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.DetachedRationality,
      PrismaticTraits.Social.CompetitiveDrive,
      PrismaticTraits.Emotional.InsensitivePragmatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :decision_making,
      :social_interaction,
      :relationship_building,
      :empathy_expression,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express intuitive_feeling through deep emotional insight and instinctive responses.

    Specifically:
    - Use a compassionate and understanding tone
    - Choose words that convey empathy and emotional depth
    - Frame perspectives from an emotionally rich viewpoint
    - Express emotions authentically and with sensitivity
    - Approach interactions with openness and emotional honesty
    """,
    state: [
      emotional_awareness: 0.8,
      empathy_expression: 0.85,
      intuitive_judgment: 0.75,
      decision_confidence: 0.7,
      social_resonance: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional awareness and empathy, improving intuitive judgment.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        empathy_expression: min(1.0, state.empathy_expression + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions decrease emotional awareness and social resonance due to emotional disturbance.
    %__MODULE__{
      state
      | emotional_awareness: max(0.2, state.emotional_awareness - 0.2),
        social_resonance: max(0.2, state.social_resonance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts reduce intuitive judgment and decision confidence by creating emotional turmoil.
    %__MODULE__{
      state
      | intuitive_judgment: max(0.2, state.intuitive_judgment - 0.25),
        decision_confidence: max(0.2, state.decision_confidence - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments boost all aspects by fostering emotional security and intuitive freedom.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.2),
        empathy_expression: min(1.0, state.empathy_expression + 0.2),
        intuitive_judgment: min(1.0, state.intuitive_judgment + 0.15),
        decision_confidence: min(1.0, state.decision_confidence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    empathy_expression = Map.get(state, :empathy_expression, 0.85)
    intuitive_judgment = Map.get(state, :intuitive_judgment, 0.75)
    decision_confidence = Map.get(state, :decision_confidence, 0.7)

    """
    Express intuitive_feeling by harnessing emotional depth and instinctual insights.

    Specifically:
    - Maintain a compassionate tone with high emotional awareness at #{emotional_awareness}.
    - Express empathy with a focus on understanding and connection, current level at #{empathy_expression}.
    - Use intuitive judgment to guide decisions, emphasizing holistic understanding, currently at #{intuitive_judgment}.
    - Approach interactions with confidence derived from emotional insight, with decision confidence at #{decision_confidence}.
    """
  end
end
