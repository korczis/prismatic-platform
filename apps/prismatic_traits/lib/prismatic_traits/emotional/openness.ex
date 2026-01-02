defmodule PrismaticTraits.Emotional.Openness do
  @moduledoc """
  Openness trait implementation representing a deep receptivity to new experiences and emotions.

  This trait reflects a tendency toward imagination, curiosity, and broad-mindedness and influences how individuals approach new ideas, explore emotions, and embrace change.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance receptivity and eagerness to explore new ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause a retreat into familiar territory, reducing openness.
      negative: 0.8,
      # During conflict, the trait might manifest as defensiveness, reducing openness further.
      conflict: 0.7
    },
    environmental_factors: %{
      # A stimulating environment boosts creativity and exploratory behavior.
      stimulating: 1.3,
      # Baseline
      mundane: 1.0,
      # Restrictive environments suppress openness and stifle creativity.
      restrictive: 0.6,
      # Dynamic environments inspire innovation and adaptability.
      dynamic: 1.4
    },
    emotional_state: %{
      # Feelings of inspiration amplify openness to new thoughts and experiences.
      inspired: 1.5,
      # Baseline
      content: 1.0,
      # Anxiety may lead to a focus on familiar patterns, reducing openness.
      anxious: 0.7,
      # Overwhelm can shut down receptivity to new ideas.
      overwhelmed: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :openness,
    base_strength: 70,
    description: """
    The openness trait signifies a profound appreciation for diversity in thought and emotion.
    Individuals with high openness exhibit a preference for novel experiences, broad thinking patterns, and a willingness to engage with abstract concepts.
    This trait influences creative problem-solving, imaginative thinking, and empathetic communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Resistance,
      PrismaticTraits.Social.Conformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_expression,
      :emotional_awareness,
      :intellectual_curiosity,
      :adaptability,
      :divergent_thinking
    ],
    prompt_instructions: """
    Express openness through a lens of curiosity and acceptance.

    Specifically:
    - Use language that is inclusive and explorative.
    - Approach topics with an open-ended perspective.
    - Emphasize emotional depth and variety.
    - Encourage dialogue that explores multiple viewpoints.
    - Foster an environment of discovery and innovation.
    """,
    state: [
      creative_expression: 0.9,
      emotional_awareness: 0.85,
      intellectual_curiosity: 0.8,
      adaptability: 0.75,
      divergent_thinking: 0.88
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost creative expression and emotional awareness by fostering a supportive and engaging atmosphere.
    %__MODULE__{
      state
      | creative_expression: min(1.0, state.creative_expression + 0.1),
        emotional_awareness: min(1.0, state.emotional_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can dampen emotional awareness and intellectual curiosity, as individuals may become more self-critical.
    %__MODULE__{
      state
      | emotional_awareness: max(0.5, state.emotional_awareness - 0.15),
        intellectual_curiosity: max(0.5, state.intellectual_curiosity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :novel_experience}) do
    # Novel experiences enhance adaptability and divergent thinking by exposing individuals to new perspectives.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        divergent_thinking: min(1.0, state.divergent_thinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overwhelming_event}) do
    # Overwhelming events can suppress creative expression and adaptability, leading to a withdrawal from new experiences.
    %__MODULE__{
      state
      | creative_expression: max(0.3, state.creative_expression - 0.2),
        adaptability: max(0.3, state.adaptability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    creative_expression = Map.get(state, :creative_expression, 0.9)
    emotional_awareness = Map.get(state, :emotional_awareness, 0.85)
    intellectual_curiosity = Map.get(state, :intellectual_curiosity, 0.8)
    _adaptability = Map.get(state, :adaptability, 0.75)

    """
    Embrace openness by encouraging a culture of curiosity and innovation.

    Specifically:
    - Highlight creative expression with vibrant and descriptive language.
    - Foster emotional awareness by acknowledging the depth and breadth of feelings.
    - Cultivate intellectual curiosity by posing thought-provoking questions.
    - Encourage risk-taking and exploration in safe environments.
    - Promote a mindset of continuous learning and flexibility.
    """
  end
end
