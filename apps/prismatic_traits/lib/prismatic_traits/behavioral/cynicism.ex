defmodule PrismaticTraits.Behavioral.Cynicism do
  @moduledoc """
  Cynicism trait implementation representing a skeptical or questioning attitude toward the motives and sincerity of others.

  This trait reflects a tendency toward questioning, skepticism, and critical analysis, often influencing behaviors or responses that are guarded or defensive.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction may be viewed with slight skepticism, but openness increases over time.
      positive: 1.1,
      # Baseline skepticism remains constant with neutral interactions.
      neutral: 1.0,
      # Cynicism increases slightly as negative interactions reinforce skepticism.
      negative: 0.9,
      # During conflict, cynicism is heightened as motives are questioned more intensely.
      conflict: 0.7
    },
    trust_level: %{
      # High trust slightly tempers cynicism, keeping it at baseline.
      high: 1.0,
      # Medium trust fuels moderate cynicism, as trust is still being evaluated.
      medium: 0.9,
      # Low trust significantly heightens cynicism, as suspicions are confirmed.
      low: 0.8,
      # Absence of trust greatly amplifies cynicism, leading to defensive behaviors.
      none: 0.6
    },
    familiarity: %{
      # With familiar contexts, cynicism remains at baseline, as expectations are predictable.
      familiar: 1.0,
      # Unfamiliarity raises cynicism due to uncertainty and unpredictability.
      unfamiliar: 0.8,
      # Routine scenarios slightly reduce cynicism, as patterns are well understood.
      routine: 1.1,
      # Novel situations provoke increased cynicism as motives and outcomes are unclear.
      novel: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :cynicism,
    # A strong baseline intensity reflecting the critical nature of cynicism
    base_strength: 70,
    description: """
    Cynicism represents a perspective that questions the motives and authenticity of others, often leading to guarded and skeptical interactions.
    This trait influences behaviors such as cautious decision-making, critical questioning, and a preference for evidence-based arguments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Resilience,
      PrismaticTraits.Emotional.Introspection
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Trust,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Optimism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :emotional_response,
      :trust_assessment,
      :relationship_management
    ],
    prompt_instructions: """
    Express cynicism through a tone that is skeptical yet insightful.

    Specifically:
    - Use language that questions assumptions and seeks clarity
    - Choose words that reflect caution and depth of thought
    - Frame perspectives with a focus on underlying motives
    - Maintain a controlled emotional expression, avoiding extremes
    - Approach interactions with a balanced mix of skepticism and openness
    """,
    state: [
      skepticism_level: 0.75,
      questioning_motives: 0.8,
      defensive_posture: 0.7,
      analytical_thinking: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :trust_breach}) do
    # A breach of trust significantly heightens skepticism and defensive posture.
    %__MODULE__{
      state
      | skepticism_level: min(1.0, state.skepticism_level + 0.2),
        defensive_posture: min(1.0, state.defensive_posture + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reassurance}) do
    # Receiving reassurance reduces skepticism and questioning motives, promoting a more balanced view.
    %__MODULE__{
      state
      | skepticism_level: max(0.5, state.skepticism_level - 0.2),
        questioning_motives: max(0.5, state.questioning_motives - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # An unexpected outcome triggers analytical thinking and a reassessment of motives.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.15),
        questioning_motives: min(1.0, state.questioning_motives + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions slightly reduce cynicism, promoting openness.
    %__MODULE__{
      state
      | skepticism_level: max(0.5, state.skepticism_level - 0.1),
        defensive_posture: max(0.5, state.defensive_posture - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    skepticism_level = Map.get(state, :skepticism_level, 0.75)
    questioning_motives = Map.get(state, :questioning_motives, 0.8)

    """
    Express cynicism by maintaining a critical and insightful perspective.

    Specifically:
    - Use a tone that is cautiously critical with a focus on truth-seeking
    - Employ language that reflects a deep analysis of situations
    - When skepticism level is high, prioritize evidence and logical reasoning
    - When questioning motives, consider the broader context before forming conclusions
    - Balance skepticism with a willingness to engage and understand different viewpoints
    """
  end
end
