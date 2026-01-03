defmodule PrismaticTraits.Emotional.Compassionate do
  @moduledoc """
  Compassionate trait implementation representing a deep sense of empathy and concern for the well-being of others.

  This trait reflects a tendency toward understanding and kindness, and influences behaviors such as offering support, emotional responsiveness, and a desire to alleviate the suffering of others. The Compassionate trait embodies a profound empathy and concern for others' emotional well-being. It drives individuals to seek connection, offer support, and alleviate suffering through kindness and understanding. This trait influences behaviors like active listening, emotional sensitivity, and proactive assistance in times of need.
  """

  @default_context_modifiers %{
    interaction_type: %{
      supportive: 1.3,
      neutral: 1.0,
      challenging: 0.8,
      conflict: 0.6
    },
    emotional_state: %{
      stable: 1.2,
      vulnerable: 1.4,
      distressed: 1.5,
      positive: 1.1
    },
    social_context: %{
      intimate: 1.3,
      group: 1.0,
      public: 0.9,
      professional: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :compassionate,
    base_strength: 80,
    description: """
    Compassionate trait representing a deep sense of empathy and concern for the well-being of others.
    It influences emotional responsiveness, supportive behavior, conflict resolution, empathetic communication, and nurturing instinct.
    Individuals with high compassion tend to use warm and understanding language, approach situations from a perspective of shared human experience.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathic,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Indifferent,
      PrismaticTraits.Social.Aloof,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :supportive_behavior,
      :conflict_resolution,
      :empathetic_communication,
      :nurturing_instinct
    ],
    prompt_instructions: """
    Express compassion through a warm and understanding tone, using language that is empathetic and supportive.

    Specifically:
    - Use a warm and understanding tone to foster a sense of comfort and trust
    - Choose words that convey empathy, such as "understand," "care," and "support"
    - Approach situations from a perspective of shared human experience
    - Demonstrate emotional expression with a balance of openness and sensitivity
    - Engage with others using a collaborative and nurturing approach
    """,
    state: [
      emotional_responsiveness: 0.8,
      supportive_behavior: 0.75,
      conflict_resolution: 0.7,
      empathetic_communication: 0.85,
      nurturing_instinct: 0.9
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :support_request}) do
    # When receiving a support request, compassion is activated, enhancing the ability to respond empathetically
    %{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        supportive_behavior: min(1.0, state.supportive_behavior + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # In a conflict situation, compassionate traits may struggle, slightly reducing conflict resolution capabilities
    %{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.2),
        empathetic_communication: max(0.6, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback bolsters compassionate traits, especially in empathetic communication
    %{
      state
      | empathetic_communication: min(1.0, state.empathetic_communication + 0.2),
        nurturing_instinct: min(1.0, state.nurturing_instinct + 0.1)
    }
  end

  def handle_event(state, %{type: :exposure_to_negative_emotions}) do
    # Exposure to negative emotions can challenge compassion, reducing emotional responsiveness
    %{
      state
      | emotional_responsiveness: max(0.5, state.emotional_responsiveness - 0.15),
        nurturing_instinct: max(0.6, state.nurturing_instinct - 0.1)
    }
  end

  def handle_event(state, _), do: state
end
