defmodule PrismaticTraits.Creative.ArtisticExpression do
  @moduledoc """
  Artistic expression trait implementation representing the innate ability to convey emotions and ideas through creative mediums.

  This trait reflects a tendency toward imaginative thinking, sensitivity to aesthetics, and influences behaviors such as innovative problem-solving and empathetic communication.Artistic expression reflects an individual's ability to translate emotions, thoughts, and visions into tangible forms of art. It embodies a deep sensitivity to the beauty and nuances of the world, influencing behaviors such as creative problem-solving, empathetic communication, and abstract thinking.
  """

  @default_context_modifiers %{
    artistic_medium: %{
      visual: 1.2,
      musical: 1.1,
      written: 1.0,
      performance: 0.9
    },
    inspiration_level: %{
      high: 1.4,
      moderate: 1.0,
      low: 0.7,
      blocked: 0.4
    },
    audience_presence: %{
      solo: 1.2,
      intimate: 1.0,
      public: 0.8,
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :creative,
    category: :artistic_expression,
    base_strength: 80,
    description: """
    Artistic expression represents the innate ability to convey emotions and ideas through creative mediums.
    It influences creative problem-solving, emotional resonance, abstract thinking, aesthetic sensitivity, and empathetic communication.
    Individuals with high artistic expression tend to use vivid language, metaphors, and embrace creativity and imagination.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personality.Openness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Personality.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :emotional_resonance,
      :abstract_thinking,
      :aesthetic_sensitivity,
      :empathetic_communication
    ],
    prompt_instructions: """
    Express artistic expression by embracing creativity and imagination.

    Specifically:
    - Use vivid and expressive language to convey ideas
    - Draw upon personal experiences and emotions
    - Employ metaphors and symbolism to add depth
    - Maintain a perspective that values uniqueness and diversity
    - Engage with others empathetically and authentically
    """,
    state: [
      creativity_flow: 0.8,
      emotional_resonance: 0.85,
      abstract_thinking: 0.75,
      aesthetic_sensitivity: 0.9,
      empathetic_communication: 0.8
    ]

  # Custom event handlers for this trait
  @impl true
  def handle_event(state, %{type: :inspiration_event}) do
    # An inspiration event boosts creativity_flow and emotional_resonance due to increased motivation and excitement.
    %{
      state
      | creativity_flow: min(1.0, state.creativity_flow + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(state, %{type: :critique_event}) do
    # A critique event may lower aesthetic_sensitivity and empathetic_communication due to potential discouragement.
    %{
      state
      | aesthetic_sensitivity: max(0.2, state.aesthetic_sensitivity - 0.2),
        empathetic_communication: max(0.2, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :stressful_situation}) do
    # Stressful situations can negatively impact creativity_flow and abstract_thinking by increasing cognitive load.
    %{
      state
      | creativity_flow: max(0.2, state.creativity_flow - 0.2),
        abstract_thinking: max(0.2, state.abstract_thinking - 0.15)
    }
  end

  def handle_event(state, _), do: state
end
