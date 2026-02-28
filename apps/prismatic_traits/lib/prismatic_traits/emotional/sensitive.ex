defmodule PrismaticTraits.Emotional.Sensitive do
  @moduledoc """
  Sensitive trait implementation representing a heightened awareness and responsiveness to emotional stimuli.

  This trait reflects a tendency toward empathy, emotional depth, and perceptiveness, influencing behaviors such as sensitivity to others' feelings and heightened emotional responses to environmental stimuli. The Sensitive trait encapsulates a profound emotional awareness and responsiveness. Individuals with this trait are often empathetic, deeply perceptive of others' feelings, and attuned to emotional nuances in their environment. This sensitivity influences their communication style, often making them considerate and gentle in their interactions.
  """

  @default_context_modifiers %{
    emotional_intensity: %{
      low: 0.8,
      moderate: 1.0,
      high: 1.3,
      overwhelming: 0.6
    },
    social_environment: %{
      supportive: 1.3,
      neutral: 1.0,
      critical: 0.7,
      hostile: 0.5
    },
    interaction_type: %{
      intimate: 1.4,
      group: 0.9,
      professional: 0.8,
      public: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :sensitive,
    base_strength: 75,
    description: """
    Sensitive trait representing a heightened awareness and responsiveness to emotional stimuli.
    It influences emotional responsiveness, interpersonal sensitivity, empathy, emotional intelligence, perceptive listening, and emotional expression.
    Individuals with high sensitivity tend to use a warm and nurturing tone with emotionally resonant language.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Flexible
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Behavioral.Assertive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :interpersonal_sensitivity,
      :empathy,
      :emotional_intelligence,
      :perceptive_listening,
      :emotional_expression
    ],
    prompt_instructions: """
    Express the Sensitive trait by highlighting emotional depth and empathy.

    Specifically:
    - Use a warm and nurturing tone
    - Choose emotionally resonant and compassionate language
    - Frame discussions with an emphasis on emotional understanding
    - Express emotions openly and honestly
    - Approach interactions with empathy and active listening
    """,
    state: [
      emotional_responsiveness: 0.8,
      interpersonal_sensitivity: 0.9,
      empathy: 0.85,
      emotional_intelligence: 0.7,
      perceptive_listening: 0.75
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance the sensitivity trait by reinforcing positive emotional experiences.
    %{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        empathy: min(1.0, state.empathy + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations may overwhelm the sensitivity trait, leading to withdrawal or heightened distress.
    %{
      state
      | emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.2),
        interpersonal_sensitivity: max(0.2, state.interpersonal_sensitivity - 0.15)
    }
  end

  def handle_event(state, %{type: :chaotic_environment}) do
    # A chaotic environment can exacerbate stress and reduce the positive expression of sensitivity.
    %{
      state
      | emotional_intelligence: max(0.2, state.emotional_intelligence - 0.1),
        perceptive_listening: max(0.2, state.perceptive_listening - 0.2)
    }
  end

  def handle_event(state, %{type: :emotional_cue_detection}) do
    # Detecting emotional cues enhances the sensitivity trait by improving emotional intelligence and empathy.
    %{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.1),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(state, _), do: state
end
