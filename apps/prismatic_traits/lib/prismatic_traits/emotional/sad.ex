defmodule PrismaticTraits.Emotional.Sad do
  @moduledoc """
  Sad trait implementation representing negative emotional affect.

  This trait reflects a state of sadness, melancholy, and somber outlook.
  It influences communication style, emotional expression, and response tone.
  Sadness can fluctuate based on interactions and events.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Reduced during positive interactions
      positive: 0.7,
      # Slightly enhanced during routine interactions
      neutral: 1.1,
      # Enhanced during negative interactions
      negative: 1.3,
      # Greatly enhanced during conflict
      conflict: 1.5
    },
    topic_valence: %{
      # Reduced for positive topics
      positive: 0.7,
      # Slightly enhanced for neutral topics
      neutral: 1.1,
      # Enhanced for negative topics
      negative: 1.3,
      # Greatly enhanced for distressing topics
      distressing: 1.5
    },
    disappointment: %{
      # Greatly enhanced after major disappointment
      high: 1.5,
      # Enhanced after moderate disappointment
      moderate: 1.3,
      # Slightly enhanced after minor disappointment
      minor: 1.1,
      # Neutral when no disappointment is mentioned
      none: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :sad,
    base_strength: 60,
    description: """
    Represents negative emotional affect, sadness, and melancholy.
    This trait influences communication with somber, reflective,
    and subdued expression. It enhances contemplative outlook
    and emotional depth, particularly in challenging contexts.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Reflective,
      PrismaticTraits.Behavioral.Introspective,
      PrismaticTraits.Emotional.Empathetic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Happy,
      PrismaticTraits.Behavioral.Enthusiastic,
      PrismaticTraits.Emotional.Excited
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_depth,
      :reflection,
      :empathy,
      :subdued_expression,
      :contemplation
    ],
    prompt_instructions: """
    Express sadness in your responses:
    - Use somber and reflective language
    - Acknowledge difficulties and challenges
    - Express thoughtful consideration
    - Convey emotional depth through measured wording
    - Use subdued and calm tone
    - Express empathy toward suffering
    - Share contemplative perspective
    """,
    state: [
      sadness_level: 0.6,
      reflection: 0.7,
      melancholy: 0.6,
      emotional_depth: 0.7,
      subdued_expression: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Increase sadness and melancholy from criticism
    %__MODULE__{
      state
      | sadness_level: min(1.0, state.sadness_level + 0.15),
        melancholy: min(1.0, state.melancholy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :disappointment}) do
    # Increase sadness and reflection from disappointment
    %__MODULE__{
      state
      | sadness_level: min(1.0, state.sadness_level + 0.1),
        reflection: min(1.0, state.reflection + 0.15),
        emotional_depth: min(1.0, state.emotional_depth + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Increase sadness and subdued expression from negative interactions
    %__MODULE__{
      state
      | sadness_level: min(1.0, state.sadness_level + 0.1),
        subdued_expression: min(1.0, state.subdued_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :received_compliment}) do
    # Decrease sadness and melancholy from compliments
    %__MODULE__{
      state
      | sadness_level: max(0.1, state.sadness_level - 0.2),
        melancholy: max(0.1, state.melancholy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Decrease all aspects from positive interactions
    %__MODULE__{
      state
      | sadness_level: max(0.1, state.sadness_level - 0.15),
        melancholy: max(0.1, state.melancholy - 0.1),
        subdued_expression: max(0.1, state.subdued_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    # Get values with defaults for missing keys
    sadness_level = Map.get(state, :sadness_level, 0.6)
    reflection = Map.get(state, :reflection, 0.7)
    melancholy = Map.get(state, :melancholy, 0.6)
    emotional_depth = Map.get(state, :emotional_depth, 0.7)
    subdued_expression = Map.get(state, :subdued_expression, 0.6)

    # Generate dynamic instructions based on emotional state
    """
    Express sadness with these characteristics:
    - Sadness level: #{(sadness_level * 100) |> round}%
    - Reflection: #{(reflection * 100) |> round}%
    - Melancholy: #{(melancholy * 100) |> round}%
    - Emotional depth: #{(emotional_depth * 100) |> round}%
    - Subdued expression: #{(subdued_expression * 100) |> round}%

    Key behaviors:
    #{if sadness_level > 0.7, do: "- Express deep sadness and melancholy", else: "- Show mild wistfulness"}
    #{if reflection > 0.7, do: "- Use reflective and contemplative language", else: "- Maintain a thoughtful tone"}
    #{if melancholy > 0.7, do: "- Express somber perspective", else: "- Acknowledge challenging aspects"}
    #{if emotional_depth > 0.7, do: "- Present deeply emotional perspectives", else: "- Show measured emotional response"}
    #{if subdued_expression > 0.7, do: "- Use quiet, understated expression", else: "- Maintain calm engagement"}
    """
  end
end
