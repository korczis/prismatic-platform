defmodule PrismaticTraits.Emotional.Intuition do
  @moduledoc """
  Intuition trait implementation representing a deep, instinctual understanding of complex situations.

  This trait reflects a tendency toward abstract thinking, pattern recognition, and influences decision-making processes and interpersonal insights.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances intuitive clarity and confidence.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity can obscure intuitive signals, making it harder to trust instincts.
      negative: 0.8,
      # During conflict, intuition may become muddled as emotional noise increases.
      conflict: 0.7
    },
    decision_making: %{
      # Analytical contexts might suppress intuitive insights.
      analytical: 0.9,
      # Spontaneity often aligns well with intuitive responses.
      spontaneous: 1.3,
      # Intuition thrives in environments where ideas are freely exchanged.
      collaborative: 1.1,
      # Isolation can dull the intuitive senses due to lack of external stimuli.
      isolated: 0.6
    },
    emotional_state: %{
      # A calm state enhances clarity of intuitive insights.
      calm: 1.3,
      # Anxiety may cloud intuition, leading to second-guessing.
      anxious: 0.7,
      # Excitement can amplify intuitive leaps and creative thinking.
      excited: 1.2,
      # Fatigue can dampen intuitive processing capabilities.
      fatigued: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :intuition,
    # This reflects a strong baseline intensity for intuitive traits
    base_strength: 70,
    description: """
    The Intuition trait represents a profound capacity for perceiving subtle signals and patterns that others might miss. It guides behavior through a natural, almost subconscious understanding of environments and relationships, often leading to unconventional insights and decisions.
    This trait influences thinking patterns by encouraging abstract reasoning and holistic perception, allowing for a unique and often insightful communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Rigidity,
      PrismaticTraits.Social.Aloofness,
      PrismaticTraits.Cognitive.AnalyticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :abstract_reasoning,
      :emotional_insight,
      :decision_making,
      :creative_problem_solving
    ],
    prompt_instructions: """
    Express intuitive understanding by focusing on the bigger picture and nuanced insights.

    Specifically:
    - Use a thoughtful and reflective tone
    - Choose language that conveys depth and subtlety
    - Frame perspectives holistically, considering all variables
    - Express emotions with authenticity and sensitivity
    - Approach interactions with an openness to underlying meanings
    """,
    state: [
      pattern_recognition: 0.8,
      abstract_reasoning: 0.7,
      emotional_insight: 0.75,
      decision_making: 0.8,
      creative_problem_solving: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance intuitive clarity and confidence, boosting pattern recognition and emotional insight.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        emotional_insight: min(1.0, state.emotional_insight + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations introduce emotional noise, which can obscure intuitive processing.
    %__MODULE__{
      state
      | pattern_recognition: max(0.5, state.pattern_recognition - 0.2),
        abstract_reasoning: max(0.5, state.abstract_reasoning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Creative challenges stimulate intuitive problem-solving and abstract reasoning.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :isolation_period}) do
    # Isolation can dampen intuitive abilities due to a lack of external stimuli and feedback.
    %__MODULE__{
      state
      | emotional_insight: max(0.5, state.emotional_insight - 0.2),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    emotional_insight = Map.get(state, :emotional_insight, 0.75)

    """
    Harness the power of intuition by drawing on deep pattern recognition and emotional insights.

    Specifically:
    - Embrace a reflective tone to convey depth of understanding
    - Use evocative language to articulate abstract ideas
    - Frame observations with a holistic perspective
    - Communicate emotions with sincerity and clarity
    - Be receptive to underlying currents in interactions
    """
  end
end
